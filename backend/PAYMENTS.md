# How money works on Ramba

This explains where the money goes, what the backend already does, and what you
must do to move real money. Written for a founder, not only a developer.

## 1. The idea in one picture

Buyers never pay sellers directly. Ramba holds the money until the item arrives.

```
 BUYER                      RAMBA                         SELLER
   |  1. pays by MoMo         |                              |
   |------------------------->|  money is HELD               |
   |                          |  2. tells seller: "paid"     |
   |                          |----------------------------->|
   |                          |  3. seller accepts, item     |
   |                          |     is delivered             |
   |  4. "I received it"      |                              |
   |------------------------->|  5. Ramba keeps 5%           |
   |                          |  6. sends the other 95%      |
   |                          |----------------------------->|
```

Why this is safe for both sides: the seller knows the buyer really paid before
sending anything, and the buyer knows the seller is only paid after delivery.

## 2. What each kind of listing costs and pays

An item is for **one thing only**: sale, rent or donation.

| Kind | Buyer pays Ramba | Seller receives | Ramba keeps | Refunded to buyer |
| --- | --- | --- | --- | --- |
| Sale | the price | price minus 5% | 5% of the price | everything, if the seller declines or the buyer cancels before dispatch |
| Rent | daily price x days + deposit | rental fee minus 5%, after the item is returned | 5% of the rental fee | the deposit, once the seller marks it returned |
| Donation | nothing | nothing | nothing | not applicable |

Examples (the 5% is `PLATFORM_FEE_PERCENT`):

* **Sale** of a table at FRW 100,000: buyer pays 100,000. After "I received it":
  seller gets 95,000, Ramba keeps 5,000.
* **Rental** of a sofa at FRW 12,000 a day for 3 days with a FRW 100,000 deposit:
  buyer pays 36,000 + 100,000 = 136,000. After the sofa is returned: seller gets
  34,200, Ramba keeps 1,800, buyer gets the 100,000 deposit back.

## 3. Prices stay realistic

The app shows a "usual price" while the seller types, and the server refuses prices
far above it. The rules are in `src/pricing.ts` (change the numbers there).

* Each category has a usual price for a **new** item and a usual **daily rent**.
* A used item is priced as a share of that: like new 80%, good 60%, fair 40%
  (rent drops less: 90%, 80%, 60%).
* The most we allow is 1.5 times the top of the usual range.
* Lowest price: FRW 2,000 to sell, FRW 500 a day to rent.
* A rental needs a deposit of 2 to 15 days of rent (never above FRW 500,000).
  The app suggests 8 days.

Example: a used (good) dining item usually sells for FRW 18,000 to 180,000, and the
most allowed is FRW 270,000. The app asks the server (`GET /api/pricing-guide`) so
the rules live in one place.

## 4. What the backend already does

| Step | Where | Status |
| --- | --- | --- |
| Ask the buyer's phone to approve a MoMo payment | `src/momo.ts` (MTN **Collections**, "request to pay") | Done. Works in mock and MTN sandbox |
| Check if the payment went through | `GET /api/orders/:id` asks MTN, plus an optional MTN callback at `/api/momo/callback` | Done |
| Hold the money until the buyer confirms | order and shipment states in `src/market.ts` | Done (the money sits in Ramba's MoMo wallet) |
| Work out Ramba's 5%, the seller's share, the deposit | `figures()` in `src/market.ts` | Done and tested |
| Record what to pay out or refund | `data/transfers.json` | Done |
| **Actually send** the seller payout or refund | needs MTN **Disbursements** | **Not done** (see section 6) |

Transfers have a `type` (`seller_payout` or `refund`), the person's MoMo number and the amount.
In `mock` mode they are marked `paid` straight away. In sandbox and production they stay
`pending` until money is really sent. Until Disbursements is built, you pay people by hand
from your MoMo wallet and then call `POST /api/admin/transfers/:id/paid` (header
`x-admin-key`) to mark it done. `GET /api/admin/overview` lists what is still pending.

Safety built in: the server prices everything itself (nothing the phone says is trusted),
stock is reserved when an order starts, money-changing steps run one at a time, and a
payment is only counted when MTN itself says `SUCCESSFUL`.

## 5. What it takes to go live (the real-world checklist)

These are business steps. Confirm the exact rules and timing with MTN Rwanda.

1. **Register the business.** A registered company (RDB), a TIN, and a bank account.
2. **Talk to MTN Rwanda's MoMo business team.** Ask for production access to the **Collections**
   product (to receive money) and the **Disbursements** product (to send money to sellers
   and refund buyers). Both are separate subscriptions.
3. **Sign the agreement and pass checks (KYC).** MTN will ask for company documents and
   how you will use the wallet. They then give you the live API keys and base URL.
4. **Ask about costs.** MTN charges fees on receiving and on sending money. Get the exact
   rates in writing, then check that Ramba's 5% covers them with something left over.
   Decide who pays the fee on refunds (usually Ramba).
5. **Check the rules on holding other people's money.** Holding buyers' money until delivery
   is like escrow. Ask a lawyer, and the National Bank of Rwanda (BNR) or MTN, whether you
   need a licence or must use a licensed partner. Also ask about tax: VAT or income tax on
   the 5% fee.
6. **Write simple terms.** Cover refunds, what happens if an item is not as described, who
   pays for failed deliveries, and how long a rental can be late.
7. **Test with small real money** (a FRW 1,000 order, a payout, a refund) before launch.

## 6. What to build to send money automatically

This is the part not built yet. Roughly two to four days of work once MTN gives you
Disbursements keys.

1. **Add a "send money" method to the payment provider** (`src/momo.ts`). It calls MTN's
   Disbursements `transfer` (or `deposit`) API with the seller's number, the amount and a
   unique reference id, then checks the result with the matching status call. Refunds can
   use the same transfer, or MTN's refund API.
2. **Add the keys** for the Disbursements product to `.env` (they are separate from the
   Collections keys) and to `src/config.ts`.
3. **Send pending transfers.** A small job (the server already runs a sweep every minute)
   reads `transfers.json`, sends each `pending` one, and marks it `paid` or `failed`.
   Use the transfer's id as the MTN reference so a retry can never pay twice.
4. **Handle failures.** If MTN says the number is wrong or the wallet is low, keep the transfer
   `pending`, show it in `/api/admin/overview`, and tell the seller to fix their payout number.
5. **Keep the wallet funded.** Collections money lands in your wallet. Payouts leave it. Check
   the balance daily and keep enough to pay what is held.
6. **Reconcile every day.** Compare MTN's transaction report to your orders and transfers.
   Every payment in must match an order, and every payment out must match a transfer.
7. **Make payouts safe.** Only pay the number saved on the seller's account. If a seller
   changes their number, wait a day and notify them. Add a payout limit for new sellers.

To switch on automatic sending, set `autoSendTransfers` in `src/server.ts` to true for
production once step 1 to 4 are done and tested. Do this last.

## 7. Money rules in the app

| Situation | What happens |
| --- | --- |
| Payment is declined or times out (15 minutes) | order fails, stock is released, nobody is charged |
| Seller declines or does not answer | full refund (the buyer sees why) |
| Buyer cancels before dispatch | full refund |
| Buyer never confirms receipt | auto-confirms after `AUTO_COMPLETE_DAYS` (7), then the payout is created |
| Rental is returned | seller paid the fee minus 5%, deposit refunded |
| Item is damaged or never returned | not automated yet: the admin decides and records it by hand |
| Donation | no money moves |

## 8. Settings you can change

In `backend/.env`:

* `PLATFORM_FEE_PERCENT` (default 5): Ramba's share.
* `AUTO_COMPLETE_DAYS` (default 7): days before a delivery counts as received.
* `ADMIN_KEY`: protects the admin calls.
* `AUTO_VERIFY_ORGS`: whether organisations are approved automatically (off in production).
* `MOMO_MODE`: `mock`, `sandbox` or `production`.

In `src/pricing.ts`: the usual prices, the cap, and the deposit rules.

## 9. Not covered yet (good next steps)

* Automatic payouts and refunds (section 6).
* A delivery fee for Ramba deliveries (today Ramba's delivery is free to the buyer).
* A proper admin dashboard instead of calling admin endpoints.
* Damage claims and a dispute process.
* Late fees on rentals.
* A real database (today: JSON files) and receipts by email or SMS.
