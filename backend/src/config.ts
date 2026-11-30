import 'dotenv/config';

export type MomoMode = 'mock' | 'sandbox' | 'production';

const mode = (process.env.MOMO_MODE ?? 'mock') as MomoMode;
if (!['mock', 'sandbox', 'production'].includes(mode)) {
  throw new Error(`MOMO_MODE must be mock, sandbox or production (got "${mode}")`);
}

const isSandbox = mode !== 'production';

// How sign-in codes are delivered.
//   dev  = printed in the server console and shown in the app (for you and testers)
//   live = sent by email (SMTP) and/or SMS (Africa's Talking). See README.
export type OtpMode = 'dev' | 'live';
const otpMode = (process.env.OTP_MODE ?? 'dev') as OtpMode;
if (!['dev', 'live'].includes(otpMode)) {
  throw new Error(`OTP_MODE must be dev or live (got "${otpMode}")`);
}
export const config = {
  port: Number(process.env.PORT ?? 4000),
  mode,
  otpMode,
  publicBaseUrl: process.env.PUBLIC_BASE_URL?.replace(/\/$/, ''),
  market: {
    /** Ramba keeps this share of every sale and rental fee once the customer has the item. */
    feePercent: Number(process.env.PLATFORM_FEE_PERCENT ?? 5),
    /** If the customer never confirms, a delivery counts as received after this many days. */
    autoCompleteDays: Number(process.env.AUTO_COMPLETE_DAYS ?? 7),
    maxRentDays: 60,
    /** Lets Ramba's team use /api/admin/* (verify organisations, mark deliveries and payouts). */
    adminKey: process.env.ADMIN_KEY ?? '',
    /** In test modes organisations are approved straight away so the flow can be tried. */
    autoVerifyOrgs: (process.env.AUTO_VERIFY_ORGS ?? (mode === 'production' ? 'false' : 'true')) === 'true',
  },
  smtp: {
    host: process.env.SMTP_HOST ?? '',
    port: Number(process.env.SMTP_PORT ?? 587),
    user: process.env.SMTP_USER ?? '',
    pass: process.env.SMTP_PASS ?? '',
    from: process.env.SMTP_FROM ?? '',
  },
  africasTalking: {
    username: process.env.AT_USERNAME ?? '',
    apiKey: process.env.AT_API_KEY ?? '',
    senderId: process.env.AT_SENDER_ID ?? '',
  },
  momo: {
    baseUrl:
      process.env.MOMO_BASE_URL ??
      (isSandbox ? 'https://sandbox.momodeveloper.mtn.com' : 'https://proxy.momoapi.mtn.com'),
    subscriptionKey: process.env.MOMO_SUBSCRIPTION_KEY ?? '',
    apiUser: process.env.MOMO_API_USER ?? '',
    apiKey: process.env.MOMO_API_KEY ?? '',
    targetEnvironment: process.env.MOMO_TARGET_ENVIRONMENT ?? (isSandbox ? 'sandbox' : 'mtnrwanda'),
    // MTN's sandbox only accepts EUR. Real Rwanda payments use RWF.
    currency: process.env.MOMO_CURRENCY ?? (mode === 'sandbox' ? 'EUR' : 'RWF'),
  },
};

/** Stops the server early with a clear message if something needed is missing. */
export function assertConfigured(): void {
  if (config.otpMode === 'live') {
    const smtp = [
      ['SMTP_HOST', config.smtp.host],
      ['SMTP_USER', config.smtp.user],
      ['SMTP_PASS', config.smtp.pass],
      ['SMTP_FROM', config.smtp.from],
    ];
    const sms = [
      ['AT_USERNAME', config.africasTalking.username],
      ['AT_API_KEY', config.africasTalking.apiKey],
    ];
    const startedSmtp = smtp.some(([, value]) => value);
    const startedSms = sms.some(([, value]) => value);
    if (!startedSmtp && !startedSms) {
      throw new Error(
        'OTP_MODE=live needs an email or SMS provider in backend/.env: set SMTP_HOST, SMTP_USER, SMTP_PASS and SMTP_FROM ' +
          "(email), and/or AT_USERNAME and AT_API_KEY (SMS with Africa's Talking). See README.",
      );
    }
    for (const [name, group] of [['email (SMTP)', smtp], ["SMS (Africa's Talking)", sms]] as const) {
      const missing = group.filter(([, value]) => !value).map(([key]) => key);
      if (missing.length > 0 && missing.length < group.length) {
        throw new Error(`${name} is half set up. Also set ${missing.join(', ')} in backend/.env.`);
      }
    }
  } else if (config.mode === 'production' && process.env.ALLOW_DEV_CODES !== 'true') {
    throw new Error(
      'Sign-in codes are only printed in the console (OTP_MODE=dev), so real customers could not log in. ' +
        'Set OTP_MODE=live with an email or SMS provider (see README), or ALLOW_DEV_CODES=true for a private test.',
    );
  }
  if (config.mode === 'mock') return;
  const missing: string[] = [];
  if (!config.momo.subscriptionKey) missing.push('MOMO_SUBSCRIPTION_KEY');
  if (!config.momo.apiUser) missing.push('MOMO_API_USER');
  if (!config.momo.apiKey) missing.push('MOMO_API_KEY');
  if (missing.length > 0) {
    throw new Error(
      `MOMO_MODE=${config.mode} needs ${missing.join(', ')} in backend/.env. ` +
        'Run "npm run momo:setup" for the sandbox, or use MOMO_MODE=mock.',
    );
  }
}