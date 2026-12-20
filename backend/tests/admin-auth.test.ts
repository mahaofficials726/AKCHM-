import type { FastifyInstance } from "fastify";
import { afterAll, beforeAll, describe, expect, it } from "vitest";
import { prisma } from "../src/db.js";
import { ALL_PERMS } from "../src/lib/permissions.js";
import { api, ensureAdmin, login, resetData, startApp } from "./helpers.js";

let app: FastifyInstance;

beforeAll(async () => {
  app = await startApp();
  await resetData();
  await ensureAdmin("root@test.local", "SUPER_ADMIN", true);
  await ensureAdmin("viewer@test.local", "REPORT_VIEWER");
});
afterAll(async () => {
  await app.close();
  await prisma.$disconnect();
});

describe("admin authentication", () => {
  it("rejects a wrong password with the error envelope", async () => {
    const { res } = await login(app, "root@test.local", "wrong");
    expect(res.statusCode).toBe(401);
    expect(res.json()).toEqual({ error: { code: "INVALID_CREDENTIALS", message: expect.any(String) } });
  });

  it("signs in a super admin with every permission", async () => {
    const { res, body } = await login(app, "root@test.local");
    expect(res.statusCode).toBe(200);
    expect(body.admin.permissions).toEqual([...ALL_PERMS].sort());
    const me = await api(app, body.accessToken)("GET", "/me");
    expect(me.status).toBe(200);
    expect(me.body.isSuperAdmin).toBe(true);
  });

  it("requires a bearer token", async () => {
    const res = await app.inject({ method: "GET", url: "/api/v1/admin/me" });
    expect(res.statusCode).toBe(401);
    expect(res.json().error.code).toBe("UNAUTHORIZED");
  });

  it("rotates the refresh token and revokes the session on logout", async () => {
    const { body } = await login(app, "root@test.local");
    const refresh = (refreshToken: string) => app.inject({ method: "POST", url: "/api/v1/admin/auth/refresh", payload: { refreshToken } });
    const first = await refresh(body.refreshToken);
    expect(first.statusCode).toBe(200);
    expect((await refresh(body.refreshToken)).statusCode).toBe(401); // the old token is spent
    const call = api(app, first.json().accessToken);
    expect((await call("POST", "/auth/logout")).status).toBe(200);
    expect((await call("GET", "/me")).status).toBe(401);
  });

  it("limits a role to its permissions", async () => {
    const { body } = await login(app, "viewer@test.local");
    expect(body.admin.permissions).toEqual(["dashboard.view", "reports.export", "reports.view"]);
    const call = api(app, body.accessToken);
    expect((await call("GET", "/reports/members")).status).toBe(200);
    const denied = await call("GET", "/registrations");
    expect(denied.status).toBe(403);
    expect(denied.body.error.code).toBe("FORBIDDEN");
  });

  it("accepts an empty JSON body on body-less POSTs", async () => {
    const { body } = await login(app, "root@test.local");
    const res = await app.inject({ method: "POST", url: "/api/v1/admin/auth/logout", headers: { authorization: `Bearer ${body.accessToken}`, "content-type": "application/json" } });
    expect(res.statusCode).toBe(200);
  });
});
