// Loads backend/.env (if present) and exposes typed config. Never log the password.
import { fileURLToPath } from "node:url";
import path from "node:path";
import dotenv from "dotenv";

const here = path.dirname(fileURLToPath(import.meta.url));
dotenv.config({ path: path.join(here, "..", ".env"), quiet: true });

const AMOUNT_FORMATS = ["decimal", "integer", "minor"];
const EXTRA_ENCODINGS = ["uri", "component", "none"];

export function loadConfig(env = process.env) {
  const cfg = {
    port: Number(env.PORT || 3000),
    publicBaseUrl: (env.PUBLIC_BASE_URL || "http://localhost:3000").replace(/\/+$/, ""),
    apiUrl: env.PAYTEN_API_URL || "https://entegrasyon.asseco-see.com.tr/msu/api/v2",
    hppUrl: (env.PAYTEN_HPP_URL || "https://entegrasyon.asseco-see.com.tr/chipcard/pay3d").replace(/\/+$/, ""),
    merchant: env.PAYTEN_MERCHANT || "",
    merchantUser: env.PAYTEN_MERCHANT_USER || "",
    merchantPassword: env.PAYTEN_MERCHANT_PASSWORD || "",
    amountFormat: (env.PAYTEN_AMOUNT_FORMAT || "decimal").toLowerCase(),
    extraEncode: (env.PAYTEN_EXTRA_ENCODE || "uri").toLowerCase(),
    // payment page language (Payten LANGUAGE, 2 letters; Payten's own default is "tr")
    language: (env.PAYTEN_LANGUAGE || "en").toLowerCase(),
  };
  if (!AMOUNT_FORMATS.includes(cfg.amountFormat)) {
    throw new Error(`PAYTEN_AMOUNT_FORMAT must be one of ${AMOUNT_FORMATS.join(", ")}`);
  }
  if (!EXTRA_ENCODINGS.includes(cfg.extraEncode)) {
    throw new Error(`PAYTEN_EXTRA_ENCODE must be one of ${EXTRA_ENCODINGS.join(", ")}`);
  }
  if (!/^[a-z]{2}$/.test(cfg.language)) {
    throw new Error("PAYTEN_LANGUAGE must be a 2-letter code such as en or sr");
  }
  return cfg;
}

/** Names of required merchant settings that are empty (values are never returned). */
export function missingCredentials(cfg) {
  const missing = [];
  if (!cfg.merchant) missing.push("PAYTEN_MERCHANT");
  if (!cfg.merchantUser) missing.push("PAYTEN_MERCHANT_USER");
  if (!cfg.merchantPassword) missing.push("PAYTEN_MERCHANT_PASSWORD");
  return missing;
}
