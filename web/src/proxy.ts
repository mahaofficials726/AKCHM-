import { NextRequest, NextResponse } from "next/server";

// Cookie names mirror src/lib/server/session.ts (proxy must not share modules with render code).
const ACCESS_COOKIE = "dmst_at";
const REFRESH_COOKIE = "dmst_rt";

/** Redirects unauthenticated page requests to /login, preserving the target. */
export function proxy(req: NextRequest) {
  const { pathname, search } = req.nextUrl;
  const authed = req.cookies.has(REFRESH_COOKIE) || req.cookies.has(ACCESS_COOKIE);
  if (pathname === "/login") {
    return NextResponse.next();
  }
  if (!authed) {
    const url = req.nextUrl.clone();
    url.pathname = "/login";
    url.search = "";
    if (pathname !== "/") url.searchParams.set("next", pathname + search);
    return NextResponse.redirect(url);
  }
  return NextResponse.next();
}

export const config = {
  matcher: ["/((?!api|_next/static|_next/image|favicon.ico|.*\\.(?:png|jpg|svg|webp|ico)$).*)"],
};
