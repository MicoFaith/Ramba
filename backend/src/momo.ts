import { randomUUID } from 'node:crypto';
import { config } from './config.js';

export type PaymentState = 'PENDING' | 'SUCCESSFUL' | 'FAILED';

export interface PaymentStatus {
  state: PaymentState;
  /** A short reason when a payment failed, from MTN. */
  reason?: string;
}

export interface PaymentRequest {
  /** Our unique id for this payment attempt (a UUID). MTN uses it to look it up later. */
  referenceId: string;
  /** Whole amount, e.g. 120000. */
  amount: number;
  /** Payer's number in MTN format, e.g. 250788123456. */
  phone: string;
  /** The order number, so payments can be matched to orders later. */
  externalId: string;
  message: string;
}

/** Anything that can ask a customer to pay and report back. */
export interface PaymentProvider {
  readonly name: string;
  requestToPay(request: PaymentRequest): Promise<void>;
  getStatus(referenceId: string): Promise<PaymentStatus>;
}

/**
 * MTN MoMo "Collections" API: asks the customer's phone to approve a payment
 * with their PIN. https://momodeveloper.mtn.com
 */
export class MtnMomoProvider implements PaymentProvider {
  readonly name = 'mtn-momo';
  private token: { value: string; expiresAt: number } | null = null;

  private get base(): string {
    return config.momo.baseUrl;
  }

  private async accessToken(): Promise<string> {
    if (this.token && this.token.expiresAt > Date.now() + 30_000) return this.token.value;

    const basic = Buffer.from(`${config.momo.apiUser}:${config.momo.apiKey}`).toString('base64');
    const response = await fetch(`${this.base}/collection/token/`, {
      method: 'POST',
      headers: {
        Authorization: `Basic ${basic}`,
        'Ocp-Apim-Subscription-Key': config.momo.subscriptionKey,
      },
    });
    if (!response.ok) {
      throw new Error(`MTN token request failed (${response.status}). Check your MoMo keys.`);
    }
    const body = (await response.json()) as { access_token: string; expires_in: number };
    this.token = { value: body.access_token, expiresAt: Date.now() + body.expires_in * 1000 };
    return body.access_token;
  }

  async requestToPay(request: PaymentRequest): Promise<void> {
    const headers: Record<string, string> = {
      Authorization: `Bearer ${await this.accessToken()}`,
      'X-Reference-Id': request.referenceId,
      'X-Target-Environment': config.momo.targetEnvironment,
      'Ocp-Apim-Subscription-Key': config.momo.subscriptionKey,
      'Content-Type': 'application/json',
    };
    if (config.publicBaseUrl) {
      headers['X-Callback-Url'] = `${config.publicBaseUrl}/api/momo/callback`;
    }

    const response = await fetch(`${this.base}/collection/v1_0/requesttopay`, {
      method: 'POST',
      headers,
      body: JSON.stringify({
        amount: String(request.amount),
        currency: config.momo.currency,
        externalId: request.externalId,
        payer: { partyIdType: 'MSISDN', partyId: request.phone },
        payerMessage: request.message,
        payeeNote: request.message,
      }),
    });
    // MTN answers 202 Accepted with no body when the prompt has been sent.
    if (response.status !== 202) {
      const detail = await response.text().catch(() => '');
      throw new Error(`MTN did not accept the payment request (${response.status}) ${detail}`.trim());
    }
  }

  async getStatus(referenceId: string): Promise<PaymentStatus> {
    const response = await fetch(`${this.base}/collection/v1_0/requesttopay/${referenceId}`, {
      headers: {
        Authorization: `Bearer ${await this.accessToken()}`,
        'X-Target-Environment': config.momo.targetEnvironment,
        'Ocp-Apim-Subscription-Key': config.momo.subscriptionKey,
      },
    });
    if (!response.ok) {
      throw new Error(`MTN status check failed (${response.status})`);
    }
    const body = (await response.json()) as { status: string; reason?: string | { code?: string; message?: string } };
    const reason =
      typeof body.reason === 'string' ? body.reason : (body.reason?.message ?? body.reason?.code);
    if (body.status === 'SUCCESSFUL') return { state: 'SUCCESSFUL' };
    if (body.status === 'FAILED') return { state: 'FAILED', reason };
    return { state: 'PENDING' };
  }
}

/**
 * Pretends to be MTN so the whole app can be tried with no account.
 * The "customer" approves after a few seconds. A number ending in 0 is
 * declined, so the failure screen can be tried too. No money moves.
 */
export class MockMomoProvider implements PaymentProvider {
  readonly name = 'mock';
  private readonly payments = new Map<string, { phone: string; startedAt: number }>();

  constructor(private readonly approveAfterMs = 8000) {}

  async requestToPay(request: PaymentRequest): Promise<void> {
    this.payments.set(request.referenceId, { phone: request.phone, startedAt: Date.now() });
  }

  async getStatus(referenceId: string): Promise<PaymentStatus> {
    const payment = this.payments.get(referenceId);
    if (!payment) return { state: 'FAILED', reason: 'Payment not found' };
    if (Date.now() - payment.startedAt < this.approveAfterMs) return { state: 'PENDING' };
    if (payment.phone.endsWith('0')) {
      return { state: 'FAILED', reason: 'The payment was declined (test number ending in 0)' };
    }
    return { state: 'SUCCESSFUL' };
  }
}

export function createProvider(): PaymentProvider {
  return config.mode === 'mock' ? new MockMomoProvider() : new MtnMomoProvider();
}

export const newReferenceId = (): string => randomUUID();
