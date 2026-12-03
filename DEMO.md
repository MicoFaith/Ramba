# Ramba judge demo (≈5 minutes)

Keep **two terminals** open: backend on `:4000`, Flutter web on `:8090`.

## Setup (once)

1. `cd backend && npm install && copy .env.example .env && npm start`
2. From repo root: `flutter pub get && flutter run -d web-server --web-port 8090`
3. Open **http://localhost:8090**

Sign-up / login uses **OTP_MODE=dev**: the 6-digit code appears on the verify screen and in the backend console.

## Happy path (buy → receive → review)

1. **Home** — scroll photo-led catalogue; open a Ramba item with a photo.
2. **Add to cart** → **Cart** → **Checkout** (save a Kigali address if prompted).
3. Pay with MoMo using any phone **not** ending in `0` (e.g. `0788123456`).
4. Wait **~8 seconds** on the payment screen (demo banner explains mock approve).
5. **View my orders** → open the order → status should already be **On the way** (mock auto-dispatch).
6. Tap **I received it** → leave a **star rating + short review**.

Optional fail demo: checkout again with a phone ending in **`0`** → declined payment.

## Sell / rent / donate

1. **Account** → **Sell, rent or donate** → **Post an item**.
2. Add **at least one photo**, fill title/price/district/pickup (+ payout for sale/rent).
3. For a peer sale: second account buys → seller **Accept** → (mock) auto on the way → buyer confirms.

## Donations

1. Post as **Give it away**, or open an existing donation.
2. Register / use an organisation account → **Claim** (auto-verified outside production).

## Talking points

- One listing kind only: sale **or** rent **or** donate.
- Ramba holds funds until the buyer confirms receipt; **5%** platform fee on completion.
- Mock MoMo and auto-dispatch are for demos only; live MoMo needs keys (see `backend/README.md`).
