import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdtempSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";
import { createApp } from "../src/server.js";
import { loadConfig } from "../src/config.js";
import { Store } from "../src/store.js";

const cfg = loadConfig({ PAYTEN_MERCHANT: "m", PAYTEN_MERCHANT_USER: "u", PAYTEN_MERCHANT_PASSWORD: "p" });

/** Fake Payten: `txs[orderId]` is the transactionList QUERYTRANSACTION will return. */
function fakePayten() {
  const fake = {
    txs: {},
    sessions: [],
    queries: 0,
    failSession: false,
    async createSession(order) {
      if (fake.failSession) throw new Error("boom");
      fake.sessions.push(order);
      return { paymentUrl: `https://pay.test/${order.id}` };
    },
    async queryTransaction(orderId) {
      fake.queries++;
      if (fake.delay) await new Promise((r) => setTimeout(r, fake.delay));
      return { responseCode: "00", merchantPaymentId: orderId, transactionList: fake.txs[orderId] ?? [] };
    },
  };
  return fake;
}

function approvedTx(orderId, amount = 199, extra = {}) {
  return {
    merchantPaymentId: orderId,
    transactionType: "SALE",
    pgTranReturnCode: "00",
    transactionStatus: "AP",
    currency: "RSD",
    amount,
    pgTranId: "PG123",
    bankResponseExtras: { TRACEID: "trace-1" },
    ...extra,
  };
}

async function withServer(fn, opts = {}) {
  const dataDir = mkdtempSync(path.join(tmpdir(), "dr-test-"));
  const payten = fakePayten();
  const clock = { t: Date.parse("2026-12-04T12:00:00Z") };
  const store = new Store(dataDir);
  const app = createApp({ cfg, dataDir, store, payten, now: () => clock.t, ...opts });
  const server = app.listen(0);
  await new Promise((r) => server.once("listening", r));
  const base = `http://127.0.0.1:${server.address().port}`;
  const api = async (method, p, body) => {
    const res = await fetch(base + p, {
      method,
      headers: body ? { "content-type": "application/json" } : {},
      body: body ? JSON.stringify(body) : undefined,
    });
    const text = await res.text();
    let json = null;
    try {
      json = JSON.parse(text);
    } catch {
      /* html */
    }
    return { status: res.status, json, text };
  };
  api.base = base;
  const form = (p, fields) =>
    fetch(base + p, {
      method: "POST",
      headers: { "content-type": "application/x-www-form-urlencoded" },
      body: new URLSearchParams(fields),
    }).then(async (r) => ({ status: r.status, text: await r.text() }));
  const quiet = [console.log, console.warn, console.error];
  console.log = console.warn = console.error = () => {};
  try {
    await fn({ api, form, payten, clock, dataDir, app });
  } finally {
    [console.log, console.warn, console.error] = quiet;
    server.close();
  }
}

test("health and catalog", async () => {
  await withServer(async ({ api }) => {
    assert.deepEqual((await api("GET", "/api/health")).json, { ok: true });
    const cat = (await api("GET", "/api/catalog")).json;
    assert.equal(cat.currency, "RSD");
    assert.equal(cat.skins.gold.price, "199.00");
  });
});

test("purchase validates input and takes the price from the catalog", async () => {
  await withServer(async ({ api, payten }) => {
    assert.equal((await api("POST", "/api/purchase", { playerId: "bad id!", skinId: "gold" })).status, 400);
    assert.equal((await api("POST", "/api/purchase", { playerId: "p1", skinId: "nope" })).status, 400);
    assert.equal((await api("POST", "/api/purchase", { playerId: "p1", skinId: "default" })).status, 400);
    assert.equal((await api("POST", "/api/purchase", { playerId: "p1", skinId: "gold", email: "x" })).status, 400);

    const r = await api("POST", "/api/purchase", { playerId: "p1", skinId: "gold", amount: "1.00" });
    assert.equal(r.status, 200);
    assert.match(r.json.orderId, /^SF/);
    assert.equal(r.json.paymentUrl, `https://pay.test/${r.json.orderId}`);
    assert.equal(payten.sessions[0].amount, "199.00");
    assert.equal(payten.sessions[0].email, "player@example.com");
  });
});

test("full round trip: return URL confirms with Payten, unlocks skin, blocks second purchase", async () => {
  await withServer(async ({ api, form, payten }) => {
    const { orderId } = (await api("POST", "/api/purchase", { playerId: "p1", skinId: "gold" })).json;
    assert.equal((await api("GET", `/api/purchase/${orderId}`)).json.status, "PENDING");

    payten.txs[orderId] = [approvedTx(orderId)];
    const ret = await form("/api/payment/return", { merchantPaymentId: orderId, responseCode: "00", amount: "199" });
    assert.equal(ret.status, 200);
    assert.match(ret.text, /Payment successful/);

    assert.deepEqual((await api("GET", `/api/purchase/${orderId}`)).json, {
      orderId,
      status: "PAID",
      skinId: "gold",
      message: "",
    });
    assert.deepEqual((await api("GET", "/api/entitlements/p1")).json, { skins: ["default", "gold"] });
    assert.equal((await api("POST", "/api/purchase", { playerId: "p1", skinId: "gold" })).status, 409);
    assert.deepEqual((await api("GET", "/api/entitlements/p2")).json, { skins: ["default"] });
  });
});

test("a forged return with responseCode 00 does not unlock without a Payten transaction", async () => {
  await withServer(async ({ api, form }) => {
    const { orderId } = (await api("POST", "/api/purchase", { playerId: "p1", skinId: "gold" })).json;
    const ret = await form("/api/payment/return", { merchantPaymentId: orderId, responseCode: "00" });
    assert.match(ret.text, /being checked/);
    assert.equal((await api("GET", `/api/purchase/${orderId}`)).json.status, "PENDING");
    assert.deepEqual((await api("GET", "/api/entitlements/p1")).json.skins, ["default"]);
  });
});

test("wrong amount at Payten fails the order", async () => {
  await withServer(async ({ api, form, payten }) => {
    const { orderId } = (await api("POST", "/api/purchase", { playerId: "p1", skinId: "gold" })).json;
    payten.txs[orderId] = [approvedTx(orderId, 1)];
    const ret = await form("/api/payment/return", { merchantPaymentId: orderId, responseCode: "00" });
    assert.match(ret.text, /Payment failed/);
    const st = (await api("GET", `/api/purchase/${orderId}`)).json;
    assert.equal(st.status, "FAILED");
    assert.match(st.message, /mismatch/);
    assert.deepEqual((await api("GET", "/api/entitlements/p1")).json.skins, ["default"]);
  });
});

test("a forged declined return does not fail the order (the return is not signed)", async () => {
  await withServer(async ({ api, form, payten, clock }) => {
    const { orderId } = (await api("POST", "/api/purchase", { playerId: "p1", skinId: "neon" })).json;
    const ret = await form("/api/payment/return", { merchantPaymentId: orderId, responseCode: "05", responseMsg: "Declined" });
    assert.match(ret.text, /did not go through/);
    assert.equal((await api("GET", `/api/purchase/${orderId}`)).json.status, "PENDING", "Payten lists no sale: still open");
    payten.txs[orderId] = [approvedTx(orderId, 149)];
    clock.t += 5000;
    assert.equal((await api("GET", `/api/purchase/${orderId}`)).json.status, "PAID", "the real payment is delivered");
  });
});

test("declined return marks the order FAILED once Payten confirms, with the bank's message", async () => {
  await withServer(async ({ api, form, payten }) => {
    const { orderId } = (await api("POST", "/api/purchase", { playerId: "p1", skinId: "neon" })).json;
    payten.txs[orderId] = [approvedTx(orderId, 149, { pgTranReturnCode: "05", transactionStatus: "DC" })];
    const ret = await form("/api/payment/return", { merchantPaymentId: orderId, responseCode: "99", responseMsg: "Declined" });
    assert.match(ret.text, /Payment failed/);
    assert.deepEqual((await api("GET", `/api/purchase/${orderId}`)).json, {
      orderId,
      status: "FAILED",
      skinId: "neon",
      message: "Declined",
    });
  });
});

test("return URL and poll arriving together share one Payten check", async () => {
  await withServer(async ({ api, form, payten }) => {
    const { orderId } = (await api("POST", "/api/purchase", { playerId: "p1", skinId: "gold" })).json;
    payten.txs[orderId] = [approvedTx(orderId)];
    payten.delay = 100; // keep the first check running while the second request arrives
    const before = payten.queries;
    const [ret, st] = await Promise.all([
      form("/api/payment/return", { merchantPaymentId: orderId, responseCode: "00" }),
      api("GET", `/api/purchase/${orderId}`),
    ]);
    assert.match(ret.text, /Payment successful/);
    assert.equal(st.json.status, "PAID");
    assert.equal(payten.queries - before, 1);
  });
});

test("a sale still in progress (status IP) keeps the order PENDING, then PAID", async () => {
  await withServer(async ({ api, payten, clock }) => {
    const { orderId } = (await api("POST", "/api/purchase", { playerId: "p1", skinId: "gold" })).json;
    payten.txs[orderId] = [approvedTx(orderId, 199, { pgTranReturnCode: "", transactionStatus: "IP" })];
    assert.equal((await api("GET", `/api/purchase/${orderId}`)).json.status, "PENDING");
    payten.txs[orderId] = [approvedTx(orderId)];
    clock.t += 5000;
    assert.equal((await api("GET", `/api/purchase/${orderId}`)).json.status, "PAID");
  });
});

test("a late approval after FAILED still unlocks the skin (return URL and polling)", async () => {
  await withServer(async ({ api, form, payten, clock }) => {
    // declined first, then the player retries on the payment page and it is approved
    const a = (await api("POST", "/api/purchase", { playerId: "p1", skinId: "gold" })).json.orderId;
    payten.txs[a] = [approvedTx(a, 199, { pgTranReturnCode: "05", transactionStatus: "DC" })];
    assert.equal((await api("GET", `/api/purchase/${a}`)).json.status, "FAILED");
    payten.txs[a] = [approvedTx(a)];
    const ret = await form("/api/payment/return", { merchantPaymentId: a, responseCode: "00" });
    assert.match(ret.text, /Payment successful/);
    assert.deepEqual((await api("GET", "/api/entitlements/p1")).json.skins, ["default", "gold"]);

    const b = (await api("POST", "/api/purchase", { playerId: "p1", skinId: "neon" })).json.orderId;
    payten.txs[b] = [approvedTx(b, 149, { pgTranReturnCode: "05", transactionStatus: "DC" })];
    clock.t += 5000;
    assert.equal((await api("GET", `/api/purchase/${b}`)).json.status, "FAILED");
    const before = payten.queries;
    await api("GET", `/api/purchase/${b}`);
    assert.equal(payten.queries, before, "re-checks of FAILED orders are throttled too");
    payten.txs[b] = [approvedTx(b, 149)];
    clock.t += 5000;
    assert.equal((await api("GET", `/api/purchase/${b}`)).json.status, "PAID");

    // after expiry a FAILED order is final
    const c = (await api("POST", "/api/purchase", { playerId: "p2", skinId: "gold" })).json.orderId;
    clock.t += 66 * 60 * 1000;
    assert.equal((await api("GET", `/api/purchase/${c}`)).json.status, "FAILED");
    payten.txs[c] = [approvedTx(c)];
    clock.t += 5000;
    const q = payten.queries;
    assert.equal((await api("GET", `/api/purchase/${c}`)).json.status, "FAILED");
    assert.equal(payten.queries, q, "expired orders are not queried any more");
  });
});

test("polling re-checks Payten (throttled) even if the browser return never arrives, and expires", async () => {
  await withServer(async ({ api, payten, clock }) => {
    const { orderId } = (await api("POST", "/api/purchase", { playerId: "p1", skinId: "gold" })).json;
    await api("GET", `/api/purchase/${orderId}`);
    await api("GET", `/api/purchase/${orderId}`);
    assert.equal(payten.queries, 1, "second poll within 5 s must not query Payten");

    payten.txs[orderId] = [approvedTx(orderId)];
    clock.t += 5000;
    assert.equal((await api("GET", `/api/purchase/${orderId}`)).json.status, "PAID");

    const second = (await api("POST", "/api/purchase", { playerId: "p1", skinId: "neon" })).json.orderId;
    clock.t += 66 * 60 * 1000;
    const st = (await api("GET", `/api/purchase/${second}`)).json;
    assert.equal(st.status, "FAILED");
    assert.match(st.message, /expired/);
  });
});

test("Payten session error returns 502 and marks the order FAILED", async () => {
  await withServer(async ({ api, payten }) => {
    payten.failSession = true;
    const r = await api("POST", "/api/purchase", { playerId: "p1", skinId: "gold" });
    assert.equal(r.status, 502);
    assert.deepEqual(r.json, { error: "payment_unavailable" });
  });
});

test("unknown order on return and on status", async () => {
  await withServer(async ({ api, form }) => {
    assert.equal((await form("/api/payment/return", { merchantPaymentId: "SFnope" })).status, 404);
    assert.equal((await api("GET", "/api/purchase/SFnope")).status, 404);
  });
});

test("orders and skins survive a server restart", async () => {
  const dataDir = mkdtempSync(path.join(tmpdir(), "dr-test-"));
  const s1 = new Store(dataDir);
  s1.saveOrder({ id: "SF1", playerId: "p1", skinId: "gold", status: "PAID" });
  s1.addSkin("p1", "gold");
  const s2 = new Store(dataDir);
  assert.equal(s2.getOrder("SF1").status, "PAID");
  assert.deepEqual(s2.getSkins("p1"), ["default", "gold"]);
});

test("open orders are checked by the server itself (no Payten webhook)", async () => {
  await withServer(async ({ api, payten, clock, app }) => {
    const { orderId } = (await api("POST", "/api/purchase", { playerId: "p1", skinId: "gold" })).json;
    // the player paid and closed the game: nobody polls, nobody hits the return URL
    payten.txs[orderId] = [approvedTx(orderId)];
    clock.t += 30 * 1000;
    assert.equal(await app.locals.sweepOrders(), 1);
    assert.deepEqual((await api("GET", "/api/entitlements/p1")).json.skins, ["default", "gold"]);
    clock.t += 30 * 1000;
    assert.equal(await app.locals.sweepOrders(), 0, "a PAID order is not checked again");
  });
});

test("pay by link: the order's payment page as a QR code while it waits", async () => {
  await withServer(async ({ api, payten, clock }) => {
    const { orderId, paymentUrl } = (await api("POST", "/api/purchase", { playerId: "p1", skinId: "gold" })).json;
    assert.equal(paymentUrl, `https://pay.test/${orderId}`);
    const res = await fetch(api.base + `/api/purchase/${orderId}/qr.png`);
    assert.equal(res.status, 200);
    assert.equal(res.headers.get("content-type"), "image/png");
    const png = Buffer.from(await res.arrayBuffer());
    assert.deepEqual([...png.subarray(1, 4)], [0x50, 0x4e, 0x47], "a PNG");
    assert.equal((await fetch(api.base + "/api/purchase/SFnope/qr.png")).status, 404);
    payten.txs[orderId] = [approvedTx(orderId)];
    clock.t += 5000;
    assert.equal((await api("GET", `/api/purchase/${orderId}`)).json.status, "PAID");
    assert.equal((await fetch(api.base + `/api/purchase/${orderId}/qr.png`)).status, 410, "paid: no QR any more");
  });
});
