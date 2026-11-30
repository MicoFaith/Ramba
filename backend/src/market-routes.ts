import { randomBytes } from 'node:crypto';
import { access, mkdir, writeFile } from 'node:fs/promises';
import path from 'node:path';
import express, { type Express, type NextFunction, type Request, type Response } from 'express';
import { z } from 'zod';
import { requireUser } from './auth.js';
import { config } from './config.js';
import {
  applyAction,
  exclusive,
  firstName,
  isOpen,
  makeShipments,
  markPaid,
  markPaymentFailed,
  MarketError,
  priceItems,
  reserveStock,
  settleOverdue,
  figures,
  type Action,
  type Actor,
  type MarketDb,
  type Settings,
} from './market.js';
import { newReferenceId, type PaymentProvider } from './momo.js';
import { checkPrices, depositRange, priceGuide, type PricedKind } from './pricing.js';
import { isMtnNumber, normalizeRwandaPhone } from './phone.js';
import type { Listing, Order, ReviewStore, SessionStore, User, UserStore } from './store.js';
import { publicListing, publicOrder, publicSale, type Rating } from './views.js';

export interface Deps extends MarketDb {
  reviews: ReviewStore;
  sessions: SessionStore;
  users: UserStore;
  provider: PaymentProvider;
  settings: Settings;
  uploadsDir: string;
}

const STALE_AFTER_MS = 15 * 60_000;

const categories = ['living_room', 'bedroom', 'dining', 'storage', 'equipment'] as const;
const photoPath = /^\/uploads\/[a-f0-9]{32}\.(jpg|png|webp)$/;

const itemSchema = z.object({
  productId: z.string().min(1),
  quantity: z.number().int().min(1).max(40),
  rentDays: z.number().int().min(1).max(365).optional(),
});

const customerSchema = z.object({
  name: z.string().trim().min(2).max(80),
  phone: z.string().trim().min(6).max(20),
  address: z.string().trim().min(4).max(200),
});

const createOrderSchema = z.object({
  items: z.array(itemSchema).min(1).max(30),
  customer: customerSchema,
  paymentMethod: z.literal('momo'),
});

const claimSchema = z.object({
  phone: z.string().trim().min(6).max(20),
  address: z.string().trim().min(4).max(200),
});

const listingSchema = z.object({
  kind: z.enum(['sale', 'rent', 'donate']),
  title: z.string().trim().min(3).max(80),
  description: z.string().trim().min(10).max(1000),
  category: z.enum(categories),
  condition: z.enum(['new', 'like_new', 'good', 'fair']),
  priceFrw: z.number().int().min(0).max(100_000_000).default(0),
  rentPerDayFrw: z.number().int().min(0).max(10_000_000).default(0),
  depositFrw: z.number().int().min(0).max(100_000_000).default(0),
  delivery: z.enum(['ramba', 'seller']),
  district: z.string().trim().min(2).max(40),
  pickupAddress: z.string().trim().min(4).max(200),
  photos: z.array(z.string().regex(photoPath)).max(4).default([]),
  quantity: z.number().int().min(1).max(99).default(1),
  payoutPhone: z.string().trim().max(20).optional(),
});

const orgSchema = z.object({
  name: z.string().trim().min(2).max(80),
  kind: z.enum(['school', 'church', 'ngo', 'hospital', 'other']),
  registrationNumber: z.string().trim().max(40).optional(),
});

const actionSchema = z.object({ reason: z.string().trim().max(200).optional() });
const actions: readonly Action[] = ['accept', 'decline', 'dispatch', 'received', 'returned', 'cancel'];

/** Sandbox test numbers (467...) are not Rwandan, so let them through in test modes only. */
function resolvePayerPhone(input: string): string | null {
  const digits = input.replace(/\D/g, '');
  if (config.mode === 'sandbox' && /^[45]673312345\d$/.test(digits)) return digits;
  const normalized = normalizeRwandaPhone(input);
  return normalized && isMtnNumber(normalized) ? normalized : null;
}

/** Express 4 does not catch errors inside async handlers, so send them to the error handler. */
const h =
  (fn: (req: Request, res: Response) => Promise<unknown>) =>
  (req: Request, res: Response, next: NextFunction) => {
    fn(req, res).catch(next);
  };

function imageType(bytes: Buffer): 'jpg' | 'png' | 'webp' | null {
  if (bytes.length > 12 && bytes[0] === 0xff && bytes[1] === 0xd8 && bytes[2] === 0xff) return 'jpg';
  if (bytes.length > 12 && bytes.subarray(0, 4).equals(Buffer.from([0x89, 0x50, 0x4e, 0x47]))) return 'png';
  if (bytes.length > 12 && bytes.subarray(0, 4).toString() === 'RIFF' && bytes.subarray(8, 12).toString() === 'WEBP') {
    return 'webp';
  }
  return null;
}

export function registerMarketRoutes(app: Express, deps: Deps): { sweep: () => Promise<void> } {
  const { orders, listings, transfers, users, reviews, provider, settings } = deps;
  const needUser = requireUser(deps);

  // ------------------------------------------------------------ keeping orders up to date

  /** Asks MTN where a payment stands, applies it, and settles deliveries nobody confirmed. */
  function refresh(order: Order): Promise<Order> {
    return exclusive(async () => {
      const current = (await orders.get(order.id)) ?? order;
      if (current.status === 'pending_payment' && current.momo) {
        const status = await provider.getStatus(current.momo.referenceId);
        if (status.state === 'SUCCESSFUL') {
          current.status = 'paid';
          markPaid(current);
        } else if (status.state === 'FAILED') {
          current.status = 'payment_failed';
          current.momo = { ...current.momo, reason: status.reason };
          await markPaymentFailed({ orders, users, listings, transfers }, current);
        } else if (Date.now() - Date.parse(current.createdAt) > STALE_AFTER_MS) {
          // MTN stops waiting for the customer after a while, so we do too.
          current.status = 'payment_failed';
          current.momo = { ...current.momo, reason: 'The payment was not approved in time.' };
          await markPaymentFailed({ orders, users, listings, transfers }, current);
        } else {
          return current;
        }
        current.updatedAt = new Date().toISOString();
        await orders.put(current);
      }
      return settleOverdue({ orders, users, listings, transfers }, settings, current);
    });
  }

  /** Like refresh, but a failed check just keeps what we know. The app asks again soon. */
  async function refreshQuietly(order: Order): Promise<Order> {
    try {
      return await refresh(order);
    } catch (error) {
      console.error(`Status check failed for ${order.id}:`, error);
      return order;
    }
  }

  async function sweep(): Promise<void> {
    for (const order of await orders.all()) {
      if (order.status === 'pending_payment' || order.shipments?.some((s) => s.status === 'on_the_way')) {
        await refreshQuietly(order);
      }
    }
  }

  // ------------------------------------------------------------ photos

  // Photos come as base64 inside JSON, so this route needs a bigger limit than the rest.
  app.use('/api/uploads', express.json({ limit: '6mb' }));
  app.post('/api/uploads', needUser, h(async (req, res) => {
    const parsed = z.object({ data: z.string().min(100).max(5_000_000) }).safeParse(req.body);
    if (!parsed.success) {
      res.status(400).json({ error: 'That photo could not be read. Try another one.' });
      return;
    }
    const bytes = Buffer.from(parsed.data.data, 'base64');
    const type = imageType(bytes);
    if (!type || bytes.length > 3_500_000) {
      res.status(400).json({ error: 'Use a JPG, PNG or WebP photo under 3 MB.' });
      return;
    }
    await mkdir(deps.uploadsDir, { recursive: true });
    const name = `${randomBytes(16).toString('hex')}.${type}`;
    await writeFile(path.join(deps.uploadsDir, name), bytes);
    res.status(201).json({ url: `/uploads/${name}` });
  }));
  app.use(
    '/uploads',
    express.static(deps.uploadsDir, {
      maxAge: '365d',
      immutable: true,
      setHeaders: (res) => res.setHeader('X-Content-Type-Options', 'nosniff'),
    }),
  );

  // ------------------------------------------------------------ listings

  /** What a seller should charge: the usual range for this kind of item, and the limits we enforce. */
  app.get('/api/pricing-guide', (req, res) => {
    const parsed = z
      .object({
        kind: z.enum(['sale', 'rent']),
        category: z.enum(categories),
        condition: z.enum(['new', 'like_new', 'good', 'fair']),
      })
      .safeParse(req.query);
    if (!parsed.success) {
      res.status(400).json({ error: 'Choose sale or rent, a category and a condition.' });
      return;
    }
    const { kind, category, condition } = parsed.data;
    res.json({ guide: priceGuide(kind, category, condition, config.market.feePercent) });
  });

  app.get('/api/listings', h(async (req, res) => {
    const kind =
      req.query.kind === 'sale' || req.query.kind === 'rent' || req.query.kind === 'donate'
        ? req.query.kind
        : undefined;
    const viewerId = await optionalUserId(req);
    const ratings = await ratingMap();
    const all = (await listings.all())
      .filter((l) => l.status === 'active' && l.quantity > 0 && (!kind || l.kind === kind))
      .sort((a, b) => b.createdAt.localeCompare(a.createdAt))
      .slice(0, 300);
    res.json({ listings: all.map((l) => publicListing(l, viewerId, ratings.get(l.id))) });
  }));

  app.get('/api/listings/mine', needUser, h(async (req, res) => {
    const user = req.user as User;
    const ratings = await ratingMap();
    const mine = (await listings.all())
      .filter((l) => l.sellerId === user.id && l.status === 'active')
      .sort((a, b) => b.createdAt.localeCompare(a.createdAt));
    res.json({ listings: mine.map((l) => publicListing(l, user.id, ratings.get(l.id))) });
  }));

  /** The average rating and number of reviews for every item that has any. */
  async function ratingMap(): Promise<Map<string, Rating>> {
    const sums = new Map<string, { total: number; count: number }>();
    for (const review of await reviews.all()) {
      const entry = sums.get(review.listingId) ?? { total: 0, count: 0 };
      entry.total += review.rating;
      entry.count += 1;
      sums.set(review.listingId, entry);
    }
    return new Map(
      [...sums].map(([id, { total, count }]) => [id, { average: Math.round((total / count) * 10) / 10, count }]),
    );
  }

  async function optionalUserId(req: Request): Promise<string | undefined> {
    const header = req.header('authorization') ?? '';
    if (!header.startsWith('Bearer ')) return undefined;
    const { hashToken } = await import('./security.js');
    const session = await deps.sessions.get(hashToken(header.slice(7).trim()));
    return session && Date.parse(session.expiresAt) > Date.now() ? session.userId : undefined;
  }

  app.get('/api/listings/:id', h(async (req, res) => {
    const listing = await listings.get(String(req.params.id));
    if (!listing || listing.status !== 'active') {
      res.status(404).json({ error: 'This item is no longer available.' });
      return;
    }
    res.json({
      listing: publicListing(listing, await optionalUserId(req), (await ratingMap()).get(listing.id)),
    });
  }));

  // ------------------------------------------------------------ reviews (verified purchases only)

  app.get('/api/listings/:id/reviews', h(async (req, res) => {
    const id = String(req.params.id);
    const list = (await reviews.all())
      .filter((r) => r.listingId === id)
      .sort((a, b) => b.createdAt.localeCompare(a.createdAt))
      .slice(0, 50);
    const rating = (await ratingMap()).get(id);
    res.json({
      average: rating?.average ?? 0,
      count: rating?.count ?? 0,
      reviews: list.map((r) => ({
        id: r.id,
        name: r.userName,
        rating: r.rating,
        comment: r.comment,
        createdAt: r.createdAt,
        verified: true,
      })),
    });
  }));

  app.post('/api/listings/:id/reviews', needUser, h(async (req, res) => {
    const user = req.user as User;
    const parsed = z
      .object({ rating: z.number().int().min(1).max(5), comment: z.string().trim().max(500).default('') })
      .safeParse(req.body);
    if (!parsed.success) {
      res.status(400).json({ error: 'Choose a rating from 1 to 5 stars.' });
      return;
    }
    const listingId = String(req.params.id);
    // Only someone whose order for this item is done may review it.
    const mine = await orders.listByUser(user.id);
    const done = mine.find((order) =>
      order.shipments?.some(
        (s) =>
          s.status === 'completed' &&
          s.lineIndexes.some((i) => order.lines[i]?.productId === listingId && order.lines[i]?.mode !== 'donate'),
      ),
    );
    if (!done) {
      res.status(403).json({ error: 'You can review an item after you have received it.', code: 'not_buyer' });
      return;
    }
    const id = `${listingId}:${user.id}`; // one review each, sending again edits it
    await reviews.put({
      id,
      listingId,
      userId: user.id,
      userName: firstName(user.name),
      orderId: done.id,
      rating: parsed.data.rating,
      comment: parsed.data.comment,
      createdAt: new Date().toISOString(),
    });
    res.status(201).json({ ok: true });
  }));

  app.post('/api/listings', needUser, h(async (req, res) => {
    const user = req.user as User;
    const parsed = listingSchema.safeParse(req.body);
    if (!parsed.success) {
      res.status(400).json({ error: 'Please check the details of your item and try again.' });
      return;
    }
    const input = parsed.data;
    const donating = input.kind === 'donate';
    // One listing, one purpose: only the prices that belong to it are kept.
    const priceFrw = input.kind === 'sale' ? input.priceFrw : 0;
    const rentPerDayFrw = input.kind === 'rent' ? input.rentPerDayFrw : 0;
    // Sellers only choose a daily price. The deposit is set for them unless they send their own.
    const depositFrw =
      input.kind !== 'rent'
        ? 0
        : input.depositFrw > 0
          ? input.depositFrw
          : depositRange(rentPerDayFrw).suggestedFrw;
    if (!donating) {
      const problem = checkPrices(
        { kind: input.kind as PricedKind, category: input.category, condition: input.condition, priceFrw, rentPerDayFrw, depositFrw },
        config.market.feePercent,
      );
      if (problem) {
        res.status(400).json({ error: problem });
        return;
      }
    }

    if (!donating) {
      // Sellers are paid by MoMo, so Ramba needs a number to send the money to.
      const raw = input.payoutPhone ?? (user.payoutPhone ? `+${user.payoutPhone}` : '');
      const phone = normalizeRwandaPhone(raw);
      if (!phone || !isMtnNumber(phone)) {
        res.status(400).json({ error: 'Add the MTN number (078 or 079) where we should send your money.' });
        return;
      }
      if (user.payoutPhone !== phone) await users.put({ ...user, payoutPhone: phone });
    }

    const listing: Listing = {
      id: await listings.nextId(),
      sellerId: user.id,
      sellerName: user.org?.status === 'verified' ? user.org.name : firstName(user.name),
      kind: input.kind,
      title: input.title,
      description: input.description,
      category: input.category,
      condition: input.condition,
      priceFrw,
      rentPerDayFrw,
      depositFrw,
      delivery: input.delivery,
      district: input.district,
      pickupAddress: input.pickupAddress,
      photos: input.photos,
      quantity: input.quantity,
      status: 'active',
      createdAt: new Date().toISOString(),
    };
    for (const photo of listing.photos) {
      try {
        await access(path.join(deps.uploadsDir, path.basename(photo)));
      } catch {
        res.status(400).json({ error: 'One of the photos was not uploaded. Add it again.' });
        return;
      }
    }
    await listings.put(listing);
    res.status(201).json({ listing: publicListing(listing, user.id, undefined) });
  }));

  app.post('/api/listings/:id/remove', needUser, h(async (req, res) => {
    const user = req.user as User;
    const listing = await listings.get(String(req.params.id));
    if (!listing || listing.sellerId !== user.id) {
      res.status(404).json({ error: 'Item not found.' });
      return;
    }
    const busy = (await orders.all()).some((order) =>
      order.shipments?.some(
        (s) => isOpen(s.status) && s.lineIndexes.some((i) => order.lines[i]?.productId === listing.id),
      ),
    );
    if (busy) {
      res.status(409).json({ error: 'Finish the open deliveries for this item before removing it.' });
      return;
    }
    await listings.put({ ...listing, status: 'removed' });
    res.json({ ok: true });
  }));

  // ------------------------------------------------------------ profile: payout number, organisation

  app.post('/api/me/payout', needUser, h(async (req, res) => {
    const user = req.user as User;
    const parsed = z.object({ phone: z.string().trim().min(6).max(20) }).safeParse(req.body);
    const phone = parsed.success ? normalizeRwandaPhone(parsed.data.phone) : null;
    if (!phone || !isMtnNumber(phone)) {
      res.status(400).json({ error: 'Enter an MTN number starting 078 or 079.' });
      return;
    }
    await users.put({ ...user, payoutPhone: phone });
    res.json({ payoutPhone: `+${phone}` });
  }));

  app.post('/api/org/register', needUser, h(async (req, res) => {
    const user = req.user as User;
    const parsed = orgSchema.safeParse(req.body);
    if (!parsed.success) {
      res.status(400).json({ error: 'Enter the name of your organisation.' });
      return;
    }
    const org = {
      ...parsed.data,
      status: config.market.autoVerifyOrgs ? ('verified' as const) : ('pending' as const),
    };
    await users.put({ ...user, org });
    res.json({ org });
  }));

  // ------------------------------------------------------------ orders

  function requestPayment(order: Order, phone: string): Promise<void> {
    return provider.requestToPay({
      referenceId: (order.momo as { referenceId: string }).referenceId,
      amount: order.totalFrw,
      phone,
      externalId: order.id,
      message: `Ramba order ${order.id}`,
    });
  }

  /** Keeps the last delivery address so the next order is filled in for the customer. */
  async function rememberAddress(user: User, address: string): Promise<void> {
    if (user.address === address) return;
    const current = (await users.get(user.id)) ?? user;
    await users.put({ ...current, address });
  }

  app.post('/api/orders', needUser, h(async (req, res) => {
    const user = req.user as User;
    const parsed = createOrderSchema.safeParse(req.body);
    if (!parsed.success) {
      res.status(400).json({ error: 'Please check your details and try again.' });
      return;
    }
    const { items, customer } = parsed.data;
    const payerPhone = resolvePayerPhone(customer.phone);
    if (!payerPhone) {
      res.status(400).json({
        error: 'MTN MoMo needs an MTN number starting 078 or 079. Use another number.',
      });
      return;
    }

    const order = await exclusive(async () => {
      const { lines, totalFrw } = await priceItems(deps, user, items);
      const id = await orders.nextId();
      const created = new Date().toISOString();
      const placed: Order = {
        id,
        userId: user.id,
        createdAt: created,
        updatedAt: created,
        lines,
        totalFrw,
        customer,
        paymentMethod: 'momo',
        status: 'pending_payment',
        shipments: makeShipments(id, lines, 'awaiting_payment'),
        momo: { referenceId: newReferenceId(), phone: payerPhone },
      };
      await reserveStock(deps, lines);
      await orders.put(placed);
      return placed;
    });
    await rememberAddress(user, customer.address);

    try {
      await requestPayment(order, payerPhone);
    } catch (error) {
      console.error(`MoMo request failed for ${order.id}:`, error);
      await exclusive(async () => {
        order.status = 'payment_failed';
        order.momo = { ...(order.momo as NonNullable<Order['momo']>), reason: 'We could not reach MTN MoMo. Please try again.' };
        await markPaymentFailed(deps, order);
        await orders.put(order);
      });
    }
    res.status(201).json(publicOrder(order, user.id));
  }));

  app.post('/api/listings/:id/claim', needUser, h(async (req, res) => {
    const user = req.user as User;
    if (!user.org) {
      res.status(403).json({
        error: 'Only registered organisations can claim donations. Register your organisation first.',
        code: 'not_organisation',
      });
      return;
    }
    if (user.org.status !== 'verified') {
      res.status(403).json({
        error: 'Your organisation is waiting for approval. You can claim donations once it is approved.',
        code: 'org_pending',
      });
      return;
    }
    const parsed = claimSchema.safeParse(req.body);
    const phone = parsed.success ? normalizeRwandaPhone(parsed.data.phone) : null;
    if (!parsed.success || !phone) {
      res.status(400).json({ error: 'Add a phone number and the address to deliver to.' });
      return;
    }

    const order = await exclusive(async () => {
      const listing = await listings.get(String(req.params.id));
      if (!listing || listing.status !== 'active') throw new MarketError('This item is no longer available.', 404);
      if (listing.kind !== 'donate') throw new MarketError('Only donated items can be claimed.');
      if (listing.sellerId === user.id) throw new MarketError('You cannot claim your own donation.');
      if (listing.quantity < 1) throw new MarketError('Someone has just claimed this donation.');

      const lines = [
        {
          productId: listing.id,
          name: listing.title,
          quantity: 1,
          unitPriceFrw: 0,
          mode: 'donate' as const,
          sellerId: listing.sellerId,
          sellerName: listing.sellerName,
          delivery: listing.delivery,
          ...(listing.photos[0] ? { photo: listing.photos[0] } : {}),
        },
      ];
      const id = await orders.nextId();
      const created = new Date().toISOString();
      const placed: Order = {
        id,
        userId: user.id,
        createdAt: created,
        updatedAt: created,
        lines,
        totalFrw: 0,
        customer: { name: user.org?.name ?? user.name, phone: `+${phone}`, address: parsed.data.address },
        paymentMethod: 'donation',
        status: 'confirmed',
        shipments: makeShipments(id, lines, 'awaiting_payment'),
      };
      markPaid(placed); // nothing to pay
      await reserveStock(deps, lines);
      await orders.put(placed);
      return placed;
    });
    res.status(201).json(publicOrder(order, user.id));
  }));

  app.get('/api/orders', needUser, h(async (req, res) => {
    const user = req.user as User;
    const mine = await orders.listByUser(user.id);
    const fresh = await Promise.all(mine.map((order) => refreshQuietly(order)));
    res.json({ orders: fresh.map((order) => publicOrder(order, user.id)) });
  }));

  app.get('/api/orders/:id', needUser, h(async (req, res) => {
    const user = req.user as User;
    const order = await orders.get(String(req.params.id));
    // The same answer for "not found" and "someone else's order" so ids can't be probed.
    if (!order || order.userId !== user.id) {
      res.status(404).json({ error: 'Order not found.' });
      return;
    }
    res.json(publicOrder(await refreshQuietly(order), user.id));
  }));

  // Both the customer (received, cancel) and the seller (accept, decline, dispatch, returned) use this.
  app.post('/api/orders/:orderId/shipments/:shipmentId/:action', needUser, h(async (req, res) => {
    const user = req.user as User;
    const action = String(req.params.action) as Action;
    const found = await orders.get(String(req.params.orderId));
    const shipment = found?.shipments?.find((s) => s.id === String(req.params.shipmentId));
    const involved = found && shipment && (found.userId === user.id || shipment.sellerId === user.id);
    if (!found || !shipment || !involved || !actions.includes(action)) {
      res.status(404).json({ error: 'Delivery not found.' });
      return;
    }
    const note = actionSchema.safeParse(req.body).data?.reason;
    const actor: Actor = { kind: 'user', id: user.id };
    await exclusive(() => applyAction(deps, settings, found, shipment.id, action, actor, note));
    const sellerSide = shipment.sellerId === user.id && found.userId !== user.id;
    res.json(
      sellerSide
        ? { sale: publicSale(found, shipment, user.id) }
        : { order: publicOrder(found, user.id) },
    );
  }));

  // ------------------------------------------------------------ selling

  app.get('/api/sales', needUser, h(async (req, res) => {
    const user = req.user as User;
    const mine = await orders.listBySeller(user.id);
    const fresh = await Promise.all(mine.map((order) => refreshQuietly(order)));
    const sales = fresh.flatMap((order) =>
      (order.shipments ?? [])
        .filter((s) => s.sellerId === user.id && s.status !== 'awaiting_payment')
        .filter((s) => !(order.status === 'payment_failed'))
        .map((s) => publicSale(order, s, user.id)),
    );
    res.json({ sales });
  }));

  /** Order updates for the bell: what happened to my orders, and new orders for my items. */
  app.get('/api/notifications', needUser, h(async (req, res) => {
    const user = req.user as User;
    type Note = { id: string; title: string; body: string; at: string; orderId: string; role: 'buyer' | 'seller' };
    const notes: Note[] = [];
    const namesOf = (order: Order, shipment: { lineIndexes: number[] }) =>
      shipment.lineIndexes.map((i) => order.lines[i]?.name).filter(Boolean).join(', ');

    for (const order of await orders.listByUser(user.id)) {
      for (const shipment of order.shipments ?? []) {
        const names = namesOf(order, shipment);
        shipment.history.forEach((event, n) => {
          const before = shipment.history[n - 1]?.status;
          const text: Record<string, [string, string] | undefined> = {
            awaiting_seller: ['Payment received', `Waiting for ${shipment.sellerName} to confirm ${names}.`],
            preparing: ['Order confirmed', `${shipment.sellerName} is getting ${names} ready.`],
            ramba_arranging: ['Order confirmed', `Ramba is arranging delivery of ${names}.`],
            on_the_way: ['On its way', `${names} is on the way to you.`],
            with_renter: ['Delivered', `${names} is with you. Give it back when your rental ends.`],
            completed: ['Order complete', `${names} is done. You can now rate it.`],
            cancelled:
              before === 'awaiting_payment'
                ? ['Payment did not go through', `Nothing was charged for ${names}.`]
                : ['Order cancelled', `${names} was cancelled. Your money is being returned.`],
          };
          const entry = text[event.status];
          if (entry) {
            notes.push({ id: `b:${shipment.id}:${n}`, title: entry[0], body: entry[1], at: event.at, orderId: order.id, role: 'buyer' });
          }
        });
      }
    }

    for (const order of await orders.listBySeller(user.id)) {
      for (const shipment of order.shipments ?? []) {
        if (shipment.sellerId !== user.id) continue;
        const names = namesOf(order, shipment);
        shipment.history.forEach((event, n) => {
          const before = shipment.history[n - 1]?.status;
          let entry: [string, string] | undefined;
          if (event.status === 'awaiting_seller') entry = ['New order', `Someone ordered ${names}. Accept or decline it.`];
          else if (event.status === 'completed') entry = ['Order complete', `${names} is done. Your money is on its way.`];
          else if (event.status === 'cancelled' && before !== 'awaiting_payment') {
            entry = ['Order cancelled', `The order for ${names} was cancelled.`];
          }
          if (entry) {
            notes.push({ id: `s:${shipment.id}:${n}`, title: entry[0], body: entry[1], at: event.at, orderId: order.id, role: 'seller' });
          }
        });
      }
    }

    notes.sort((a, b) => b.at.localeCompare(a.at));
    res.json({ notifications: notes.slice(0, 40) });
  }));

  app.get('/api/earnings', needUser, h(async (req, res) => {
    const user = req.user as User;
    let onHoldFrw = 0;
    for (const order of await orders.listBySeller(user.id)) {
      for (const shipment of order.shipments ?? []) {
        if (shipment.sellerId === user.id && isOpen(shipment.status)) onHoldFrw += figures(order, shipment).netFrw;
      }
    }
    const mine = (await transfers.all())
      .filter((t) => t.userId === user.id && t.type === 'seller_payout')
      .sort((a, b) => b.createdAt.localeCompare(a.createdAt));
    const sum = (status: 'pending' | 'paid') =>
      mine.filter((t) => t.status === status).reduce((total, t) => total + t.netFrw, 0);
    res.json({
      feePercent: config.market.feePercent,
      payoutPhone: user.payoutPhone ? `+${user.payoutPhone}` : null,
      onHoldFrw,
      pendingFrw: sum('pending'),
      paidFrw: sum('paid'),
      payouts: mine.slice(0, 50).map((t) => ({
        id: t.id,
        orderId: t.orderId,
        grossFrw: t.grossFrw,
        feeFrw: t.feeFrw,
        netFrw: t.netFrw,
        status: t.status,
        createdAt: t.createdAt,
      })),
    });
  }));

  // MTN calls this the moment a payment finishes. We never trust what it says:
  // we ask MTN directly (refresh) before marking anything paid.
  const callback = h(async (req, res) => {
    const externalId = typeof req.body?.externalId === 'string' ? req.body.externalId : '';
    const order = await orders.get(externalId);
    if (order) await refreshQuietly(order);
    res.sendStatus(200);
  });
  app.put('/api/momo/callback', callback);
  app.post('/api/momo/callback', callback);

  // ------------------------------------------------------------ Ramba's team

  const admin = (req: Request, res: Response, next: NextFunction) => {
    const key = req.header('x-admin-key');
    if (!config.market.adminKey || key !== config.market.adminKey) {
      res.status(403).json({ error: 'Not allowed.' });
      return;
    }
    next();
  };

  app.get('/api/admin/overview', admin, h(async (_req, res) => {
    const all = await orders.all();
    const waiting = all.flatMap((order) =>
      (order.shipments ?? [])
        .filter((s) => s.status === 'ramba_arranging')
        .map((s) => ({ orderId: order.id, shipmentId: s.id, seller: s.sellerName, to: order.customer.address })),
    );
    res.json({
      organisationsToApprove: (await users.all())
        .filter((u) => u.org?.status === 'pending')
        .map((u) => ({ userId: u.id, name: u.org?.name, kind: u.org?.kind, registrationNumber: u.org?.registrationNumber })),
      deliveriesForRamba: waiting,
      transfersToSend: (await transfers.all()).filter((t) => t.status === 'pending'),
    });
  }));

  app.post('/api/admin/orgs/:userId/verify', admin, h(async (req, res) => {
    const user = await users.get(String(req.params.userId));
    if (!user?.org) {
      res.status(404).json({ error: 'Organisation not found.' });
      return;
    }
    await users.put({ ...user, org: { ...user.org, status: 'verified' } });
    res.json({ ok: true });
  }));

  app.post('/api/admin/orders/:orderId/shipments/:shipmentId/:action', admin, h(async (req, res) => {
    const action = String(req.params.action) as Action;
    const order = await orders.get(String(req.params.orderId));
    if (!order || !actions.includes(action)) {
      res.status(404).json({ error: 'Delivery not found.' });
      return;
    }
    await exclusive(() =>
      applyAction(deps, settings, order, String(req.params.shipmentId), action, { kind: 'admin' }),
    );
    res.json({ ok: true });
  }));

  app.post('/api/admin/transfers/:id/paid', admin, h(async (req, res) => {
    const transfer = await transfers.get(String(req.params.id));
    if (!transfer) {
      res.status(404).json({ error: 'Transfer not found.' });
      return;
    }
    await transfers.put({ ...transfer, status: 'paid', paidAt: new Date().toISOString() });
    res.json({ ok: true });
  }));

  app.post('/api/admin/listings/:id/remove', admin, h(async (req, res) => {
    const listing = await listings.get(String(req.params.id));
    if (!listing) {
      res.status(404).json({ error: 'Item not found.' });
      return;
    }
    await listings.put({ ...listing, status: 'removed' });
    res.json({ ok: true });
  }));

  return { sweep };
}
