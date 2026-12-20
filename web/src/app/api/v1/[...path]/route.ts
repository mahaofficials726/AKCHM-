import { NextRequest, NextResponse } from "next/server";
import {
  ACCESS_COOKIE, API_BASE_URL, REFRESH_COOKIE, clearTokenCookies, refreshTokens, setTokenCookies, type TokenPair,
} from "@/lib/server/session";


const PASS_REQ = ["content-type", "accept"];
const PASS_RES = ["content-type", "content-disposition", "cache-control", "content-length"];

async function forward(req: NextRequest, path: string[], body: ArrayBuffer | undefined, token?: string) {
  const url = `${API_BASE_URL}/api/v1/${path.map(encodeURIComponent).join("/")}${req.nextUrl.search}`;
  const headers = new Headers();
  for (const h of PASS_REQ) {
    const v = req.headers.get(h);
    if (v) headers.set(h, v);
  }
  const fwd = req.headers.get("x-forwarded-for");
  if (fwd) headers.set("x-forwarded-for", fwd);
  if (token) headers.set("authorization", `Bearer ${token}`);
  return fetch(url, { method: req.method, headers, body, cache: "no-store", redirect: "manual" });
}

async function handle(req: NextRequest, ctx: { params: Promise<{ path: string[] }> }) {
  const { path } = await ctx.params;
  // Token-bearing auth calls go through /api/auth/* so tokens never reach the browser.
  if (path[0] === "auth" && ["login", "refresh", "logout"].includes(path[1] ?? "")) {
    return NextResponse.json({ error: { code: "NOT_FOUND", message: "Use /api/auth" } }, { status: 404 });
  }
  const body = req.method === "GET" || req.method === "HEAD" ? undefined : await req.arrayBuffer();
  const access = req.cookies.get(ACCESS_COOKIE)?.value;
  const refresh = req.cookies.get(REFRESH_COOKIE)?.value;

  let rotated: TokenPair | null = null;
  let token = access;
  // The Android member app has no cookies: it signs in at /api/v1/member/auth/*
  // and sends its own bearer token, which is passed through unchanged.
  if (!token && !refresh) {
    const bearer = req.headers.get("authorization");
    if (bearer?.startsWith("Bearer ")) token = bearer.slice(7);
  }
  if (!token && refresh) {
    rotated = await refreshTokens(refresh);
    token = rotated?.accessToken;
  }
  let upstream: Response;
  try {
    upstream = await forward(req, path, body, token);
    if (upstream.status === 401 && refresh && !rotated) {
      rotated = await refreshTokens(refresh);
      if (rotated) upstream = await forward(req, path, body, rotated.accessToken);
    }
  } catch {
    return NextResponse.json(
      { error: { code: "API_UNREACHABLE", message: "The DMST server is not reachable. Check that it is running and try again." } },
      { status: 502 },
    );
  }

  const headers = new Headers();
  for (const h of PASS_RES) {
    const v = upstream.headers.get(h);
    if (v) headers.set(h, v);
  }
  const res = new NextResponse(upstream.body, { status: upstream.status, headers });
  if (rotated) setTokenCookies(res, rotated);
  else if (upstream.status === 401 && refresh) clearTokenCookies(res);
  return res;
}

export { handle as GET, handle as POST, handle as PUT, handle as PATCH, handle as DELETE };
