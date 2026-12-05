import { test } from "node:test";
import assert from "node:assert/strict";
import { loadConfig, missingCredentials } from "../src/config.js";
import {
  formatAmount,
  encodeExtra,
  buildSessionParams,
  paytenCall,
  createSession,
  PaytenError,
  parseBankExtras,
  evaluateQuery,
} from "../src/payten.js";
import { newOrderId } from "../src/order-id.js";

const baseEnv = {
  PUBLIC_BASE_URL: "http://localhost:3000/",
  PAYTEN_API_URL: "https://example.test/api",
  PAYTEN_HPP_URL: "https://example.test/pay3d/",
  PAYTEN_MERCHANT: "m",
  PAYTEN_MERCHANT_USER: "u",
  PAYTEN_MERCHANT_PASSWORD: "secret-pw",
};

const order = { id: "SFabc123", playerId: "p1", amount: "199.00", email: "a@b.c", name: "A B", phone: "060" };

function fakeFetch(responseJson, calls = []) {
  return async (url, init) => {
    calls.push({ url, init });
    return { status: 200, text: async () => JSON.stringify(responseJson) };
  };
}

test("formatAmount supports all formats", () => {
  assert.equal(formatAmount("199.00", "decimal"), "199.00");
  assert.equal(formatAmount(199, "decimal"), "199.00");
  assert.equal(formatAmount("199.00", "integer"), "199");
  assert.equal(formatAmount("199.00", "minor"), "19900");
  assert.throws(() => formatAmount("0", "decimal"));
  assert.throws(() => formatAmount("abc", "decimal"));
});

test("encodeExtra modes", () => {
  assert.equal(encodeExtra({ SALE: "YES" }, "none"), '{"SALE":"YES"}');
  assert.equal(encodeExtra({ SALE: "YES" }, "uri"), "%7B%22SALE%22:%22YES%22%7D");
  assert.equal(encodeExtra({ SALE: "YES" }, "component"), "%7B%22SALE%22%3A%22YES%22%7D");
});

test("loadConfig trims slashes, validates switches, reports missing creds", () => {
  const cfg = loadConfig(baseEnv);
  assert.equal(cfg.publicBaseUrl, "http://localhost:3000");
  assert.equal(cfg.hppUrl, "https://example.test/pay3d");
  assert.deepEqual(missingCredentials(cfg), []);
  assert.deepEqual(missingCredentials(loadConfig({})), ["PAYTEN_MERCHANT", "PAYTEN_MERCHANT_USER", "PAYTEN_MERCHANT_PASSWORD"]);
  assert.throws(() => loadConfig({ PAYTEN_AMOUNT_FORMAT: "cents" }));
  assert.throws(() => loadConfig({ PAYTEN_EXTRA_ENCODE: "base64" }));
});

test("buildSessionParams has all SESSIONTOKEN fields and no credentials", () => {
  const p = buildSessionParams(order, loadConfig(baseEnv));
  assert.equal(p.ACTION, "SESSIONTOKEN");
  assert.equal(p.SESSIONTYPE, "PAYMENTSESSION");
  assert.equal(p.MERCHANTPAYMENTID, "SFabc123");
  assert.equal(p.AMOUNT, "199.00");
  assert.equal(p.CURRENCY, "RSD");
  assert.equal(p.RETURNURL, "http://localhost:3000/api/payment/return");
  assert.equal(p.CUSTOMER, "p1");
  assert.equal(p.LANGUAGE, "en", "the payment page in English by default");
  assert.ok(!("MERCHANTPASSWORD" in p));
});

test("PAYTEN_LANGUAGE picks the payment page language", () => {
  assert.equal(buildSessionParams(order, loadConfig({ ...baseEnv, PAYTEN_LANGUAGE: "SR" })).LANGUAGE, "sr");
  assert.throws(() => loadConfig({ ...baseEnv, PAYTEN_LANGUAGE: "english" }), /PAYTEN_LANGUAGE/);
});

test("paytenCall posts form body with credentials and never logs the password", async () => {
  const calls = [];
  const logs = [];
  const origLog = console.log;
  console.log = (...a) => logs.push(a.join(" "));
  try {
    await paytenCall({ ACTION: "X" }, loadConfig(baseEnv), fakeFetch({ responseCode: "00" }, calls));
  } finally {
    console.log = origLog;
  }
  assert.equal(calls[0].url, "https://example.test/api");
  assert.equal(calls[0].init.headers["content-type"], "application/x-www-form-urlencoded");
  assert.equal(calls[0].init.body.get("MERCHANTPASSWORD"), "secret-pw");
  assert.ok(logs.every((l) => !l.includes("secret-pw")));
});

test("createSession returns payment URL on success", async () => {
  const r = await createSession(order, loadConfig(baseEnv), fakeFetch({ responseCode: "00", sessionToken: "TOK123" }));
  assert.equal(r.paymentUrl, "https://example.test/pay3d/TOK123?lang=en", "opens in English");
});

test("createSession throws PaytenError with response on failure", async () => {
  const fail = { responseCode: "99", errorCode: "ERR10010", errorMsgEn: "Required but null parameter.", violatorParam: "AMOUNT" };
  await assert.rejects(createSession(order, loadConfig(baseEnv), fakeFetch(fail)), (err) => {
    assert.ok(err instanceof PaytenError);
    assert.match(err.message, /violatorParam=AMOUNT/);
    return true;
  });
});

test("newOrderId is unique and at most 20 chars", () => {
  const ids = new Set();
  for (let i = 0; i < 1000; i++) {
    const id = newOrderId();
    assert.ok(id.length <= 20, id);
    assert.match(id, /^SF[a-z0-9]+$/);
    ids.add(id);
  }
  assert.equal(ids.size, 1000);
});

test("parseBankExtras handles object, JSON string and URL-encoded string (as seen from Payten)", () => {
  assert.deepEqual(parseBankExtras({ TRACEID: "a" }), { TRACEID: "a" });
  assert.deepEqual(parseBankExtras('{"TRACEID":"a"}'), { TRACEID: "a" });
  const fromReturn = "%7B%22CARDISSUER%22%3A%22DENIZBANK+A.S.%22%2C%22TRACEID%22%3A%226b12%22%7D";
  assert.deepEqual(parseBankExtras(fromReturn), { CARDISSUER: "DENIZBANK A.S.", TRACEID: "6b12" });
  assert.deepEqual(parseBankExtras(undefined), {});
  assert.deepEqual(parseBankExtras("%%garbage"), {});
});

test("evaluateQuery", () => {
  const o = { id: "SF1", amount: "199.00" };
  const tx = { merchantPaymentId: "SF1", transactionType: "SALE", pgTranReturnCode: "00", transactionStatus: "AP", currency: "RSD", amount: 199 };
  assert.equal(evaluateQuery({ responseCode: "00", transactionList: [tx] }, o).paid, true);
  // unknown order: Payten answers 00 with an empty list
  assert.deepEqual(evaluateQuery({ responseCode: "00", transactionList: [] }, o), { paid: false, failed: false, reason: "no transaction yet" });
  assert.equal(evaluateQuery({ responseCode: "99" }, o).failed, false);
  const declined = evaluateQuery({ responseCode: "00", transactionList: [{ ...tx, pgTranReturnCode: "05", transactionStatus: "DC" }] }, o);
  assert.equal(declined.failed, true);
  assert.match(declined.reason, /declined/);
  const inProgress = evaluateQuery({ responseCode: "00", transactionList: [{ ...tx, pgTranReturnCode: "", transactionStatus: "IP" }] }, o);
  assert.equal(inProgress.paid, false);
  assert.equal(inProgress.failed, false, "IP = in progress, not a decline");
  assert.match(evaluateQuery({ responseCode: "00", transactionList: [{ ...tx, amount: 1 }] }, o).reason, /mismatch/);
  assert.equal(evaluateQuery({ responseCode: "00", transactionList: [{ ...tx, currency: "EUR" }] }, o).failed, true);
  assert.equal(evaluateQuery({ responseCode: "00", transactionList: [{ ...tx, merchantPaymentId: "SF2" }] }, o).failed, false);
});
