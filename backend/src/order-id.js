import { randomBytes } from "node:crypto";

const ALPHABET = "abcdefghijklmnopqrstuvwxyz0123456789";

/** Unique MERCHANTPAYMENTID, always <= 20 chars (Raiffeisen limit, PDF p.4). Example: "SFmibx2k3qa7f9". */
export function newOrderId() {
  const bytes = randomBytes(4);
  let rand = "";
  for (const b of bytes) rand += ALPHABET[b % ALPHABET.length];
  return "SF" + Date.now().toString(36) + rand;
}
