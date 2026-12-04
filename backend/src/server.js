// Express server: catalog, purchase (Payten hosted payment page), return URL, purchase status, entitlements.
// The game never decides that something is paid: the server confirms every payment with QUERYTRANSACTION.
import { writeFileSync } from "node:fs";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import express from "express";
import { loadConfig, missingCredentials } from "./config.js";
import { SKINS, CURRENCY } from "./catalog.js";
import { Store } from "./store.js";
import { newOrderId } from "./order-id.js";
import * as paytenLib from "./payten.js";

const here = path.dirname(fileURLToPath(import.meta.url));
const DEFAULT_DATA_DIR = path.join(here, "..", "data");

const PLAYER_ID_RE = /^[A-Za-z0-9_-]{1,64}$/;
const EMAIL_RE = /^[^\s@]{1,64}@[^\s@]{1,190}$/;
const RECHECK_MS = 5000; // a PENDING order is re-checked with Payten at most this often while the game polls
const EXPIRE_MS = 65 * 60 * 1000; // session expiry is 1h; after that a PENDING order with no transaction fails

export function createApp({
  cfg = loadConfig(),
  dataDir = DEFAULT_DATA_DIR,
  store = new Store(dataDir),
  payten = { createSession: paytenLib.createSession, queryTransaction: paytenLib.queryTransaction },
  now = () => Date.now(),
} = {}) {
  const app = express();
  app.use(express.urlencoded({ extended: false }));
  app.use(express.json());

  const publicOrder = (o) => ({ orderId: o.id, status: o.status, skinId: o.skinId, message: o.message ?? "" });

  // A FAILED order is checked again until it expires: if Payten later shows an approved sale
  // (e.g. the player retried on the payment page), money was taken and the skin must be delivered.
  function canVerify(order) {
    if (order.status === "PENDING") return true;
    return order.status === "FAILED" && order.sessionStarted !== false && now() - Date.parse(order.createdAt) <= EXPIRE_MS;
  }

  // One Payten check per order at a time: the browser return and the game's poll often arrive together.
  const inFlight = new Map();

  /** Asks Payten about an order and moves it to PAID / FAILED. `hint` = fields from the browser return. */
  async function verifyOrder(order, hint = null) {
    const running = inFlight.get(order.id);
    if (running) {
      order = await running;
      // the shared check had no browser hint: a declined return still needs its own look
      if (!hint || order.status !== "PENDING") return order;
    }
    const job = checkOrder(order, hint).finally(() => inFlight.delete(order.id));
    inFlight.set(order.id, job);
    return job;
  }

  async function checkOrder(order, hint) {
    if (!canVerify(order)) return order;
    const wasFailed = order.status === "FAILED";
    let ev;
    try {
      ev = paytenLib.evaluateQuery(await payten.queryTransaction(order.id, cfg), order);
    } catch (err) {
      console.warn(`[verify] ${order.id} query error: ${err.message}`);
      return store.updateOrder(order.id, { lastCheckedAt: now() });
    }
    if (ev.paid) {
      const extras = paytenLib.parseBankExtras(ev.tran.bankResponseExtras);
      store.addSkin(order.playerId, order.skinId);
      const late = wasFailed ? " (late approval, was FAILED)" : "";
      console.log(`[verify] ${order.id} PAID pgTranId=${ev.tran.pgTranId} -> ${order.playerId} gets ${order.skinId}${late}`);
      return store.updateOrder(order.id, {
        status: "PAID",
        message: "",
        pgTranId: ev.tran.pgTranId,
        traceId: extras.TRACEID ?? null,
        lastCheckedAt: now(),
      });
    }
    if (wasFailed) return store.updateOrder(order.id, { lastCheckedAt: now() });
    const hintDeclined = hint && hint.responseCode && hint.responseCode !== "00";
    const expired = now() - Date.parse(order.createdAt) > EXPIRE_MS;
    if (ev.failed || hintDeclined || expired) {
      const message = hintDeclined
        ? hint.responseMsg || hint.errorMsg || "Payment declined"
        : expired && !ev.failed
          ? "Payment session expired"
          : ev.reason;
      console.log(`[verify] ${order.id} FAILED: ${message}`);
      return store.updateOrder(order.id, { status: "FAILED", message, lastCheckedAt: now() });
    }
    return store.updateOrder(order.id, { lastCheckedAt: now() });
  }

  app.get("/api/health", (_req, res) => res.json({ ok: true }));

  app.get("/api/catalog", (_req, res) => res.json({ currency: CURRENCY, skins: SKINS }));

  app.post("/api/purchase", async (req, res) => {
    const { playerId, skinId } = req.body ?? {};
    const email = String(req.body?.email || "player@example.com").trim();
    const name = String(req.body?.name || "Player").trim().slice(0, 64);
    if (typeof playerId !== "string" || !PLAYER_ID_RE.test(playerId)) {
      return res.status(400).json({ error: "invalid_player" });
    }
    const skin = SKINS[skinId];
    if (!skin || !skin.price) return res.status(400).json({ error: "unknown_skin" });
    if (!EMAIL_RE.test(email)) return res.status(400).json({ error: "invalid_email" });
    if (store.hasSkin(playerId, skinId)) return res.status(409).json({ error: "already_owned" });

    const order = store.saveOrder({
      id: newOrderId(),
      playerId,
      skinId,
      amount: skin.price, // price only from the catalog, never from the game
      currency: CURRENCY,
      status: "PENDING",
      createdAt: new Date(now()).toISOString(),
    });
    try {
      const { paymentUrl } = await payten.createSession({ ...order, email, name, phone: "0600000000" }, cfg);
      console.log(`[purchase] ${order.id} ${playerId} ${skinId} ${order.amount} ${CURRENCY}`);
      res.json({ orderId: order.id, paymentUrl });
    } catch (err) {
      console.error(`[purchase] ${order.id} session failed: ${err.message}`);
      store.updateOrder(order.id, { status: "FAILED", message: "Could not start payment", sessionStarted: false });
      res.status(502).json({ error: "payment_unavailable" });
    }
  });

  // Payten sends the browser back here: POST application/x-www-form-urlencoded (see docs/02_META_NOTES.md).
  app.all("/api/payment/return", async (req, res) => {
    const record = {
      receivedAt: new Date().toISOString(),
      method: req.method,
      contentType: req.headers["content-type"] || null,
      query: req.query,
      body: req.body ?? {},
    };
    console.log("[return]", JSON.stringify(record));
    try {
      writeFileSync(path.join(dataDir, "last-return.json"), JSON.stringify(record, null, 2));
    } catch (err) {
      console.warn("[return] could not save last-return.json:", err.message);
    }
    const fields = { ...record.query, ...record.body };
    const orderId = fields.merchantPaymentId || fields.pgOrderId;
    let order = orderId ? store.getOrder(orderId) : null;
    if (!order) return res.status(404).type("html").send(page("Unknown order", "Go back to the game and try again."));
    order = await verifyOrder(order, fields);
    if (order.status === "PAID") {
      return res.type("html").send(page("Payment successful", "Your skin is unlocked. You can go back to the game."));
    }
    if (order.status === "FAILED") {
      return res.type("html").send(page("Payment failed", order.message || "The payment did not go through."));
    }
    res.type("html").send(page("Payment is being checked", "Go back to the game, it will update in a moment."));
  });

  app.get("/api/purchase/:orderId", async (req, res) => {
    let order = store.getOrder(req.params.orderId);
    if (!order) return res.status(404).json({ error: "unknown_order" });
    if (canVerify(order) && now() - (order.lastCheckedAt ?? 0) >= RECHECK_MS) {
      order = await verifyOrder(order);
    }
    res.json(publicOrder(order));
  });

  app.get("/api/entitlements/:playerId", (req, res) => {
    if (!PLAYER_ID_RE.test(req.params.playerId)) return res.status(400).json({ error: "invalid_player" });
    res.json({ skins: store.getSkins(req.params.playerId) });
  });

  return app;
}

function page(title, text) {
  return (
    `<!doctype html><meta charset="utf-8"><title>Diamond Rush</title>` +
    `<body style="font-family:sans-serif;text-align:center;padding:3em">` +
    `<h1>${escapeHtml(title)}</h1><p>${escapeHtml(text)}</p></body>`
  );
}

function escapeHtml(s) {
  return String(s).replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]);
}

if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  const cfg = loadConfig();
  const missing = missingCredentials(cfg);
  if (missing.length) console.warn(`[server] missing in .env: ${missing.join(", ")} (payments will fail)`);
  createApp({ cfg }).listen(cfg.port, () => {
    console.log(`[server] listening on http://localhost:${cfg.port}`);
    console.log(`[server] return URL: ${cfg.publicBaseUrl}/api/payment/return`);
  });
}
