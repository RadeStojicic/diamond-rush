// Manual end-to-end check through our own server, exactly what the game will do:
// POST /api/purchase -> print payment URL -> poll GET /api/purchase/:id -> print entitlements.
// Usage: npm start (in another terminal), then: npm run try-session [skinId] [playerId]
import { loadConfig } from "./config.js";

const cfg = loadConfig();
const base = `http://localhost:${cfg.port}`;
const skinId = process.argv[2] || "gold";
const playerId = process.argv[3] || `test-${Date.now().toString(36)}`;

async function api(method, path, body) {
  const res = await fetch(base + path, {
    method,
    headers: body ? { "content-type": "application/json" } : {},
    body: body ? JSON.stringify(body) : undefined,
  });
  return { status: res.status, json: await res.json().catch(() => null) };
}

try {
  await api("GET", "/api/health");
} catch {
  console.error(`Server not reachable at ${base}. Run npm start first.`);
  process.exit(1);
}

const buy = await api("POST", "/api/purchase", { playerId, skinId, email: "test@example.com", name: "Test Player" });
if (buy.status !== 200) {
  console.error(`[try] purchase failed: HTTP ${buy.status}`, buy.json);
  process.exit(1);
}
console.log(`[try] player=${playerId} skin=${skinId} order=${buy.json.orderId}`);
console.log("\nPayment URL (test card MC 5200190005138652, 12/40, CVV 000):\n");
console.log(buy.json.paymentUrl + "\n");
console.log("[try] waiting for payment (Ctrl+C to stop)...");

for (;;) {
  await new Promise((r) => setTimeout(r, 2000));
  const st = (await api("GET", `/api/purchase/${buy.json.orderId}`)).json;
  if (st.status === "PENDING") continue;
  console.log(`[try] order ${st.orderId}: ${st.status}${st.message ? ` (${st.message})` : ""}`);
  console.log("[try] entitlements:", (await api("GET", `/api/entitlements/${playerId}`)).json);
  process.exit(st.status === "PAID" ? 0 : 1);
}
