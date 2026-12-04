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
| `npm run try-session [skinId]` | Creates one payment session (default skin `gold`) and prints the payment URL. Start the server first, so the return page works |
| `npm test` | Unit tests (no network, fake fetch) |

Test card: MC `5200190005138652`, expiry `12/40`, CVV `000`.

## Routes (B1)

| Route | |
| --- | --- |
| `GET /api/health` | `{ ok: true }` |
| `GET /api/catalog` | Skins and prices (`src/catalog.js` is the only source of prices) |
| `ALL /api/payment/return` | Payten sends the browser back here. Logs everything as `[return]` and saves it to `data/last-return.json` |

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
