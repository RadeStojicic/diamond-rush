// Express server. B1: health, catalog, and a return URL that logs exactly what Payten sends back.
// B2 adds orders, purchase status and entitlements.
import { writeFileSync } from "node:fs";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import express from "express";
import { loadConfig, missingCredentials } from "./config.js";
import { SKINS, CURRENCY } from "./catalog.js";

const here = path.dirname(fileURLToPath(import.meta.url));
const DEFAULT_DATA_DIR = path.join(here, "..", "data");

export function createApp({ dataDir = DEFAULT_DATA_DIR } = {}) {
  const app = express();
  app.use(express.urlencoded({ extended: false }));
  app.use(express.json());

  app.get("/api/health", (_req, res) => res.json({ ok: true }));

  app.get("/api/catalog", (_req, res) => res.json({ currency: CURRENCY, skins: SKINS }));

  // Payten redirects the browser here after the hosted payment page (POST form or GET).
  app.all("/api/payment/return", (req, res) => {
    const record = {
      receivedAt: new Date().toISOString(),
      method: req.method,
      contentType: req.headers["content-type"] || null,
      query: req.query,
      body: req.body ?? {},
    };
    console.log("[return]", JSON.stringify(record, null, 2));
    try {
      writeFileSync(path.join(dataDir, "last-return.json"), JSON.stringify(record, null, 2));
    } catch (err) {
      console.warn("[return] could not save last-return.json:", err.message);
    }
    const fields = { ...record.query, ...record.body };
    const ok = fields.responseCode === "00";
    const msg = fields.responseMsg || fields.errorMsg || "";
    res
      .status(200)
      .type("html")
      .send(
        `<!doctype html><meta charset="utf-8"><title>Diamond Rush</title>` +
          `<body style="font-family:sans-serif;text-align:center;padding:3em">` +
          (ok
            ? `<h1>Payment received</h1><p>You can go back to the game.</p>`
            : `<h1>Payment not completed</h1><p>${escapeHtml(msg)}</p>`) +
          `</body>`,
      );
  });

  return app;
}

function escapeHtml(s) {
  return String(s).replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]);
}

if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  const cfg = loadConfig();
  const missing = missingCredentials(cfg);
  if (missing.length) console.warn(`[server] missing in .env: ${missing.join(", ")} (payments will fail)`);
  createApp().listen(cfg.port, () => {
    console.log(`[server] listening on http://localhost:${cfg.port}`);
    console.log(`[server] return URL: ${cfg.publicBaseUrl}/api/payment/return`);
  });
}
