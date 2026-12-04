# Diamond Rush backend (Payten payments)

Small Node/Express server that talks to the Payten (Asseco MSU) API v2 **server-to-server**. The merchant
password lives only in `backend/.env`; the game never sees it. Owner: Developer B.

## Setup

```sh
cd backend
npm install
cp .env.example .env     # then fill PAYTEN_MERCHANT, PAYTEN_MERCHANT_USER, PAYTEN_MERCHANT_PASSWORD from the Payten PDF
npm test
```

`.env` is git-ignored. Never commit it, never paste it into chat or logs. Do **not** log in to the Payten
portal with the API credentials (the account gets blocked); the portal has its own login in the PDF.

## Run

| Command | What it does |
| --- | --- |
| `npm start` | Server on `PORT` (default 3000) |
| `npm run try-session [skinId] [playerId]` | Does what the game does: buys a skin (default `gold`) through the running server, prints the payment URL, waits for PAID/FAILED and prints the player's skins. Start the server first |
| `npm test` | Unit tests (no network, fake fetch) |

Test card: MC `5200190005138652`, expiry `12/40`, CVV `000`.

## Routes

| Route | |
| --- | --- |
| `GET /api/health` | `{ ok: true }` |
| `GET /api/catalog` | `{ currency, skins }` (`src/catalog.js` is the only source of prices) |
| `POST /api/purchase` | JSON `{ playerId, skinId, email?, name? }` → `{ orderId, paymentUrl }`. Errors: 400 `invalid_player` / `unknown_skin` / `invalid_email`, 409 `already_owned`, 502 `payment_unavailable` |
| `ALL /api/payment/return` | Payten sends the browser back here (POST form). Confirms the order with `QUERYTRANSACTION`, then shows a result page. Logs `[return]`, saves `data/last-return.json` |
| `GET /api/purchase/:orderId` | `{ orderId, status: PENDING\|PAID\|FAILED, skinId, message }`. The game polls this every 2 s; a PENDING order is re-checked with Payten at most every 5 s and fails after 65 min |
| `GET /api/entitlements/:playerId` | `{ skins: ["default", ...] }` (the server is the source of truth) |

An order becomes PAID only if Payten's `QUERYTRANSACTION` lists an approved (`pgTranReturnCode=00`,
`transactionStatus=AP`) `SALE` for that order with the same amount in RSD. The browser return alone never
unlocks anything. Data lives in `data/orders.json` and `data/players.json` (git-ignored).

Quick check without the game:

```sh
curl -X POST localhost:3000/api/purchase -H "content-type: application/json" -d '{"playerId":"test1","skinId":"gold"}'
# open paymentUrl, pay, then:
curl localhost:3000/api/entitlements/test1
```

## Troubleshooting SESSIONTOKEN

Failed calls print the full Payten response: `errorCode`, `errorMsgEn` and `violatorParam` (the field it
rejected). Switches in `.env`, no code changes needed:

| Switch | Values | Try when |
| --- | --- | --- |
| `PAYTEN_AMOUNT_FORMAT` | `decimal` (`199.00`, default), `integer` (`199`), `minor` (`19900`) | `violatorParam=AMOUNT` or a wrong amount on the payment page |
| `PAYTEN_EXTRA_ENCODE` | `uri` (`encodeURI`, default), `component` (`encodeURIComponent`), `none` (raw JSON) | `violatorParam=EXTRA` |

If Payten rejects `localhost` as `RETURNURL`, run a tunnel and set `PUBLIC_BASE_URL` to its https URL:
`cloudflared tunnel --url http://localhost:3000` (or `ngrok http 3000`).

Payten support: `rs.support.msu@payten.com`.
