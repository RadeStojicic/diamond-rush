// Manual B1 check: creates one Payten payment session and prints the payment URL.
// Usage: npm run try-session [skinId]   (start `npm start` first so the return URL is listening)
import { loadConfig, missingCredentials } from "./config.js";
import { SKINS } from "./catalog.js";
import { newOrderId } from "./order-id.js";
import { createSession, PaytenError } from "./payten.js";

const cfg = loadConfig();
const missing = missingCredentials(cfg);
if (missing.length) {
  console.error(`Missing in backend/.env: ${missing.join(", ")}`);
  process.exit(1);
}

const skinId = process.argv[2] || "gold";
const skin = SKINS[skinId];
if (!skin || !skin.price) {
  console.error(`Unknown or free skin: ${skinId}`);
  process.exit(1);
}

try {
  const health = await fetch(`http://localhost:${cfg.port}/api/health`);
  if (!health.ok) throw new Error();
} catch {
  console.warn(`[try] warning: server not reachable on port ${cfg.port}; the return page will not load. Run npm start.`);
}

const order = {
  id: newOrderId(),
  playerId: "test-player-1",
  skinId,
  amount: skin.price,
  email: "test@example.com",
  name: "Test Player",
  phone: "0600000000",
};

console.log(`[try] order ${order.id}  skin=${skinId}  amount=${order.amount} RSD`);
console.log(`[try] amountFormat=${cfg.amountFormat} extraEncode=${cfg.extraEncode} returnUrl=${cfg.publicBaseUrl}/api/payment/return`);

try {
  const { paymentUrl } = await createSession(order, cfg);
  console.log("\nPayment URL (open in browser, test card MC 5200190005138652, 12/40, CVV 000):\n");
  console.log(paymentUrl + "\n");
} catch (err) {
  if (err instanceof PaytenError) {
    console.error("[try] SESSIONTOKEN failed. Full response:\n" + JSON.stringify(err.response, null, 2));
  } else {
    console.error("[try] request failed:", err.message);
  }
  process.exit(1);
}
