import { createHash, randomBytes, randomInt, scrypt, timingSafeEqual } from 'node:crypto';
import { promisify } from 'node:util';
import { normalizeRwandaPhone } from './phone.js';

const scryptAsync = promisify(scrypt) as (password: string, salt: Buffer, keylen: number) => Promise<Buffer>;

// ---------------------------------------------------------------- passwords

export async function hashPassword(password: string): Promise<string> {
  const salt = randomBytes(16);
  const hash = await scryptAsync(password, salt, 64);
  return `${salt.toString('hex')}:${hash.toString('hex')}`;
}

export async function verifyPassword(password: string, stored: string): Promise<boolean> {
  const [saltHex, hashHex] = stored.split(':');
  if (!saltHex || !hashHex) return false;
  const expected = Buffer.from(hashHex, 'hex');
  const actual = await scryptAsync(password, Buffer.from(saltHex, 'hex'), expected.length);
  return timingSafeEqual(actual, expected);
}

/** Checked when no account exists, so a missing account takes as long as a wrong password. */
export const dummyPasswordHash = `${'00'.repeat(16)}:${'00'.repeat(64)}`;

// ---------------------------------------------------------------- tokens

export const newToken = (): string => randomBytes(32).toString('hex');
export const hashToken = (token: string): string => createHash('sha256').update(token).digest('hex');

// ---------------------------------------------------------------- who someone is

export type Identifier = { kind: 'email'; value: string } | { kind: 'phone'; value: string };

/** An email (lower-cased) or a Rwandan phone number (250 + 9 digits). null if neither. */
export function parseIdentifier(raw: string): Identifier | null {
  const text = raw.trim();
  if (text.includes('@')) {
    const email = text.toLowerCase();
    return /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/.test(email) && email.length <= 120
      ? { kind: 'email', value: email }
      : null;
  }
  const phone = normalizeRwandaPhone(text);
  return phone ? { kind: 'phone', value: phone } : null;
}

export const identifierKey = (id: Identifier): string => `${id.kind}:${id.value}`;

// ---------------------------------------------------------------- codes (OTP)

export type OtpPurpose = 'signup' | 'login' | 'reset';

/** Delivers a code to a person. Only a console sender exists so far (see README). */
export interface OtpSender {
  send(message: { to: Identifier; code: string; purpose: OtpPurpose }): Promise<void>;
}

export class ConsoleOtpSender implements OtpSender {
  async send({ to, code, purpose }: { to: Identifier; code: string; purpose: OtpPurpose }): Promise<void> {
    console.log(`[code] ${purpose} code for ${to.value}: ${code}`);
  }
}

export class RateLimitError extends Error {
  constructor(
    message: string,
    readonly retryAfterSeconds: number,
  ) {
    super(message);
  }
}

/** No way to deliver a code to this kind of address. The message is safe to show people. */
export class OtpUnavailableError extends Error {}

export type OtpResult = 'ok' | 'wrong' | 'expired';

interface OtpEntry {
  codeHash: string;
  expiresAt: number;
  attempts: number;
  sentAt: number;
}

/** Issues and checks 6-digit codes. Kept in memory: codes only live a few minutes. */
export class OtpService {
  private readonly entries = new Map<string, OtpEntry>();

  constructor(
    private readonly sender: OtpSender,
    private readonly options = {
      ttlMs: 10 * 60_000,
      maxAttempts: 5,
      resendAfterMs: 20_000,
      now: () => Date.now(),
    },
  ) {}

  private key(purpose: OtpPurpose, to: Identifier): string {
    return `${purpose}|${identifierKey(to)}`;
  }

  private hash(key: string, code: string): string {
    return createHash('sha256').update(`${key}|${code}`).digest('hex');
  }

  /** Sends a new code. Returns it too, so dev mode can show it. */
  async issue(purpose: OtpPurpose, to: Identifier): Promise<string> {
    const key = this.key(purpose, to);
    const now = this.options.now();
    const previous = this.entries.get(key);
    if (previous && now - previous.sentAt < this.options.resendAfterMs) {
      const wait = Math.ceil((this.options.resendAfterMs - (now - previous.sentAt)) / 1000);
      throw new RateLimitError(`Please wait ${wait} seconds before asking for a new code.`, wait);
    }
    const code = String(randomInt(0, 1_000_000)).padStart(6, '0');
    this.entries.set(key, {
      codeHash: this.hash(key, code),
      expiresAt: now + this.options.ttlMs,
      attempts: 0,
      sentAt: now,
    });
    try {
      await this.sender.send({ to, code, purpose });
    } catch (error) {
      this.entries.delete(key); // nothing was delivered, so do not make them wait
      throw error;
    }
    return code;
  }

  verify(purpose: OtpPurpose, to: Identifier, code: string): OtpResult {
    const key = this.key(purpose, to);
    const entry = this.entries.get(key);
    if (!entry || entry.expiresAt < this.options.now() || entry.attempts >= this.options.maxAttempts) {
      this.entries.delete(key);
      return 'expired';
    }
    entry.attempts += 1;
    const given = Buffer.from(this.hash(key, code.trim()));
    const wanted = Buffer.from(entry.codeHash);
    if (given.length === wanted.length && timingSafeEqual(given, wanted)) {
      this.entries.delete(key); // a code works once
      return 'ok';
    }
    if (entry.attempts >= this.options.maxAttempts) this.entries.delete(key);
    return 'wrong';
  }
}

// ---------------------------------------------------------------- guessing

/** Stops someone trying passwords again and again. */
export class FailureThrottle {
  private readonly failures = new Map<string, { count: number; firstAt: number }>();

  constructor(
    private readonly max = 5,
    private readonly windowMs = 15 * 60_000,
    private readonly now = () => Date.now(),
  ) {}

  /** Seconds to wait, or 0 if allowed. */
  blockedFor(key: string): number {
    const entry = this.failures.get(key);
    if (!entry) return 0;
    const elapsed = this.now() - entry.firstAt;
    if (elapsed > this.windowMs) {
      this.failures.delete(key);
      return 0;
    }
    return entry.count >= this.max ? Math.ceil((this.windowMs - elapsed) / 1000) : 0;
  }

  fail(key: string): void {
    const entry = this.failures.get(key);
    if (!entry || this.now() - entry.firstAt > this.windowMs) {
      this.failures.set(key, { count: 1, firstAt: this.now() });
    } else {
      entry.count += 1;
    }
  }

  clear(key: string): void {
    this.failures.delete(key);
  }
}
