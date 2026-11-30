import { mkdtempSync } from 'node:fs';
import type { AddressInfo } from 'node:net';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { seedListings } from '../src/catalog.js';
import { config } from '../src/config.js';
import { MockMomoProvider } from '../src/momo.js';
import { OtpService, type OtpSender } from '../src/security.js';
import { createApp } from '../src/server.js';
import { ListingStore, OrderStore, ReviewStore, SessionStore, TransferStore, UserStore } from '../src/store.js';

export const ADMIN_KEY = 'test-admin-key';
config.market.adminKey = ADMIN_KEY;
config.market.feePercent = 5;
config.market.autoVerifyOrgs = true;

/** Starts the app on a free port with everything kept in memory. */
export async function startTestApp(options: { resendAfterMs?: number; sender?: OtpSender; seed?: boolean } = {}) {
  const sender: OtpSender = options.sender ?? { send: async () => {} };
  const otp = new OtpService(sender, {
    ttlMs: 10 * 60_000,
    maxAttempts: 5,
    resendAfterMs: options.resendAfterMs ?? 0,
    now: () => Date.now(),
  });
  const db = {
    orders: new OrderStore(null),
    users: new UserStore(null),
    sessions: new SessionStore(null),
    listings: new ListingStore(null),
    transfers: new TransferStore(null),
    reviews: new ReviewStore(null),
  };
  if (options.seed !== false) await seedListings(db.listings);
  const uploadsDir = path.join(mkdtempSync(path.join(tmpdir(), 'ramba-')), 'uploads');
  const app = createApp(new MockMomoProvider(100), db, otp, {
    exposeCodes: true, // so tests can read the code, whatever is in .env
    uploadsDir,
    autoSendTransfers: false, // tests look at what is waiting to be sent
  });
  const server = app.listen(0);
  await new Promise<void>((resolve) => server.once('listening', resolve));
  const base = `http://localhost:${(server.address() as AddressInfo).port}`;
  return { base, db, uploadsDir, close: () => server.close() };
}

export async function api(
  base: string,
  method: 'GET' | 'POST',
  path: string,
  body?: unknown,
  token?: string,
  headers: Record<string, string> = {},
): Promise<{ status: number; body: any }> {
  const response = await fetch(`${base}${path}`, {
    method,
    headers: {
      'Content-Type': 'application/json',
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
      ...headers,
    },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  return { status: response.status, body: await response.json().catch(() => null) };
}

export const admin = (base: string, method: 'GET' | 'POST', path: string) =>
  api(base, method, path, undefined, undefined, { 'x-admin-key': ADMIN_KEY });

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
