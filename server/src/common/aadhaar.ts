import { config } from './config';
import { encrypt, hmac } from './crypto';

// Verhoeff checksum (ported from DMST/backend). Passing proves the number is
// well formed, never that it belongs to the person.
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
const inv = [0, 4, 3, 2, 1, 5, 6, 7, 8, 9];

export const normalizeAadhaar = (raw: string) => raw.replace(/[\s-]/g, '');

export function isValidAadhaar(raw: string): boolean {
  const n = normalizeAadhaar(raw);
  if (!/^[2-9]\d{11}$/.test(n)) return false;
  let c = 0;
  const digits = n.split('').reverse().map(Number);
  for (let i = 0; i < digits.length; i++) c = d[c][p[i % 8][digits[i]]];
  return c === 0;
}

/** Appends a Verhoeff check digit to 11 digits (used by test data). */
export function withVerhoeff(eleven: string): string {
  let c = 0;
  const digits = eleven.split('').reverse().map(Number);
  for (let i = 0; i < digits.length; i++) c = d[c][p[(i + 1) % 8][digits[i]]];
  return eleven + inv[c];
}

export const aadhaarHash = (raw: string) => hmac(config.aadhaarPepper, normalizeAadhaar(raw));

export function aadhaarFields(raw: string) {
  const n = normalizeAadhaar(raw);
  return { aadhaarHash: aadhaarHash(n), aadhaarLast4: n.slice(-4), aadhaarEncrypted: encrypt(n) };
}
export const maskAadhaar = (last4?: string | null) => (last4 ? `XXXX XXXX ${last4}` : null);
