export const maskMobile = (m?: string | null) => (m ? `${"•".repeat(6)}${m.slice(-4)}` : null);
export const maskEmail = (e?: string | null) => {
  if (!e) return null;
  const [u, d] = e.split("@");
  return `${u.slice(0, 2)}${"•".repeat(Math.max(1, u.length - 2))}@${d}`;
};
export const maskAadhaar = (last4?: string | null) => (last4 ? `XXXX XXXX ${last4}` : null);
export const maskName = (n: string) =>
  n
    .split(/\s+/)
    .map((w) => (w.length <= 1 ? w : w[0] + "•".repeat(Math.min(w.length - 1, 4))))
    .join(" ");
