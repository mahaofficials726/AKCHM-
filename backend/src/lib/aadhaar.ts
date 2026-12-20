import { config } from "../config.js";
import { hmac } from "./crypto.js";

// Verhoeff checksum — every valid Aadhaar number satisfies it. Passing it
// proves only that the number is well formed, never that it belongs to the
// person entering it.
const d = [
  [0, 1, 2, 3, 4, 5, 6, 7, 8, 9], [1, 2, 3, 4, 0, 6, 7, 8, 9, 5], [2, 3, 4, 0, 1, 7, 8, 9, 5, 6],
  [3, 4, 0, 1, 2, 8, 9, 5, 6, 7], [4, 0, 1, 2, 3, 9, 5, 6, 7, 8], [5, 9, 8, 7, 6, 0, 4, 3, 2, 1],
  [6, 5, 9, 8, 7, 1, 0, 4, 3, 2], [7, 6, 5, 9, 8, 2, 1, 0, 4, 3], [8, 7, 6, 5, 9, 3, 2, 1, 0, 4],
  [9, 8, 7, 6, 5, 4, 3, 2, 1, 0],
];
const p = [
  [0, 1, 2, 3, 4, 5, 6, 7, 8, 9], [1, 5, 7, 6, 2, 8, 3, 0, 9, 4], [5, 8, 0, 3, 7, 9, 6, 1, 4, 2],
  [8, 9, 1, 6, 0, 4, 3, 5, 2, 7], [9, 4, 5, 3, 1, 2, 6, 8, 7, 0], [4, 2, 8, 6, 5, 7, 3, 9, 0, 1],
  [2, 7, 9, 3, 8, 0, 6, 4, 1, 5], [7, 0, 4, 6, 9, 1, 3, 2, 5, 8],
];

export function normalizeAadhaar(raw: string): string {
  return raw.replace(/[\s-]/g, "");
}

export function isValidAadhaar(raw: string): boolean {
  const n = normalizeAadhaar(raw);
  if (!/^[2-9]\d{11}$/.test(n)) return false;
  let c = 0;
  const digits = n.split("").reverse().map(Number);
  for (let i = 0; i < digits.length; i++) c = d[c][p[i % 8][digits[i]]];
  return c === 0;
}

export function aadhaarFingerprint(raw: string): { hash: string; last4: string } {
  const n = normalizeAadhaar(raw);
  return { hash: hmac(config.aadhaarPepper, n), last4: n.slice(-4) };
}
