import type { AddressInfo } from 'node:net';
import { MockMomoProvider } from '../src/momo.js';
import { OtpService, type OtpSender } from '../src/security.js';
import { createApp } from '../src/server.js';
import { OrderStore, SessionStore, UserStore } from '../src/store.js';

/** Starts the app on a free port with everything kept in memory. */
export async function startTestApp(options: { resendAfterMs?: number; sender?: OtpSender } = {}) {
  const sender: OtpSender = options.sender ?? { send: async () => {} };
  const otp = new OtpService(sender, {
    ttlMs: 10 * 60_000,
    maxAttempts: 5,
    resendAfterMs: options.resendAfterMs ?? 0,
    now: () => Date.now(),
  });
  const app = createApp(
    new MockMomoProvider(100),
    { orders: new OrderStore(null), users: new UserStore(null), sessions: new SessionStore(null) },
    otp,
  );
  const server = app.listen(0);
  await new Promise<void>((resolve) => server.once('listening', resolve));
  const base = `http://localhost:${(server.address() as AddressInfo).port}`;
  return { base, close: () => server.close() };
}

export async function api(
  base: string,
  method: 'GET' | 'POST',
  path: string,
  body?: unknown,
  token?: string,
): Promise<{ status: number; body: any }> {
  const response = await fetch(`${base}${path}`, {
    method,
    headers: {
      'Content-Type': 'application/json',
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
    },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  return { status: response.status, body: await response.json().catch(() => null) };
}

/** Signs a new customer up and returns their login token. */
export async function signUp(base: string, identifier: string, name = 'Faith Mico', password = 'secret12') {
  const started = await api(base, 'POST', '/api/auth/signup', { name, identifier, password });
  const verified = await api(base, 'POST', '/api/auth/verify', {
    identifier,
    purpose: 'signup',
    code: started.body.devCode,
  });
  return verified.body.token as string;
}
