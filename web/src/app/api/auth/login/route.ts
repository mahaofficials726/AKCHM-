import { NextRequest, NextResponse } from "next/server";
import { API_BASE_URL, setTokenCookies } from "@/lib/server/session";

export async function POST(req: NextRequest) {
  const body = await req.text();
  let r: Response;
  try {
    r = await fetch(`${API_BASE_URL}/api/v1/auth/login`, {
      method: "POST",
      headers: { "content-type": "application/json", "x-forwarded-for": req.headers.get("x-forwarded-for") ?? "" },
      body,
      cache: "no-store",
    });
  } catch {
    return NextResponse.json(
      { error: { code: "API_UNREACHABLE", message: "The DMST server is not reachable. Check that it is running and try again." } },
      { status: 502 },
    );
  }
  const j = await r.json().catch(() => ({}));
  if (!r.ok) return NextResponse.json(j, { status: r.status });
  const res = NextResponse.json({ user: j.user });
  setTokenCookies(res, j);
  return res;
}
