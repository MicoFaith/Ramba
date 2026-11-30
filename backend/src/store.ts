import { mkdir, readFile, writeFile } from 'node:fs/promises';
import path from 'node:path';

/**
 * A small table kept in memory and saved to one JSON file. Fine to start with.
 * Swap for a real database (for example Postgres) before many customers.
 */
export class FileTable<T extends { id: string }> {
  private rows = new Map<string, T>();
  private loaded = false;
  private writing: Promise<void> = Promise.resolve();

  /** Pass null to keep everything in memory only (used by tests). */
  constructor(private readonly file: string | null) {}

  private async load(): Promise<void> {
    if (this.loaded) return;
    this.loaded = true;
    if (!this.file) return;
    try {
      const raw = await readFile(this.file, 'utf8');
      for (const row of JSON.parse(raw) as T[]) this.rows.set(row.id, row);
    } catch {
      // First run: no file yet.
    }
  }

  private save(): void {
    if (!this.file) return;
    const file = this.file;
    const data = JSON.stringify([...this.rows.values()], null, 2);
    this.writing = this.writing
      .then(async () => {
        await mkdir(path.dirname(file), { recursive: true });
        await writeFile(file, data);
      })
      .catch((error) => console.error(`Could not save ${file}:`, error));
  }

  async get(id: string): Promise<T | undefined> {
    await this.load();
    return this.rows.get(id);
  }

  async all(): Promise<T[]> {
    await this.load();
    return [...this.rows.values()];
  }

  async put(row: T): Promise<void> {
    await this.load();
    this.rows.set(row.id, row);
    this.save();
  }

  async delete(id: string): Promise<void> {
    await this.load();
    if (this.rows.delete(id)) this.save();
  }
}

// ---------------------------------------------------------------- listings

/** sale = can be bought and/or rented. donate = free, only registered organisations can claim it. */
/** A listing is for exactly one thing: selling it, renting it out, or giving it away. */
export type ListingKind = 'sale' | 'rent' | 'donate';
export type Condition = 'new' | 'like_new' | 'good' | 'fair';
export type Category = 'living_room' | 'bedroom' | 'dining' | 'storage' | 'equipment';
/** Who arranges the delivery: Ramba's own team, or the seller. */
export type DeliveryBy = 'ramba' | 'seller';

export interface Listing {
  id: string;
  /** The seller's user id, or "ramba" for items Ramba sells itself. */
  sellerId: string;
  sellerName: string;
  kind: ListingKind;
  title: string;
  description: string;
  category: Category;
  condition: Condition;
  /** Price to buy. 0 means it cannot be bought (for example rent only or a donation). */
  priceFrw: number;
  /** Price per day to rent. 0 means it cannot be rented. */
  rentPerDayFrw: number;
  /** Refundable deposit taken with a rental. */
  depositFrw: number;
  delivery: DeliveryBy;
  /** Shown to everyone, for example "Gasabo". */
  district: string;
  /** Only the seller and Ramba see this. Used to collect the item. */
  pickupAddress: string;
  /** Paths such as /uploads/abc.jpg, or empty. */
  photos: string[];
  /** How many are available right now. Used items are usually 1. */
  quantity: number;
  status: 'active' | 'removed';
  createdAt: string;
}

// ---------------------------------------------------------------- orders

/** donation = an organisation claimed a donated item, nothing to pay. */
export type PaymentMethod = 'momo' | 'donation';

/**
 * pending_payment : waiting for the customer to approve on their phone
 * paid            : MTN confirmed the money. Ramba holds it until delivery
 * payment_failed  : declined, cancelled or timed out. The customer can try again
 * confirmed       : a donation, nothing to wait for
 * cancelled       : every part of the order was cancelled and refunded
 */
export type OrderStatus = 'pending_payment' | 'paid' | 'payment_failed' | 'confirmed' | 'cancelled';

export type LineMode = 'buy' | 'rent' | 'donate';

export interface OrderLine {
  productId: string;
  name: string;
  quantity: number;
  /** Buy: price of one. Rent: the rental fee for all the days. Donate: 0. */
  unitPriceFrw: number;
  mode?: LineMode;
  rentDays?: number;
  /** Refundable deposit for one (rentals only). */
  depositFrw?: number;
  sellerId?: string;
  sellerName?: string;
  delivery?: DeliveryBy;
  photo?: string;
}

/**
 * awaiting_payment : the customer has not paid yet
 * awaiting_seller  : paid. The seller must accept or decline
 * preparing        : seller accepted and delivers themselves
 * ramba_arranging  : seller accepted. Ramba is arranging pick-up and delivery
 * on_the_way       : on its way to the customer
 * with_renter      : delivered and rented. Waiting for the return
 * completed        : done. The seller has been paid
 * cancelled        : declined, cancelled or never paid. The customer is refunded
 */
export type ShipmentStatus =
  | 'awaiting_payment'
  | 'awaiting_seller'
  | 'preparing'
  | 'ramba_arranging'
  | 'on_the_way'
  | 'with_renter'
  | 'completed'
  | 'cancelled';

/** The part of an order that comes from one seller. */
export interface Shipment {
  id: string;
  sellerId: string;
  sellerName: string;
  deliveryBy: DeliveryBy;
  /** Positions in the order's lines. */
  lineIndexes: number[];
  status: ShipmentStatus;
  createdAt: string;
  updatedAt: string;
  history: { status: ShipmentStatus; at: string }[];
  /** For rentals: when the item must come back. */
  rentEndsAt?: string;
  note?: string;
}

export interface Order {
  id: string;
  /** The account that placed it. Older orders may not have one. */
  userId?: string;
  createdAt: string;
  updatedAt: string;
  lines: OrderLine[];
  /** Everything the customer pays, deposits included. */
  totalFrw: number;
  customer: { name: string; phone: string; address: string };
  paymentMethod: PaymentMethod;
  status: OrderStatus;
  shipments?: Shipment[];
  momo?: { referenceId: string; phone: string; reason?: string };
}

export class ListingStore {
  private readonly table: FileTable<Listing>;

  constructor(file: string | null) {
    this.table = new FileTable<Listing>(file);
  }

  get(id: string): Promise<Listing | undefined> {
    return this.table.get(id);
  }

  put(listing: Listing): Promise<void> {
    return this.table.put(listing);
  }

  all(): Promise<Listing[]> {
    return this.table.all();
  }

  async nextId(): Promise<string> {
    for (;;) {
      const id = `L-${100000 + Math.floor(Math.random() * 900000)}`;
      if (!(await this.table.get(id))) return id;
    }
  }
}

export class OrderStore {
  private readonly table: FileTable<Order>;

  constructor(file: string | null) {
    this.table = new FileTable<Order>(file);
  }

  get(id: string): Promise<Order | undefined> {
    return this.table.get(id);
  }

  put(order: Order): Promise<void> {
    return this.table.put(order);
  }

  all(): Promise<Order[]> {
    return this.table.all();
  }

  /** A customer's orders, newest first. */
  async listByUser(userId: string): Promise<Order[]> {
    const all = await this.table.all();
    return all
      .filter((order) => order.userId === userId)
      .sort((a, b) => b.createdAt.localeCompare(a.createdAt));
  }

  /** Orders that include something from this seller, newest first. */
  async listBySeller(sellerId: string): Promise<Order[]> {
    const all = await this.table.all();
    return all
      .filter((order) => order.shipments?.some((shipment) => shipment.sellerId === sellerId))
      .sort((a, b) => b.createdAt.localeCompare(a.createdAt));
  }

  async nextId(): Promise<string> {
    for (;;) {
      const id = `RMB-${10000 + Math.floor(Math.random() * 90000)}`;
      if (!(await this.table.get(id))) return id;
    }
  }
}

// ---------------------------------------------------------------- reviews

/** A rating from someone who really bought or rented the item (a "verified purchase"). */
export interface Review {
  id: string;
  listingId: string;
  userId: string;
  /** First name only. */
  userName: string;
  orderId: string;
  /** 1 to 5. */
  rating: number;
  comment: string;
  createdAt: string;
}

export class ReviewStore {
  private readonly table: FileTable<Review>;

  constructor(file: string | null) {
    this.table = new FileTable<Review>(file);
  }

  get(id: string): Promise<Review | undefined> {
    return this.table.get(id);
  }

  put(review: Review): Promise<void> {
    return this.table.put(review);
  }

  all(): Promise<Review[]> {
    return this.table.all();
  }
}

// ---------------------------------------------------------------- money out

/**
 * Money Ramba sends out: a seller's earnings after the 5% fee, or a refund to a customer.
 * pending = still to be sent. paid = sent by MoMo.
 */
export interface Transfer {
  id: string;
  type: 'seller_payout' | 'refund';
  orderId: string;
  shipmentId: string;
  /** Who receives it. */
  userId: string;
  /** The MoMo number it goes to, in the form 250788123456. */
  phone: string;
  /** Before the fee. */
  grossFrw: number;
  feeFrw: number;
  /** What is actually sent. */
  netFrw: number;
  reason: string;
  status: 'pending' | 'paid';
  createdAt: string;
  paidAt?: string;
}

export class TransferStore {
  private readonly table: FileTable<Transfer>;

  constructor(file: string | null) {
    this.table = new FileTable<Transfer>(file);
  }

  get(id: string): Promise<Transfer | undefined> {
    return this.table.get(id);
  }

  put(transfer: Transfer): Promise<void> {
    return this.table.put(transfer);
  }

  all(): Promise<Transfer[]> {
    return this.table.all();
  }
}
// ---------------------------------------------------------------- accounts

export interface User {
  id: string;
  name: string;
  /** Lower-case email, if they signed up with one. */
  email?: string;
  /** Rwandan number in the form 250788123456, if they signed up with one. */
  phone?: string;
  /** scrypt hash, never the password itself. */
  passwordHash: string;
  /** False until the code sent at signup was entered. */
  verified: boolean;
  createdAt: string;
  /** Where Ramba sends the seller's money: an MTN number like 250788123456. */
  payoutPhone?: string;
  /** The last delivery address used, so the next order is filled in for them. */
  address?: string;
  /** Set when the account is registered as an organisation, which may claim donations. */
  org?: {
    name: string;
    kind: 'school' | 'church' | 'ngo' | 'hospital' | 'other';
    registrationNumber?: string;
    status: 'pending' | 'verified';
  };
}

export class UserStore {
  private readonly table: FileTable<User>;

  constructor(file: string | null) {
    this.table = new FileTable<User>(file);
  }

  get(id: string): Promise<User | undefined> {
    return this.table.get(id);
  }

  put(user: User): Promise<void> {
    return this.table.put(user);
  }

  all(): Promise<User[]> {
    return this.table.all();
  }

  async findByIdentifier(identifier: { kind: 'email' | 'phone'; value: string }): Promise<User | undefined> {
    const all = await this.table.all();
    return all.find((user) => (identifier.kind === 'email' ? user.email : user.phone) === identifier.value);
  }
}

/** A login. The id is a hash of the token, so a leaked file cannot be used to sign in. */
export interface Session {
  id: string;
  userId: string;
  createdAt: string;
  expiresAt: string;
}

export class SessionStore {
  private readonly table: FileTable<Session>;

  constructor(file: string | null) {
    this.table = new FileTable<Session>(file);
  }

  get(id: string): Promise<Session | undefined> {
    return this.table.get(id);
  }

  put(session: Session): Promise<void> {
    return this.table.put(session);
  }

  delete(id: string): Promise<void> {
    return this.table.delete(id);
  }

  async deleteForUser(userId: string): Promise<void> {
    for (const session of await this.table.all()) {
      if (session.userId === userId) await this.table.delete(session.id);
    }
  }
}
