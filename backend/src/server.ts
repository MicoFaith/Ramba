import cors from 'cors';
import express, { type Express, type NextFunction, type Request, type Response } from 'express';
import { z } from 'zod';
import { findItem } from './catalog.js';
import { config } from './config.js';
import { newReferenceId, type PaymentProvider } from './momo.js';
import { isMtnNumber, normalizeRwandaPhone } from './phone.js';
import { registerAuthRoutes, requireUser } from './auth.js';
import { createOtpSender } from './otp-senders.js';
import { OtpService } from './security.js';
import { type Order, type OrderStore, type SessionStore, type User, type UserStore } from './store.js';

const createOrderSchema = z.object({
  items: z
    .array(
      z.object({
        productId: z.string().min(1),
        quantity: z.number().int().min(1).max(9),
      }),
    )
    .min(1)
    .max(30),
  customer: z.object({
    name: z.string().trim().min(2).max(80),
    phone: z.string().trim().min(6).max(20),
    address: z.string().trim().min(4).max(200),
  }),
  paymentMethod: z.enum(['momo', 'cash']),
});

/** What the app is allowed to see. */
function publicOrder(order: Order) {
  return {
    id: order.id,
    status: order.status,
    totalFrw: order.totalFrw,
    paymentMethod: order.paymentMethod,
    itemCount: order.lines.reduce((sum, line) => sum + line.quantity, 0),
    reason: order.momo?.reason ?? null,
    mode: config.mode,
    createdAt: order.createdAt,
    lines: order.lines,
    customer: order.customer,
  };
}

/** Sandbox test numbers (467...) are not Rwandan, so let them through in test modes only. */
function resolvePayerPhone(input: string): string | null {
  const digits = input.replace(/\D/g, '');
  if (config.mode === 'sandbox' && /^[45]673312345\d$/.test(digits)) return digits;
  const normalized = normalizeRwandaPhone(input);
  return normalized && isMtnNumber(normalized) ? normalized : null;
}

const STALE_AFTER_MS = 15 * 60_000;

export interface Database {
  orders: OrderStore;
  users: UserStore;
  sessions: SessionStore;
}

export function createApp(
  provider: PaymentProvider,
  db: Database,
  otp: OtpService = new OtpService(createOtpSender()),
): Express {
  const store = db.orders;
  const app = express();
  app.use(cors());
  app.use(express.json({ limit: '50kb' }));

  registerAuthRoutes(app, {
    users: db.users,
    sessions: db.sessions,
    otp,
    exposeCodes: config.otpMode === 'dev',
  });
  const needUser = requireUser(db);

  /** Express 4 does not catch errors inside async handlers, so send them to the error handler. */
  const h =
    (fn: (req: Request, res: Response) => Promise<unknown>) =>
    (req: Request, res: Response, next: NextFunction) => {
      fn(req, res).catch(next);
    };

  /** Asks MTN where a payment stands and saves the answer. */
  async function refresh(order: Order): Promise<Order> {
    if (order.status !== 'pending_payment' || !order.momo) return order;
    const status = await provider.getStatus(order.momo.referenceId);
    if (status.state === 'PENDING') {
      // MTN stops waiting for the customer after a while, so we do too.
      if (Date.now() - Date.parse(order.createdAt) < STALE_AFTER_MS) return order;
      const expired: Order = {
        ...order,
        status: 'payment_failed',
        momo: { ...order.momo, reason: 'The payment was not approved in time.' },
        updatedAt: new Date().toISOString(),
      };
      await store.put(expired);
      return expired;
    }
    const next: Order = {
      ...order,
      status: status.state === 'SUCCESSFUL' ? 'paid' : 'payment_failed',
      momo: { ...order.momo, reason: status.reason },
      updatedAt: new Date().toISOString(),
    };
    await store.put(next);
    return next;
  }

  app.get('/api/health', (_req, res) => {
    res.json({ ok: true, mode: config.mode, provider: provider.name, currency: config.momo.currency });
  });

  app.post('/api/orders', needUser, h(async (req: Request, res: Response) => {
    const user = req.user as User;
    const parsed = createOrderSchema.safeParse(req.body);
    if (!parsed.success) {
      res.status(400).json({ error: 'Please check your details and try again.' });
      return;
    }
    const { items, customer, paymentMethod } = parsed.data;

    // Price everything here, never trust the app's numbers.
    const lines: Order['lines'] = [];
    for (const item of items) {
      const product = findItem(item.productId);
      if (!product) {
        res.status(400).json({ error: 'One of the products is no longer available.' });
        return;
      }
      lines.push({
        productId: product.id,
        name: product.name,
        quantity: item.quantity,
        unitPriceFrw: product.priceFrw,
      });
    }
    const totalFrw = lines.reduce((sum, line) => sum + line.unitPriceFrw * line.quantity, 0);

    let payerPhone: string | null = null;
    if (paymentMethod === 'momo') {
      payerPhone = resolvePayerPhone(customer.phone);
      if (!payerPhone) {
        res.status(400).json({
          error: 'MTN MoMo needs an MTN number starting 078 or 079. Use another number or pay on handover.',
        });
        return;
      }
    }

    const now = new Date().toISOString();
    const order: Order = {
      id: await store.nextId(),
      userId: user.id,
      createdAt: now,
      updatedAt: now,
      lines,
      totalFrw,
      customer,
      paymentMethod,
      status: paymentMethod === 'cash' ? 'confirmed' : 'pending_payment',
    };

    if (paymentMethod === 'momo' && payerPhone) {
      const referenceId = newReferenceId();
      order.momo = { referenceId, phone: payerPhone };
      try {
        await provider.requestToPay({
          referenceId,
          amount: totalFrw,
          phone: payerPhone,
          externalId: order.id,
          message: `Ramba order ${order.id}`,
        });
      } catch (error) {
        console.error(`MoMo request failed for ${order.id}:`, error);
        order.status = 'payment_failed';
        order.momo.reason = 'We could not reach MTN MoMo. Please try again.';
      }
    }

    await store.put(order);
    res.status(201).json(publicOrder(order));
  }));

  /** Like refresh, but a failed check just keeps what we know. The app asks again soon. */
  async function refreshQuietly(order: Order): Promise<Order> {
    try {
      return await refresh(order);
    } catch (error) {
      console.error(`Status check failed for ${order.id}:`, error);
      return order;
    }
  }

  // The signed-in customer's history, newest first.
  app.get('/api/orders', needUser, h(async (req, res) => {
    const user = req.user as User;
    const orders = await store.listByUser(user.id);
    const fresh = await Promise.all(orders.map((order) => refreshQuietly(order)));
    res.json({ orders: fresh.map(publicOrder) });
  }));

  app.get('/api/orders/:id', needUser, h(async (req, res) => {
    const user = req.user as User;
    const order = await store.get(String(req.params.id));
    // The same answer for "not found" and "someone else's order" so ids can't be probed.
    if (!order || order.userId !== user.id) {
      res.status(404).json({ error: 'Order not found.' });
      return;
    }
    res.json(publicOrder(await refreshQuietly(order)));
  }));

  // MTN calls this the moment a payment finishes. We never trust what it says:
  // we ask MTN directly (refresh) before marking anything paid.
  const callback = h(async (req, res) => {
    const externalId = typeof req.body?.externalId === 'string' ? req.body.externalId : '';
    const order = await store.get(externalId);
    if (order) await refreshQuietly(order);
    res.sendStatus(200);
  });
  app.put('/api/momo/callback', callback);
  app.post('/api/momo/callback', callback);

  app.use((error: unknown, _req: Request, res: Response, _next: NextFunction) => {
    if (error instanceof SyntaxError) {
      res.status(400).json({ error: 'Please check your details and try again.' });
      return;
    }
    console.error('Unexpected error:', error);
    res.status(500).json({ error: 'Something went wrong on our side. Please try again.' });
  });

  return app;
}
