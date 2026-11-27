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

// ---------------------------------------------------------------- orders

export type PaymentMethod = 'momo' | 'cash';

/**
 * pending_payment : waiting for the customer to approve on their phone
 * paid            : MTN confirmed the money
 * payment_failed  : declined, cancelled or timed out. The customer can try again
 * confirmed       : pay on handover, nothing to wait for
 */
export type OrderStatus = 'pending_payment' | 'paid' | 'payment_failed' | 'confirmed';

export interface OrderLine {
  productId: string;
  name: string;
  quantity: number;
  unitPriceFrw: number;
}

export interface Order {
  id: string;
  /** The account that placed it. Older orders may not have one. */
  userId?: string;
  createdAt: string;
  updatedAt: string;
  lines: OrderLine[];
  totalFrw: number;
  customer: { name: string; phone: string; address: string };
  paymentMethod: PaymentMethod;
  status: OrderStatus;
  momo?: { referenceId: string; phone: string; reason?: string };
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

  /** A customer's orders, newest first. */
  async listByUser(userId: string): Promise<Order[]> {
    const all = await this.table.all();
    return all
      .filter((order) => order.userId === userId)
      .sort((a, b) => b.createdAt.localeCompare(a.createdAt));
  }

  async nextId(): Promise<string> {
    for (;;) {
      const id = `RMB-${10000 + Math.floor(Math.random() * 90000)}`;
      if (!(await this.table.get(id))) return id;
    }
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
