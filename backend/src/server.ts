import path from 'node:path';
import cors from 'cors';
import express, { type Express, type NextFunction, type Request, type Response } from 'express';
import { config } from './config.js';
import { registerMarketRoutes } from './market-routes.js';
import { MarketError } from './market.js';
import { type PaymentProvider } from './momo.js';
import { registerAuthRoutes } from './auth.js';
import { createOtpSender } from './otp-senders.js';
import { OtpService } from './security.js';
import {
  type ListingStore,
  type OrderStore,
  type ReviewStore,
  type SessionStore,
  type TransferStore,
  type UserStore,
} from './store.js';

export interface Database {
  orders: OrderStore;
  users: UserStore;
  sessions: SessionStore;
  listings: ListingStore;
  transfers: TransferStore;
  reviews: ReviewStore;
}

export interface AppOptions {
  /** Dev only: put sign-in codes in the response. */
  exposeCodes: boolean;
  /** Where photos are saved. */
  uploadsDir: string;
  /** Mock mode "sends" seller money and refunds at once. Real modes leave them for Ramba to send. */
  autoSendTransfers: boolean;
}

export function createApp(
  provider: PaymentProvider,
  db: Database,
  otp: OtpService = new OtpService(createOtpSender()),
  options: Partial<AppOptions> = {},
): Express {
  const settings = {
    exposeCodes: options.exposeCodes ?? config.otpMode === 'dev',
    uploadsDir: options.uploadsDir ?? path.resolve('data', 'uploads'),
    autoSendTransfers: options.autoSendTransfers ?? config.mode === 'mock',
  };

  const app = express();
  app.use(cors());
  // Photos are sent as base64 and get a bigger limit on their own route.
  const json = express.json({ limit: '50kb' });
  app.use((req, res, next) => (req.path === '/api/uploads' ? next() : json(req, res, next)));

  registerAuthRoutes(app, {
    users: db.users,
    sessions: db.sessions,
    otp,
    exposeCodes: settings.exposeCodes,
  });

  app.get('/api/health', (_req, res) => {
    res.json({ ok: true, mode: config.mode, provider: provider.name, currency: config.momo.currency });
  });

  const market = registerMarketRoutes(app, {
    ...db,
    provider,
    settings: { autoSendTransfers: settings.autoSendTransfers },
    uploadsDir: settings.uploadsDir,
  });
  app.locals.sweep = market.sweep;

  app.use((error: unknown, _req: Request, res: Response, _next: NextFunction) => {
    if (error instanceof MarketError) {
      res.status(error.status).json({ error: error.message });
      return;
    }
    const type = (error as { type?: string } | null)?.type;
    if (type === 'entity.too.large') {
      res.status(413).json({ error: 'That is too large. Try a smaller photo.' });
      return;
    }
    if (error instanceof SyntaxError) {
      res.status(400).json({ error: 'Please check your details and try again.' });
      return;
    }
    console.error('Unexpected error:', error);
    res.status(500).json({ error: 'Something went wrong on our side. Please try again.' });
  });

  return app;
}
