import nodemailer from 'nodemailer';
import { config } from './config.js';
import {
  ConsoleOtpSender,
  OtpUnavailableError,
  type Identifier,
  type OtpPurpose,
  type OtpSender,
} from './security.js';

type Message = { to: Identifier; code: string; purpose: OtpPurpose };

const reason: Record<OtpPurpose, string> = {
  signup: 'confirm your Ramba account',
  login: 'log in to Ramba',
  reset: 'reset your Ramba password',
};

const smsText = ({ code, purpose }: Message) =>
  `Your Ramba code is ${code}. Use it to ${reason[purpose]}. It expires in 10 minutes. Never share it.`;

/** Sends the code by email through any SMTP server (Gmail, Brevo, Zoho, SendGrid...). */
export class EmailOtpSender implements OtpSender {
  private readonly transport = nodemailer.createTransport({
    host: config.smtp.host,
    port: config.smtp.port,
    secure: config.smtp.port === 465,
    auth: { user: config.smtp.user, pass: config.smtp.pass },
  });

  async send(message: Message): Promise<void> {
    const { to, code, purpose } = message;
    const info = await this.transport.sendMail({
      from: config.smtp.from,
      to: to.value,
      subject: `Your Ramba code: ${code}`,
      text: `${smsText(message)}\n\nIf you did not ask for this, you can ignore this email.`,
      html:
        `<div style="font-family:Arial,sans-serif;max-width:420px;margin:auto;padding:24px">` +
        `<h2 style="color:#268243;margin:0 0 12px">Ramba</h2>` +
        `<p>Use this code to ${reason[purpose]}:</p>` +
        `<p style="font-size:34px;letter-spacing:8px;font-weight:700;margin:16px 0">${code}</p>` +
        `<p style="color:#666">It expires in 10 minutes. Never share it with anyone.</p>` +
        `<p style="color:#999;font-size:12px">If you did not ask for this, you can ignore this email.</p>` +
        `</div>`,
    });
    if (!info.accepted.includes(to.value)) {
      throw new Error(`The email server did not accept ${to.value}: ${info.response}`);
    }
  }
}

/** Sends the code as an SMS with Africa's Talking, which covers MTN and Airtel in Rwanda. */
export class AfricasTalkingSmsSender implements OtpSender {
  async send(message: Message): Promise<void> {
    const at = config.africasTalking;
    const host = at.username === 'sandbox' ? 'api.sandbox.africastalking.com' : 'api.africastalking.com';
    const body = new URLSearchParams({
      username: at.username,
      to: `+${message.to.value}`,
      message: smsText(message),
    });
    if (at.senderId) body.set('from', at.senderId);

    const response = await fetch(`https://${host}/version1/messaging`, {
      method: 'POST',
      headers: {
        apiKey: at.apiKey,
        Accept: 'application/json',
        'Content-Type': 'application/x-www-form-urlencoded',
      },
      body,
      signal: AbortSignal.timeout(15_000),
    });
    const text = await response.text();
    if (!response.ok) throw new Error(`Africa's Talking answered ${response.status}: ${text}`);

    const result = JSON.parse(text) as {
      SMSMessageData?: { Recipients?: { status: string; statusCode: number }[] };
    };
    const recipient = result.SMSMessageData?.Recipients?.[0];
    // 100 = processed, 101 = sent, 102 = queued
    if (!recipient || ![100, 101, 102].includes(recipient.statusCode)) {
      throw new Error(`Africa's Talking could not send the SMS: ${recipient?.status ?? text}`);
    }
  }
}

/** Email goes by email, phone numbers go by SMS. A kind with no provider says so plainly. */
export class RoutingOtpSender implements OtpSender {
  constructor(
    private readonly email: OtpSender | null,
    private readonly sms: OtpSender | null,
  ) {}

  async send(message: Message): Promise<void> {
    const sender = message.to.kind === 'email' ? this.email : this.sms;
    if (!sender) {
      throw new OtpUnavailableError(
        message.to.kind === 'email'
          ? 'We cannot send codes to email yet. Please use your phone number.'
          : 'We cannot send codes to phone numbers yet. Please use your email.',
      );
    }
    await sender.send(message);
  }
}

export function createOtpSender(): OtpSender {
  if (config.otpMode === 'dev') return new ConsoleOtpSender();
  return new RoutingOtpSender(
    config.smtp.host ? new EmailOtpSender() : null,
    config.africasTalking.apiKey ? new AfricasTalkingSmsSender() : null,
  );
}
