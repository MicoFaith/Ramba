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

Also in **mock** mode, Ramba-stock orders (and peer sales accepted with
Ramba delivery) skip the admin dispatch queue and go straight to
**on the way**, so a judge can tap **I received it** in one sitting.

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
## Buying, renting and donating

Anyone signed in can post an item for **one** purpose: **sale**, **rent** or **donation**.
Only a registered, verified **organisation** can claim a donation. Buyers and sellers
never talk directly: Ramba sits in the middle, like Amazon.

Prices must be realistic: the app shows the usual price for the category and condition
(`GET /api/pricing-guide`), and the server refuses prices far above it. The rules are in
`src/pricing.ts`. **How the money works, and what it takes to pay sellers for real, is
explained in [PAYMENTS.md](PAYMENTS.md).**

1. **Seller posts** a listing with photos, a price (sale) or a daily price + deposit
   (rent), the district (public), a pickup address (private) and who delivers: Ramba or the seller.
2. **Buyer pays Ramba** by MoMo. Stock is reserved right away. A rental also takes a
   refundable deposit.
3. **Seller accepts or declines.** A decline refunds the buyer in full.
4. **Delivery.** Ramba delivery: you (admin) arrange it and mark it on the way. Seller
   delivery: the seller marks it dispatched and sees the buyer's address (only after accepting).
5. **Buyer taps "I received it"** (or it completes by itself after `AUTO_COMPLETE_DAYS`).
   Ramba keeps `PLATFORM_FEE_PERCENT` of the price and the rest goes to the seller.
6. **Rentals:** the seller marks the item returned, then the deposit goes back to the renter.
7. **Donations** are free: a verified organisation claims one, then the same delivery steps apply.

Money moves through "transfers" in `data/transfers.json` (`seller_payout`, `refund`).
In `mock` mode they are marked paid instantly. In sandbox/production they stay
`pending` because paying people out needs the **MTN Disbursement** product. Until that is
set up, send the money by hand and mark it done.

Admin calls (header `x-admin-key: <ADMIN_KEY>`; disabled if `ADMIN_KEY` is empty):

| Endpoint | What it does |
| --- | --- |
| `GET /api/admin/overview` | orders, pending transfers, organisations waiting for approval |
| `POST /api/admin/orgs/:userId/verify` | approve an organisation so it can claim donations |
| `POST /api/admin/orders/:orderId/shipments/:shipmentId/:action` | e.g. `dispatch` for Ramba deliveries |
| `POST /api/admin/transfers/:id/paid` | mark a payout or refund as sent |
| `POST /api/admin/listings/:id/remove` | take down a listing |

Seller and listing endpoints (all need the login key): `GET /api/listings`,
`GET /api/listings/mine`, `POST /api/listings`, `POST /api/listings/:id/remove`,
`POST /api/listings/:id/claim`, `POST /api/uploads` (photos, base64, checked by file
signature and saved in `data/uploads`), `GET /api/sales`, `GET /api/earnings`,
`POST /api/org/register`, `POST /api/me/payout`.

## How a payment works

1. The app sends product ids and quantities. The server prices them itself.
2. The server asks MTN to send a prompt to the customer's phone.
3. The app asks `GET /api/orders/:id` every 3 seconds. The server checks with MTN. After 15 minutes without approval the order becomes `payment_failed`.
4. When MTN says `SUCCESSFUL` the order becomes `paid`. Nothing the phone says is trusted.

## Before real customers

* Set up MTN **Disbursement** so seller payouts and refunds are sent automatically.
* Set a strong `ADMIN_KEY` and keep `AUTO_VERIFY_ORGS=false` so you approve organisations.
* Photos are saved on the server's disk. Move them to cloud storage when you host.
* Orders, accounts and logins are stored in JSON files in `data/`. Move to a database (for example Postgres).
* Connect an SMS or email provider for sign-in codes (see above).
* Prices live in `src/catalog.ts` and must match the app. Move them into the database.
* Add request logging and refunds if you need them. Rate limits exist for logins and codes, but only in memory.
* Keep `.env` secret. Never put MTN keys in the Flutter app.
