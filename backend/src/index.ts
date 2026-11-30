import path from 'node:path';
import { assertConfigured, config } from './config.js';
import { seedListings } from './catalog.js';
import { createProvider } from './momo.js';
import { createApp } from './server.js';
import { ListingStore, OrderStore, ReviewStore, SessionStore, TransferStore, UserStore } from './store.js';

assertConfigured();

const provider = createProvider();
const data = (file: string) => path.resolve('data', file);
const listings = new ListingStore(data('listings.json'));
await seedListings(listings);

const app = createApp(
  provider,
  {
    orders: new OrderStore(data('orders.json')),
    users: new UserStore(data('users.json')),
    sessions: new SessionStore(data('sessions.json')),
    listings,
    transfers: new TransferStore(data('transfers.json')),
    reviews: new ReviewStore(data('reviews.json')),
  },
  undefined,
  { uploadsDir: data('uploads') },
);

// Checks payments MTN never called back about, and delivers that nobody confirmed.
setInterval(() => {
  (app.locals.sweep as () => Promise<void>)().catch((error) => console.error('Sweep failed:', error));
}, 60_000).unref();

app.listen(config.port, () => {
  const label =
    config.mode === 'production'
      ? 'PRODUCTION (real money)'
      : config.mode === 'sandbox'
        ? 'SANDBOX (MTN test environment, no real money)'
        : 'MOCK (payments are simulated, no MTN account needed)';
  console.log(`Ramba backend on http://localhost:${config.port}`);
  console.log(`Payments: ${label}, currency ${config.momo.currency}`);
  const channels = [
    config.smtp.host && 'email (SMTP)',
    config.africasTalking.apiKey && "SMS (Africa's Talking)",
  ].filter(Boolean);
  console.log(
    config.otpMode === 'live'
      ? `Sign-in codes: sent by ${channels.join(' and ')}`
      : 'Sign-in codes: DEV mode, printed here and shown in the app (set OTP_MODE=live to send them for real)',
  );
  console.log(
    `Marketplace: Ramba keeps ${config.market.feePercent}% of each sale. ` +
      (config.mode === 'mock'
        ? 'Seller payouts are simulated.'
        : 'Seller payouts and refunds wait for you to send them (see README).'),
  );
});
