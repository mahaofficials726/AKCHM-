export class ApiError extends Error {
  status: number;
  code: string;
  details?: { fields?: Record<string, string>; required?: string[]; notDelegable?: string[]; [k: string]: unknown };
  constructor(status: number, code: string, message: string, details?: ApiError["details"]) {
    super(message);
    this.status = status;
    this.code = code;
    this.details = details;
  }
  get fields(): Record<string, string> {
    return (this.details?.fields as Record<string, string>) ?? {};
  }
}

export type Query = Record<string, string | number | boolean | null | undefined | (string | number)[]>;

export function qs(params: Query = {}): string {
  const u = new URLSearchParams();
  for (const [k, v] of Object.entries(params)) {
    if (v === undefined || v === null || v === "") continue;
    if (Array.isArray(v)) {
      if (v.length) u.set(k, v.join(","));
    } else u.set(k, String(v));
  }
  const s = u.toString();
  return s ? `?${s}` : "";
}

function onUnauthorized() {
  if (typeof window === "undefined") return;
  const p = window.location.pathname;
  if (p.startsWith("/login")) return;
  window.location.href = `/login?next=${encodeURIComponent(p + window.location.search)}`;
}

async function toError(r: Response): Promise<ApiError> {
  let j: { error?: { code?: string; message?: string; details?: ApiError["details"] } } = {};
  try {
    j = await r.json();
  } catch {
    /* not json */
  }
  const e = j.error ?? {};
  const fallback =
    r.status === 403
      ? "You do not have permission for this action."
      : r.status === 404
        ? "This record was not found."
        : `Request failed (${r.status}).`;
  return new ApiError(r.status, e.code ?? String(r.status), e.message ?? fallback, e.details);
}

export async function api<T = unknown>(
  path: string,
  opts: { method?: string; body?: unknown; query?: Query; form?: FormData; signal?: AbortSignal } = {},
): Promise<T> {
  const url = `/api/v1${path}${qs(opts.query)}`;
  const init: RequestInit = { method: opts.method ?? (opts.body || opts.form ? "POST" : "GET"), signal: opts.signal, credentials: "same-origin" };
  if (opts.form) init.body = opts.form;
  else if (opts.body !== undefined) {
    init.body = JSON.stringify(opts.body);
    init.headers = { "content-type": "application/json" };
  }
  const r = await fetch(url, init);
  if (r.status === 401) {
    onUnauthorized();
    throw await toError(r);
  }
  if (!r.ok) throw await toError(r);
  if (r.status === 204) return undefined as T;
  const ct = r.headers.get("content-type") ?? "";
  return (ct.includes("json") ? r.json() : r.text()) as Promise<T>;
}

/** Downloads a file response (export/print) using the cookie session. */
export async function download(path: string, opts: { query?: Query; body?: unknown; fallbackName?: string } = {}) {
  const url = `/api/v1${path}${qs(opts.query)}`;
  const r = await fetch(url, opts.body
    ? { method: "POST", body: JSON.stringify(opts.body), headers: { "content-type": "application/json" } }
    : undefined);
  if (r.status === 401) onUnauthorized();
  if (!r.ok) throw await toError(r);
  const blob = await r.blob();
  const cd = r.headers.get("content-disposition") ?? "";
  const m = /filename\*?=(?:UTF-8'')?"?([^";]+)"?/i.exec(cd);
  const name = m ? decodeURIComponent(m[1]) : (opts.fallbackName ?? "export");
  const a = document.createElement("a");
  const href = URL.createObjectURL(blob);
  a.href = href;
  a.download = name;
  document.body.appendChild(a);
  a.click();
  a.remove();
  setTimeout(() => URL.revokeObjectURL(href), 5000);
  return name;
}

/** Opens a PDF (print endpoints) in a new tab so the browser print dialog can be used. */
export async function openPdf(path: string, query?: Query) {
  const w = window.open("", "_blank");
  const r = await fetch(`/api/v1${path}${qs(query)}`);
  if (!r.ok) {
    w?.close();
    throw await toError(r);
  }
  const href = URL.createObjectURL(await r.blob());
  if (w) w.location.href = href;
  else window.location.href = href;
}

export function errMsg(e: unknown): string {
  if (e instanceof ApiError) return e.message;
  if (e instanceof Error) return e.message;
  return "The request could not be completed.";
}
