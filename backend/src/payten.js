// Payten MSU API v2 client (server-to-server only; Payten has no CORS).
// Requests: POST application/x-www-form-urlencoded. Responses: JSON, responseCode "00" = success.
import { CURRENCY } from "./catalog.js";

/** Formats an amount like "199.00" / 199 according to PAYTEN_AMOUNT_FORMAT. */
export function formatAmount(amount, format) {
  const value = Number(amount);
  if (!Number.isFinite(value) || value <= 0) throw new Error(`Invalid amount: ${amount}`);
  switch (format) {
    case "integer":
      return String(Math.round(value));
    case "minor":
      return String(Math.round(value * 100));
    case "decimal":
    default:
      return value.toFixed(2);
  }
}

/** Encodes the EXTRA JSON object according to PAYTEN_EXTRA_ENCODE (PDF p.5 says it must be URL-encoded). */
export function encodeExtra(extra, mode) {
  const json = JSON.stringify(extra);
  if (mode === "none") return json;
  if (mode === "component") return encodeURIComponent(json);
  return encodeURI(json);
}

/** Pure: builds SESSIONTOKEN params (without merchant credentials) for an order. */
export function buildSessionParams(order, cfg) {
  return {
    ACTION: "SESSIONTOKEN",
    SESSIONTYPE: "PAYMENTSESSION",
    CUSTOMER: order.playerId,
    MERCHANTPAYMENTID: order.id,
    AMOUNT: formatAmount(order.amount, cfg.amountFormat),
    CURRENCY,
    CUSTOMEREMAIL: order.email,
    CUSTOMERNAME: order.name,
    CUSTOMERPHONE: order.phone,
    RETURNURL: `${cfg.publicBaseUrl}/api/payment/return`,
    SESSIONEXPIRY: "1h",
    LANGUAGE: cfg.language,
    EXTRA: encodeExtra({ SALE: "YES" }, cfg.extraEncode),
  };
}

/** One-line summary of a Payten response that is safe to log. */
export function describeResponse(json) {
  const parts = [`responseCode=${json?.responseCode}`];
  if (json?.responseMsg) parts.push(`responseMsg=${json.responseMsg}`);
  if (json?.errorCode) parts.push(`errorCode=${json.errorCode}`);
  if (json?.errorMsgEn || json?.errorMsg) parts.push(`error="${json.errorMsgEn || json.errorMsg}"`);
  if (json?.violatorParam) parts.push(`violatorParam=${json.violatorParam}`);
  if (json?.traceId) parts.push(`traceId=${json.traceId}`);
  return parts.join(" ");
}

/** Sends one API call. Never logs the request body (it holds the merchant password). */
export async function paytenCall(params, cfg, fetchImpl = fetch) {
  const body = new URLSearchParams({
    MERCHANT: cfg.merchant,
    MERCHANTUSER: cfg.merchantUser,
    MERCHANTPASSWORD: cfg.merchantPassword,
    ...params,
  });
  const res = await fetchImpl(cfg.apiUrl, {
    method: "POST",
    headers: { "content-type": "application/x-www-form-urlencoded" },
    body,
  });
  const text = await res.text();
  let json;
  try {
    json = JSON.parse(text);
  } catch {
    throw new Error(`Payten returned non-JSON (HTTP ${res.status}): ${text.slice(0, 200)}`);
  }
  console.log(`[payten] ${params.ACTION} ${describeResponse(json)}`);
  return json;
}

export class PaytenError extends Error {
  constructor(json) {
    super(`Payten error: ${describeResponse(json)}`);
    this.response = json;
  }
}

/**
 * bankResponseExtras arrives as an object (QUERYTRANSACTION) or a URL-encoded JSON string with "+" for
 * spaces (browser return). Returns an object, {} if it cannot be parsed.
 */
export function parseBankExtras(value) {
  if (!value) return {};
  if (typeof value === "object") return value;
  for (const attempt of [
    () => JSON.parse(value),
    () => JSON.parse(decodeURIComponent(String(value).replace(/\+/g, " "))),
  ]) {
    try {
      const parsed = attempt();
      if (parsed && typeof parsed === "object") return parsed;
    } catch {
      /* try next */
    }
  }
  return {};
}

/** Asks Payten about an order by our MERCHANTPAYMENTID. */
export function queryTransaction(orderId, cfg, fetchImpl = fetch) {
  return paytenCall({ ACTION: "QUERYTRANSACTION", MERCHANTPAYMENTID: orderId }, cfg, fetchImpl);
}

/**
 * Pure: decides from a QUERYTRANSACTION response whether the order was really paid.
 * Note: an unknown order also returns responseCode "00", just with an empty transactionList.
 * Returns { paid: true, tran } | { paid: false, failed: boolean, reason } (failed = final, stop waiting).
 */
export function evaluateQuery(json, order) {
  if (json?.responseCode !== "00") {
    return { paid: false, failed: false, reason: `query failed: ${describeResponse(json)}` };
  }
  const list = Array.isArray(json.transactionList) ? json.transactionList : [];
  const sales = list.filter((t) => t.merchantPaymentId === order.id && t.transactionType === "SALE");
  const tran = sales.find(
    (t) =>
      t.pgTranReturnCode === "00" &&
      t.transactionStatus === "AP" &&
      t.currency === CURRENCY &&
      Math.abs(Number(t.amount) - Number(order.amount)) < 0.005,
  );
  if (tran) return { paid: true, tran };
  if (sales.length === 0) return { paid: false, failed: false, reason: "no transaction yet" };
  const last = sales[sales.length - 1];
  // "IP" = in progress: the bank has not answered yet (seen live, ~7 s window). Keep waiting.
  const inProgress = last.transactionStatus === "IP" || !last.pgTranReturnCode;
  if (inProgress) return { paid: false, failed: false, reason: `in progress (${last.transactionStatus ?? "?"})` };
  // There is a finished sale for this order, but none is an approved one with the right amount.
  const approved = last.pgTranReturnCode === "00" && last.transactionStatus === "AP";
  return {
    paid: false,
    failed: true,
    reason: approved
      ? `amount/currency mismatch: ${last.amount} ${last.currency}`
      : `declined: ${[last.pgTranReturnCode, last.pgTranErrorText ?? last.transactionStatus].filter(Boolean).join(" ")}`,
  };
}

/** Creates a hosted-payment-page session. Returns { sessionToken, paymentUrl, response }. */
export async function createSession(order, cfg, fetchImpl = fetch) {
  const json = await paytenCall(buildSessionParams(order, cfg), cfg, fetchImpl);
  if (json.responseCode !== "00" || !json.sessionToken) throw new PaytenError(json);
  return {
    sessionToken: json.sessionToken,
    // the payment page picks its language from ?lang= (its own flag links use it); LANGUAGE alone
    // leaves it in Serbian
    paymentUrl: `${cfg.hppUrl}/${json.sessionToken}?lang=${cfg.language}`,
    response: json,
  };
}
