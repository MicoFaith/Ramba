import { randomUUID } from 'node:crypto';
import type { Express, NextFunction, Request, Response } from 'express';
import { z } from 'zod';
import {
  dummyPasswordHash,
  FailureThrottle,
  hashPassword,
  hashToken,
  identifierKey,
  newToken,
  parseIdentifier,
  type Identifier,
  type OtpPurpose,
  OtpService,
  OtpUnavailableError,
  RateLimitError,
  verifyPassword,
} from './security.js';
import { type SessionStore, type User, type UserStore } from './store.js';

const SESSION_DAYS = 30;
const RESET_MINUTES = 10;

/** For logs: fa***@gmail.com or 25078***456. */
function mask(to: Identifier): string {
  const v = to.value;
  return to.kind === 'email'
    ? `${v.slice(0, 2)}***${v.slice(v.indexOf('@'))}`
    : `${v.slice(0, 5)}***${v.slice(-3)}`;
}

export interface AuthDeps {
  users: UserStore;
  sessions: SessionStore;
  otp: OtpService;
  /** Dev only: put the code in the response so the app can show it. */
  exposeCodes: boolean;
}

/** What the app may know about a person. */
export function publicUser(user: User) {
  return {
    id: user.id,
    name: user.name,
    email: user.email ?? null,
    phone: user.phone ? `+${user.phone}` : null,
    payoutPhone: user.payoutPhone ? `+${user.payoutPhone}` : null,
    address: user.address ?? null,
    org: user.org
      ? { name: user.org.name, kind: user.org.kind, status: user.org.status }
      : null,
  };
}

declare module 'express-serve-static-core' {
  interface Request {
    user?: User;
    sessionId?: string;
  }
}

const identifierField = z.string().trim().min(3).max(120);
const passwordField = z.string().min(8).max(128);

const signupSchema = z.object({
  name: z.string().trim().min(2).max(80),
  identifier: identifierField,
  password: passwordField,
});
const loginSchema = z.object({ identifier: identifierField, password: z.string().min(1).max(128) });
const forgotSchema = z.object({ identifier: identifierField });
const purposeField = z.enum(['signup', 'login', 'reset']);
const resendSchema = z.object({ identifier: identifierField, purpose: purposeField });
const verifySchema = z.object({
  identifier: identifierField,
  purpose: purposeField,
  code: z.string().trim().regex(/^\d{6}$/),
});
const resetSchema = z.object({ resetToken: z.string().min(10).max(200), password: passwordField });

function bearer(req: Request): string | null {
  const header = req.header('authorization') ?? '';
  return header.startsWith('Bearer ') ? header.slice(7).trim() : null;
}

/** Adds the signed-in person to the request, or answers 401. */
export function requireUser(deps: Pick<AuthDeps, 'users' | 'sessions'>) {
  return async (req: Request, res: Response, next: NextFunction) => {
    try {
      const token = bearer(req);
      const session = token ? await deps.sessions.get(hashToken(token)) : undefined;
      if (!session || Date.parse(session.expiresAt) < Date.now()) {
        if (session) await deps.sessions.delete(session.id);
        res.status(401).json({ error: 'Please log in again.', code: 'unauthorized' });
        return;
      }
      const user = await deps.users.get(session.userId);
      if (!user || !user.verified) {
        res.status(401).json({ error: 'Please log in again.', code: 'unauthorized' });
        return;
      }
      req.user = user;
      req.sessionId = session.id;
      next();
    } catch (error) {
      next(error);
    }
  };
}

export function registerAuthRoutes(app: Express, deps: AuthDeps): void {
  const { users, sessions, otp } = deps;
  const loginThrottle = new FailureThrottle();
  const codeThrottle = new FailureThrottle(10, 15 * 60_000);
  const resetTokens = new Map<string, { userId: string; expiresAt: number }>();

  /** Express 4 does not catch errors inside async handlers, so send them to the error handler. */
  const h =
    (fn: (req: Request, res: Response) => Promise<unknown>) =>
    (req: Request, res: Response, next: NextFunction) => {
      fn(req, res).catch(next);
    };

  const badRequest = (res: Response, message = 'Please check your details and try again.') =>
    res.status(400).json({ error: message });

  async function sendCode(purpose: OtpPurpose, to: Identifier, res: Response): Promise<boolean> {
    try {
      const code = await otp.issue(purpose, to);
      console.log(`[auth] ${purpose} code sent to ${mask(to)}`);
      console.log(`[auth] ${purpose} code sent to ${mask(to)}`);
      res.json({ ok: true, ...(deps.exposeCodes ? { devCode: code } : {}) });
    } catch (error) {
      if (error instanceof RateLimitError) {
        res.status(429).json({ error: error.message, retryAfter: error.retryAfterSeconds });
      } else if (error instanceof OtpUnavailableError) {
        console.warn(`[auth] could not send ${purpose} code to ${mask(to)}: ${error.message}`);
        res.status(400).json({ error: error.message });
      } else {
        console.error(`[auth] could not send ${purpose} code to ${mask(to)}:`, error);
        res.status(502).json({ error: 'We could not send the code. Please try again.' });
      }
      return false;
    }
    return true;
  }

  async function startSession(user: User): Promise<string> {
    const token = newToken();
    const now = Date.now();
    await sessions.put({
      id: hashToken(token),
      userId: user.id,
      createdAt: new Date(now).toISOString(),
      expiresAt: new Date(now + SESSION_DAYS * 86_400_000).toISOString(),
    });
    return token;
  }

  app.post('/api/auth/signup', h(async (req, res) => {
    const parsed = signupSchema.safeParse(req.body);
    const identifier = parsed.success ? parseIdentifier(parsed.data.identifier) : null;
    if (!parsed.success || !identifier) return badRequest(res);

    const existing = await users.findByIdentifier(identifier);
    if (existing?.verified) {
      return res.status(409).json({
        error: `An account with this ${identifier.kind === 'email' ? 'email' : 'phone number'} already exists. Log in instead.`,
      });
    }
    // Someone who never finished signing up can start again with new details.
    const user: User = {
      id: existing?.id ?? randomUUID(),
      name: parsed.data.name,
      ...(identifier.kind === 'email' ? { email: identifier.value } : { phone: identifier.value }),
      passwordHash: await hashPassword(parsed.data.password),
      verified: false,
      createdAt: existing?.createdAt ?? new Date().toISOString(),
    };
    await users.put(user);
    await sendCode('signup', identifier, res);
  }));

  app.post('/api/auth/login', h(async (req, res) => {
    const parsed = loginSchema.safeParse(req.body);
    const identifier = parsed.success ? parseIdentifier(parsed.data.identifier) : null;
    if (!parsed.success || !identifier) return badRequest(res, 'Email or password is incorrect.');

    const key = identifierKey(identifier);
    const wait = loginThrottle.blockedFor(key);
    if (wait > 0) {
      return res.status(429).json({
        error: `Too many tries. Try again in ${Math.ceil(wait / 60)} minutes, or reset your password.`,
        retryAfter: wait,
      });
    }

    const user = await users.findByIdentifier(identifier);
    const passwordOk = await verifyPassword(parsed.data.password, user?.passwordHash ?? dummyPasswordHash);
    if (!user || !user.verified || !passwordOk) {
      loginThrottle.fail(key);
      return res.status(401).json({
        error: `${identifier.kind === 'email' ? 'Email' : 'Phone number'} or password is incorrect.`,
      });
    }
    loginThrottle.clear(key);
    await sendCode('login', identifier, res);
  }));

  app.post('/api/auth/forgot', h(async (req, res) => {
    const parsed = forgotSchema.safeParse(req.body);
    const identifier = parsed.success ? parseIdentifier(parsed.data.identifier) : null;
    if (!identifier) return badRequest(res);
    const user = await users.findByIdentifier(identifier);
    if (!user?.verified) {
      // Same answer whether or not an account exists, so nobody can check who is a customer.
      return res.json({ ok: true });
    }
    await sendCode('reset', identifier, res);
  }));

  app.post('/api/auth/resend', h(async (req, res) => {
    const parsed = resendSchema.safeParse(req.body);
    const identifier = parsed.success ? parseIdentifier(parsed.data.identifier) : null;
    if (!parsed.success || !identifier) return badRequest(res);
    const user = await users.findByIdentifier(identifier);
    const { purpose } = parsed.data;
    const allowed = user && (purpose === 'signup' ? !user.verified : user.verified);
    if (!allowed) return res.json({ ok: true });
    await sendCode(purpose, identifier, res);
  }));

  app.post('/api/auth/verify', h(async (req, res) => {
    const parsed = verifySchema.safeParse(req.body);
    const identifier = parsed.success ? parseIdentifier(parsed.data.identifier) : null;
    if (!parsed.success || !identifier) return badRequest(res, 'Enter the 6-digit code.');
    const { purpose, code } = parsed.data;

    const throttleKey = identifierKey(identifier);
    const wait = codeThrottle.blockedFor(throttleKey);
    if (wait > 0) {
      return res.status(429).json({ error: 'Too many wrong codes. Try again later.', retryAfter: wait });
    }

    const result = otp.verify(purpose, identifier, code);
    if (result === 'wrong') {
      codeThrottle.fail(throttleKey);
      return res.status(400).json({ error: 'That code is incorrect.', code: 'wrong_code' });
    }
    if (result === 'expired') {
      return res.status(400).json({
        error: 'That code expired or was used too many times. Ask for a new one.',
        code: 'code_expired',
      });
    }
    codeThrottle.clear(throttleKey);

    const user = await users.findByIdentifier(identifier);
    if (!user) return badRequest(res);

    if (purpose === 'reset') {
      const resetToken = newToken();
      resetTokens.set(hashToken(resetToken), {
        userId: user.id,
        expiresAt: Date.now() + RESET_MINUTES * 60_000,
      });
      return res.json({ resetToken });
    }

    if (purpose === 'signup' && !user.verified) {
      user.verified = true;
      await users.put(user);
    }
    if (!user.verified) return badRequest(res);
    res.json({ token: await startSession(user), user: publicUser(user) });
  }));

  app.post('/api/auth/reset', h(async (req, res) => {
    const parsed = resetSchema.safeParse(req.body);
    if (!parsed.success) return badRequest(res, 'Choose a password with at least 8 characters.');
    const key = hashToken(parsed.data.resetToken);
    const entry = resetTokens.get(key);
    resetTokens.delete(key); // one use only
    if (!entry || entry.expiresAt < Date.now()) {
      return res.status(400).json({ error: 'This reset link expired. Start again.', code: 'code_expired' });
    }
    const user = await users.get(entry.userId);
    if (!user) return badRequest(res);
    user.passwordHash = await hashPassword(parsed.data.password);
    await users.put(user);
    await sessions.deleteForUser(user.id); // log out everywhere
    res.json({ ok: true });
  }));

  const needUser = requireUser(deps);

  app.get('/api/me', needUser, (req, res) => {
    res.json({ user: publicUser(req.user as User) });
  });

  app.post('/api/auth/logout', needUser, h(async (req, res) => {
    await sessions.delete(req.sessionId as string);
    res.json({ ok: true });
  }));
}
