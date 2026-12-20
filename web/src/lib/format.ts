const MON = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];

export function fmtDate(s?: string | null): string {
  if (!s) return "—";
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(s);
  if (m) return `${Number(m[3])} ${MON[Number(m[2]) - 1]} ${m[1]}`;
  const d = new Date(s);
  if (isNaN(d.getTime())) return s;
  return `${d.getDate()} ${MON[d.getMonth()]} ${d.getFullYear()}`;
}

export function fmtDateTime(s?: string | null): string {
  if (!s) return "—";
  const d = new Date(s);
  if (isNaN(d.getTime())) return s;
  let h = d.getHours();
  const ap = h >= 12 ? "PM" : "AM";
  h = h % 12 || 12;
  return `${fmtDate(s)}, ${h}:${String(d.getMinutes()).padStart(2, "0")} ${ap}`;
}

export function ageFrom(dob?: string | null): number | null {
  if (!dob || !/^\d{4}-\d{2}-\d{2}$/.test(dob)) return null;
  const [y, m, d] = dob.split("-").map(Number);
  const now = new Date();
  let a = now.getFullYear() - y;
  if (now.getMonth() + 1 < m || (now.getMonth() + 1 === m && now.getDate() < d)) a--;
  return a >= 0 ? a : null;
}

export const yesNo = (b?: boolean | null) => (b ? "Yes" : "No");

export function placeText(p?: { district?: { name: string } | null; taluk?: { name: string } | null; gramPanchayat?: { name: string } | null; village?: { name: string } | null } | null) {
  if (!p) return "—";
  const parts = [p.village?.name, p.gramPanchayat?.name, p.taluk?.name, p.district?.name].filter(Boolean);
  return parts.length ? parts.join(", ") : "—";
}

export const STATUS_LABEL: Record<string, string> = {
  DRAFT: "Draft",
  PENDING: "Pending approval",
  APPROVED: "Approved",
  REJECTED: "Rejected",
  CORRECTION_REQUESTED: "Correction requested",
  ACTIVE: "Active",
  INACTIVE: "Inactive",
  DISABLED: "Disabled",
  ARCHIVED: "Archived",
  SUBMITTED: "Submitted",
  RESUBMITTED: "Resubmitted",
  DIRECT_APPROVED: "Directly approved",
  CREATED: "Created",
  EDIT: "Edited",
  STATUS: "Status changed",
  AUTHORIZED_STATUS: "Authorized status changed",
  UNARCHIVED: "Unarchived",
  ADMIN: "Admin",
  APP: "App",
};

export const statusLabel = (s?: string | null) => (s ? (STATUS_LABEL[s] ?? s.replace(/_/g, " ").toLowerCase().replace(/^\w/, (c) => c.toUpperCase())) : "—");

export function onlyDigits(s: string) {
  return s.replace(/\D/g, "");
}
