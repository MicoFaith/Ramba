import { randomUUID } from 'node:crypto';
import { config } from './config.js';
import type {
  DeliveryBy,
  Listing,
  ListingStore,
  Order,
  OrderLine,
  OrderStore,
  Shipment,
  ShipmentStatus,
  Transfer,
  TransferStore,
  User,
  UserStore,
} from './store.js';

export interface MarketDb {
  orders: OrderStore;
  users: UserStore;
  listings: ListingStore;
  transfers: TransferStore;
}

/** A problem with a plain message that is safe to show people. */
export class MarketError extends Error {
  constructor(
    message: string,
    readonly status = 400,
  ) {
    super(message);
  }
}

// One thing at a time while stock and money change, so two people cannot buy the same last chair.
let queue: Promise<unknown> = Promise.resolve();
export function exclusive<T>(job: () => Promise<T>): Promise<T> {
  const run = queue.then(job, job);
  queue = run.catch(() => undefined);
  return run;
}

const now = () => new Date().toISOString();

// ---------------------------------------------------------------- building an order

export interface ItemInput {
  productId: string;
  quantity: number;
  /** Set to rent instead of buy. */
  rentDays?: number;
}

export interface BuiltOrder {
  lines: OrderLine[];
  totalFrw: number;
}

export function firstName(name: string): string {
  return name.trim().split(/\s+/)[0] ?? name;
}

/** Checks the items against the listings and prices them. Nothing from the app's side is trusted. */
export async function priceItems(db: MarketDb, buyer: User, items: ItemInput[]): Promise<BuiltOrder> {
  const lines: OrderLine[] = [];
  const wanted = new Map<string, number>();

  for (const item of items) {
    const listing = await db.listings.get(item.productId);
    if (!listing || listing.status !== 'active') {
      throw new MarketError('One of the items is no longer available.');
    }
    if (listing.sellerId === buyer.id) throw new MarketError('You cannot buy or rent your own item.');
    if (listing.kind === 'donate') {
      throw new MarketError('Donated items can only be claimed by registered organisations.');
    }

    const renting = item.rentDays !== undefined;
    let line: OrderLine;
    if (renting) {
      const days = item.rentDays as number;
      if (listing.kind !== 'rent' || listing.rentPerDayFrw <= 0) {
        throw new MarketError(`${listing.title} is not available to rent.`);
      }
      if (days < 1 || days > config.market.maxRentDays) {
        throw new MarketError(`You can rent for 1 to ${config.market.maxRentDays} days.`);
      }
      if (item.quantity !== 1 && listing.quantity < 2) {
        throw new MarketError(`Only 1 ${listing.title} is available to rent.`);
      }
      line = {
        productId: listing.id,
        name: listing.title,
        quantity: item.quantity,
        unitPriceFrw: listing.rentPerDayFrw * days,
        mode: 'rent',
        rentDays: days,
        depositFrw: listing.depositFrw,
      };
    } else {
      if (listing.kind !== 'sale' || listing.priceFrw <= 0) {
        throw new MarketError(`${listing.title} is not for sale.${listing.kind === 'rent' ? ' You can rent it.' : ''}`);
      }
      line = {
        productId: listing.id,
        name: listing.title,
        quantity: item.quantity,
        unitPriceFrw: listing.priceFrw,
        mode: 'buy',
      };
    }
    line.sellerId = listing.sellerId;
    line.sellerName = listing.sellerName;
    line.delivery = listing.delivery;
    if (listing.photos[0]) line.photo = listing.photos[0];
    lines.push(line);

    const total = (wanted.get(listing.id) ?? 0) + item.quantity;
    wanted.set(listing.id, total);
    if (total > listing.quantity) {
      throw new MarketError(
        listing.quantity <= 0
          ? `${listing.title} has just been taken.`
          : `Only ${listing.quantity} of ${listing.title} ${listing.quantity === 1 ? 'is' : 'are'} available.`,
      );
    }
  }
  return { lines, totalFrw: lines.reduce((sum, line) => sum + lineTotal(line), 0) };
}

export const lineTotal = (line: OrderLine): number =>
  line.unitPriceFrw * line.quantity + (line.depositFrw ?? 0) * line.quantity;

/** Takes the items out of stock while an order is open. */
export async function reserveStock(db: MarketDb, lines: OrderLine[]): Promise<void> {
  for (const line of lines) {
    const listing = await db.listings.get(line.productId);
    if (listing) await db.listings.put({ ...listing, quantity: Math.max(0, listing.quantity - line.quantity) });
  }
}

async function releaseStock(db: MarketDb, lines: OrderLine[]): Promise<void> {
  for (const line of lines) {
    const listing = await db.listings.get(line.productId);
    if (listing) await db.listings.put({ ...listing, quantity: listing.quantity + line.quantity });
  }
}

/** One shipment for each seller (and delivery choice) in the order. */
export function makeShipments(orderId: string, lines: OrderLine[], status: ShipmentStatus): Shipment[] {
  const groups = new Map<string, { sellerId: string; sellerName: string; deliveryBy: DeliveryBy; lineIndexes: number[] }>();
  lines.forEach((line, index) => {
    const sellerId = line.sellerId ?? 'ramba';
    const deliveryBy = line.delivery ?? 'ramba';
    const key = `${sellerId}|${deliveryBy}`;
    const group = groups.get(key) ?? {
      sellerId,
      sellerName: line.sellerName ?? 'Ramba',
      deliveryBy,
      lineIndexes: [],
    };
    group.lineIndexes.push(index);
    groups.set(key, group);
  });
  const at = now();
  return [...groups.values()].map((group, n) => ({
    id: `${orderId}-${n + 1}`,
    ...group,
    status,
    createdAt: at,
    updatedAt: at,
    history: [{ status, at }],
  }));
}

// ---------------------------------------------------------------- money

export interface Figures {
  /** What the seller earns before Ramba's share: sale prices and rental fees. */
  grossFrw: number;
  feeFrw: number;
  netFrw: number;
  /** Refundable deposits. */
  depositFrw: number;
}

export function figures(order: Order, shipment: Shipment): Figures {
  let grossFrw = 0;
  let depositFrw = 0;
  for (const index of shipment.lineIndexes) {
    const line = order.lines[index];
    if (!line) continue;
    grossFrw += line.unitPriceFrw * line.quantity;
    depositFrw += (line.depositFrw ?? 0) * line.quantity;
  }
  const feeFrw = shipment.sellerId === 'ramba' ? 0 : Math.round((grossFrw * config.market.feePercent) / 100);
  return { grossFrw, feeFrw, netFrw: grossFrw - feeFrw, depositFrw };
}

/** In mock mode transfers are "sent" at once. With real MoMo they wait for Ramba to send them. */
export interface Settings {
  autoSendTransfers: boolean;
}

async function addTransfer(
  db: MarketDb,
  settings: Settings,
  transfer: Omit<Transfer, 'id' | 'status' | 'createdAt'>,
): Promise<void> {
  if (transfer.netFrw <= 0) return;
  const at = now();
  await db.transfers.put({
    ...transfer,
    id: `T-${randomUUID().slice(0, 8)}`,
    status: settings.autoSendTransfers ? 'paid' : 'pending',
    createdAt: at,
    ...(settings.autoSendTransfers ? { paidAt: at } : {}),
  });
}

async function refund(
  db: MarketDb,
  settings: Settings,
  order: Order,
  shipment: Shipment,
  amountFrw: number,
  reason: string,
): Promise<void> {
  if (!order.userId || !order.momo || amountFrw <= 0) return;
  await addTransfer(db, settings, {
    type: 'refund',
    orderId: order.id,
    shipmentId: shipment.id,
    userId: order.userId,
    phone: order.momo.phone,
    grossFrw: amountFrw,
    feeFrw: 0,
    netFrw: amountFrw,
    reason,
  });
}

// ---------------------------------------------------------------- progress

function setStatus(shipment: Shipment, status: ShipmentStatus): void {
  const at = now();
  shipment.status = status;
  shipment.updatedAt = at;
  shipment.history.push({ status, at });
}

const OPEN: ShipmentStatus[] = ['awaiting_seller', 'preparing', 'ramba_arranging', 'on_the_way', 'with_renter'];

/** Called once MTN confirms the money (or at once for a donation). */
export function markPaid(order: Order): void {
  for (const shipment of order.shipments ?? []) {
    if (shipment.status !== 'awaiting_payment') continue;
    if (shipment.sellerId === 'ramba') {
      setStatus(shipment, 'ramba_arranging');
      // Demo / mock: Ramba "dispatches" at once so a judge can open the order
      // and tap "I received it" without an admin step.
      if (config.mode === 'mock') setStatus(shipment, 'on_the_way');
    } else {
      setStatus(shipment, 'awaiting_seller');
    }
  }
}

/** The payment was declined or timed out: nothing was taken, so the items go back on sale. */
export async function markPaymentFailed(db: MarketDb, order: Order): Promise<void> {
  let released = false;
  for (const shipment of order.shipments ?? []) {
    if (shipment.status === 'awaiting_payment') {
      setStatus(shipment, 'cancelled');
      released = true;
    }
  }
  if (released) await releaseStock(db, order.lines);
}

export type Action = 'accept' | 'decline' | 'dispatch' | 'received' | 'returned' | 'cancel';
export type Actor = { kind: 'user'; id: string } | { kind: 'admin' };

/** What this person may do to this shipment right now. */
export function allowedActions(order: Order, shipment: Shipment, actor: Actor): Action[] {
  const admin = actor.kind === 'admin';
  const seller = admin || (actor.kind === 'user' && actor.id === shipment.sellerId);
  const buyer = admin || (actor.kind === 'user' && actor.id === order.userId);
  const rented = shipment.lineIndexes.some((index) => order.lines[index]?.mode === 'rent');
  const actions: Action[] = [];
  switch (shipment.status) {
    case 'awaiting_seller':
      if (seller) actions.push('accept', 'decline');
      if (buyer) actions.push('cancel');
      break;
    case 'preparing':
      if (seller) actions.push('dispatch');
      if (buyer) actions.push('cancel');
      break;
    case 'ramba_arranging':
      if (admin) actions.push('dispatch');
      if (buyer) actions.push('cancel');
      break;
    case 'on_the_way':
      if (buyer) actions.push('received');
      break;
    case 'with_renter':
      if (seller && rented) actions.push('returned');
      break;
    default:
      break;
  }
  return [...new Set(actions)];
}

async function finish(db: MarketDb, settings: Settings, order: Order, shipment: Shipment): Promise<void> {
  const money = figures(order, shipment);
  setStatus(shipment, 'completed');
  if (shipment.sellerId !== 'ramba') {
    const seller = await db.users.get(shipment.sellerId);
    await addTransfer(db, settings, {
      type: 'seller_payout',
      orderId: order.id,
      shipmentId: shipment.id,
      userId: shipment.sellerId,
      phone: seller?.payoutPhone ?? '',
      grossFrw: money.grossFrw,
      feeFrw: money.feeFrw,
      netFrw: money.netFrw,
      reason: `Order ${order.id}`,
    });
  }
}

/** Applies one step. Throws a MarketError if it is not allowed right now. */
export async function applyAction(
  db: MarketDb,
  settings: Settings,
  order: Order,
  shipmentId: string,
  action: Action,
  actor: Actor,
  note?: string,
): Promise<Shipment> {
  const shipment = order.shipments?.find((s) => s.id === shipmentId);
  if (!shipment) throw new MarketError('Delivery not found.', 404);
  if (!allowedActions(order, shipment, actor).includes(action)) {
    throw new MarketError('That is not possible at this step.', 409);
  }
  const money = figures(order, shipment);
  const lines = shipment.lineIndexes.map((index) => order.lines[index]).filter((l): l is OrderLine => !!l);

  switch (action) {
    case 'accept':
      if (shipment.deliveryBy === 'ramba') {
        setStatus(shipment, 'ramba_arranging');
        // Mock demo: skip the admin dispatch queue so peer + Ramba delivery
        // can finish end-to-end in one sitting.
        if (config.mode === 'mock') setStatus(shipment, 'on_the_way');
      } else {
        setStatus(shipment, 'preparing');
      }
      break;
    case 'dispatch':
      setStatus(shipment, 'on_the_way');
      break;
    case 'decline':
    case 'cancel': {
      if (note) shipment.note = note;
      setStatus(shipment, 'cancelled');
      await releaseStock(db, lines);
      await refund(
        db,
        settings,
        order,
        shipment,
        money.grossFrw + money.depositFrw,
        action === 'decline' ? 'The seller could not provide the item' : 'Cancelled before delivery',
      );
      break;
    }
    case 'received': {
      const rented = lines.find((line) => line.mode === 'rent');
      if (rented) {
        setStatus(shipment, 'with_renter');
        shipment.rentEndsAt = new Date(Date.now() + (rented.rentDays ?? 1) * 86_400_000).toISOString();
      } else {
        await finish(db, settings, order, shipment);
      }
      break;
    }
    case 'returned':
      await finish(db, settings, order, shipment);
      await releaseStock(db, lines);
      await refund(db, settings, order, shipment, money.depositFrw, 'Deposit returned');
      break;
  }

  if (order.shipments?.every((s) => s.status === 'cancelled')) {
    order.status = order.status === 'payment_failed' ? 'payment_failed' : 'cancelled';
  }
  order.updatedAt = now();
  await db.orders.put(order);
  return shipment;
}

/** A delivery nobody confirmed counts as received after a few days, so sellers are not left waiting. */
export async function settleOverdue(db: MarketDb, settings: Settings, order: Order): Promise<Order> {
  const limit = config.market.autoCompleteDays * 86_400_000;
  for (const shipment of order.shipments ?? []) {
    if (shipment.status === 'on_the_way' && Date.now() - Date.parse(shipment.updatedAt) > limit) {
      await applyAction(db, settings, order, shipment.id, 'received', { kind: 'admin' });
    }
  }
  return order;
}

export const isOpen = (status: ShipmentStatus): boolean => OPEN.includes(status);

export type { Listing };
