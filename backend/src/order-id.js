import { randomBytes } from "node:crypto";

const ALPHABET = "abcdefghijklmnopqrstuvwxyz0123456789";

/**
 * Unique MERCHANTPAYMENTID, always <= 20 chars (Raiffeisen limit, PDF p.4): "SF" + 8-char base36 time
 * (until year 2059) + 8 random chars = 18 chars. Example: "SFmx96agerq7f9k2ab".
 */
export function newOrderId() {
  const bytes = randomBytes(8);
  let rand = "";
  for (const b of bytes) rand += ALPHABET[b % ALPHABET.length];
  return "SF" + Date.now().toString(36) + rand;
}
