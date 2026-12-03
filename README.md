# Ramba

Kigali marketplace for **buy / rent / donate** furniture and equipment.
Ramba holds MTN MoMo payments, takes **5%** when the buyer confirms delivery,
and lets verified organisations claim donations.

This repo is the **Flutter app** plus a **TypeScript/Express** API in `backend/`.

## Demo for judges (fast path)

See **[DEMO.md](DEMO.md)** for a 5-minute script.

```bash
# 1. API (mock MoMo — no real money)
cd backend
npm install
copy .env.example .env   # Windows; or cp .env.example .env
npm start                # http://localhost:4000

# 2. App (web preview)
cd ..
flutter pub get
flutter run -d web-server --web-port 8090
# open http://localhost:8090
```

Defaults: `MOMO_MODE=mock`, `OTP_MODE=dev` (OTP shown in-app and in the server console).

## What works in this MVP

| Flow | What judges can do |
| --- | --- |
| Browse | Home, categories, search, favorites, recently viewed |
| Buy / rent | Cart → checkout → mock MoMo (~8s) → order tracking |
| Confirm delivery | After pay, Ramba stock is auto-dispatched in mock mode → **I received it** → review |
| Sell / rent out / donate | Post with photos; peer sales need seller accept |
| Donations | Only verified orgs claim; orgs auto-verify in non-production |
| Account | Orders, sales, earnings, notifications (tap → order), saved address |

## Project layout

- `lib/` — Flutter UI and client
- `backend/` — API, mock MoMo, FileTable JSON stores
- `assets/images/products/` — catalogue photos
- `backend/README.md` — MoMo sandbox / production notes
- `backend/PAYMENTS.md` — payment behaviour (if present)

## Useful commands

```bash
# Flutter tests
flutter test

# Backend tests
cd backend && npm test
```

Phone / emulator API URL:

```bash
flutter run --dart-define=RAMBA_API=http://10.0.2.2:4000   # Android emulator
flutter run --dart-define=RAMBA_API=http://YOUR_LAN_IP:4000 # physical device
```
