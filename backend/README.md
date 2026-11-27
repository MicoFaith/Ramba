# Ramba backend

Orders and MTN MoMo payments for the Ramba app (Node + TypeScript).

## Run it (no MTN account needed)

```
cd backend
npm install
copy .env.example .env      # MOMO_MODE=mock is the default
npm start
```

The server listens on http://localhost:4000. In **mock** mode a payment is
"approved" about 8 seconds after it starts. A phone number ending in `0`
is declined, so you can see the failure screen too. No money moves.

Run the app against it:

```
flutter run -d web-server --web-port 8090            # uses http://localhost:4000
flutter run --dart-define=RAMBA_API=http://10.0.2.2:4000    # Android emulator
```

## Try MTN's real sandbox (still no real money)

1. Sign up at https://momodeveloper.mtn.com, subscribe to **Collections**, copy the Primary key.
2. In `.env` set `MOMO_SUBSCRIPTION_KEY=...`
3. `npm run momo:setup` creates an API user and key. Paste the lines it prints into `.env`.
4. Set `MOMO_MODE=sandbox` and restart.

Sandbox only accepts EUR, and the amount is just a number there.

## Going live (real money)

1. Register the business (RDB, TIN) and open a bank or MoMo account for settlement.
2. Apply for production access with MTN: https://momodeveloper.mtn.co.rw/go-live
   (sandbox testing, business details and contract, then MTN creates the live wallet and keys).
3. Set `MOMO_MODE=production`, `MOMO_BASE_URL`, `MOMO_TARGET_ENVIRONMENT=mtnrwanda`,
   `MOMO_CURRENCY=RWF` and the live keys.
4. Host the server on **https** and set `PUBLIC_BASE_URL` so MTN can call
   `/api/momo/callback` the moment a payment finishes.
5. Make one small real payment and check the money arrives.

## Accounts and orders history

People sign up with an email or a Rwandan phone number, a password and a
6-digit code. Logging in needs the password **and** a code. The app keeps a
login key in the phone's secure storage and shows "My orders".

| Endpoint | What it does |
| --- | --- |
| `POST /api/auth/signup` | creates the account, sends a code |
| `POST /api/auth/login` | checks the password, sends a code (locks for 15 min after 5 wrong tries) |
| `POST /api/auth/forgot` | sends a reset code (never says whether the account exists) |
| `POST /api/auth/resend` | sends a new code (wait 20 s between codes) |
| `POST /api/auth/verify` | checks the code (max 5 tries). Returns the login key, or a reset key |
| `POST /api/auth/reset` | sets a new password and logs out every phone |
| `POST /api/auth/logout`, `GET /api/me` | end this login, read who is logged in |
| `POST /api/orders`, `GET /api/orders`, `GET /api/orders/:id` | need `Authorization: Bearer <key>`. Customers only see their own orders |

Passwords are stored as scrypt hashes. Login keys are stored only as hashes and
last 30 days. Data lives in `data/users.json` and `data/sessions.json`.

### Sign-in codes: sending them for real

`OTP_MODE=dev` (the default) only prints the code in this server's console and
shows it in the app's "Test mode" line. Real customers need `OTP_MODE=live`,
which sends the code by **email** (for email accounts) and/or **SMS** (for phone
accounts). Set up either one, or both, in `backend/.env`:

**Email (free, about 5 minutes, works with Gmail)**

1. In your Google account turn on 2-step verification.
2. Create an app password at https://myaccount.google.com/apppasswords.
3. Put this in `.env`:
   ```
   OTP_MODE=live
   SMTP_HOST=smtp.gmail.com
   SMTP_PORT=587
   SMTP_USER=yourname@gmail.com
   SMTP_PASS=the-16-letter-app-password
   SMTP_FROM=Ramba <yourname@gmail.com>
   ```
   (For a business address use Zoho, Brevo or SendGrid SMTP details instead.)

**SMS with Africa's Talking (MTN and Airtel in Rwanda)**

1. Create an account at https://africastalking.com and an app. Copy the API key.
2. Put this in `.env`:
   ```
   OTP_MODE=live
   AT_USERNAME=your-app-username
   AT_API_KEY=your-api-key
   ```
   Use the username `sandbox` first: nothing is sent, but the whole flow is tested.
   For real SMS, top up airtime and optionally ask for a sender name (`AT_SENDER_ID=Ramba`).

**Check it works**, then restart the server:

```
npm run otp:test -- you@gmail.com
npm run otp:test -- 0788123456
```

If only one provider is set up, people who use the other kind of address are told
to use the one that works. In `MOMO_MODE=production` the server will not start
with `OTP_MODE=dev`.
## How a payment works

1. The app sends product ids and quantities. The server prices them itself.
2. The server asks MTN to send a prompt to the customer's phone.
3. The app asks `GET /api/orders/:id` every 3 seconds. The server checks with MTN. After 15 minutes without approval the order becomes `payment_failed`.
4. When MTN says `SUCCESSFUL` the order becomes `paid`. Nothing the phone says is trusted.

## Before real customers

* Orders, accounts and logins are stored in JSON files in `data/`. Move to a database (for example Postgres).
* Connect an SMS or email provider for sign-in codes (see above).
* Prices live in `src/catalog.ts` and must match the app. Move them into the database.
* Add request logging and refunds if you need them. Rate limits exist for logins and codes, but only in memory.
* Keep `.env` secret. Never put MTN keys in the Flutter app.
