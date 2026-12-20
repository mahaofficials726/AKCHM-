import "server-only";
import type { NextResponse } from "next/server";

export const API_BASE_URL = (process.env.API_BASE_URL || "http://localhost:4100").replace(/\/$/, "");
export const ACCESS_COOKIE = "dmst_at";
export const REFRESH_COOKIE = "dmst_rt";

export type TokenPair = { accessToken: string; refreshToken: string; expiresIn: number };

const secure = process.env.NODE_ENV === "production";

export function setTokenCookies(res: NextResponse, t: TokenPair) {
  res.cookies.set(ACCESS_COOKIE, t.accessToken, {
    httpOnly: true, sameSite: "lax", secure, path: "/", maxAge: Math.max(60, (t.expiresIn || 900) - 30),
  });
  res.cookies.set(REFRESH_COOKIE, t.refreshToken, {
    httpOnly: true, sameSite: "lax", secure, path: "/", maxAge: 7 * 24 * 3600,
  });
}

export function clearTokenCookies(res: NextResponse) {
  res.cookies.set(ACCESS_COOKIE, "", { path: "/", maxAge: 0 });
  res.cookies.set(REFRESH_COOKIE, "", { path: "/", maxAge: 0 });
}

/**
 * Single-flight refresh. The server rotates refresh tokens (the old one is revoked),
 * so concurrent requests that carry the same old refresh token must share one call.
 * The result is kept briefly so requests that arrive just after rotation still succeed.
 */
const inflight = new Map<string, { p: Promise<TokenPair | null>; at: number }>();

export function refreshTokens(refreshToken: string): Promise<TokenPair | null> {
  const now = Date.now();
  for (const [k, v] of inflight) if (now - v.at > 60_000) inflight.delete(k);
  const hit = inflight.get(refreshToken);
  if (hit) return hit.p;
  const p = (async () => {
    try {
      const r = await fetch(`${API_BASE_URL}/api/v1/auth/refresh`, {
        method: "POST",
        headers: { "content-type": "application/json" },
        body: JSON.stringify({ refreshToken }),
        cache: "no-store",
      });
      if (!r.ok) return null;
      const j = (await r.json()) as TokenPair;
      return j;
    } catch {
      return null;
    }
  })();
  inflight.set(refreshToken, { p, at: now });
  return p;
}
