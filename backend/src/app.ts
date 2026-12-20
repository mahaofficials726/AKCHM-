import cors from "@fastify/cors";
import helmet from "@fastify/helmet";
import multipart from "@fastify/multipart";
import rateLimit from "@fastify/rate-limit";
import { Prisma } from "@prisma/client";
import Fastify from "fastify";
import { config } from "./config.js";
import { ApiError } from "./lib/errors.js";
import { adminRoutes } from "./routes/admin/index.js";
import { authRoutes } from "./routes/auth.js";
import { fileRoutes } from "./routes/files.js";
import { memberRoutes } from "./routes/member.js";
import { publicRoutes } from "./routes/public.js";

export async function buildApp(opts: { logger?: boolean } = {}) {
  const app = Fastify({ logger: opts.logger ?? false, trustProxy: true, bodyLimit: 2 * 1024 * 1024 });

  await app.register(helmet, { crossOriginResourcePolicy: { policy: "cross-origin" }, contentSecurityPolicy: false });
  await app.register(cors, {
    origin: config.corsOrigins.includes("*") ? true : config.corsOrigins,
    methods: ["GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"],
    exposedHeaders: ["ETag", "Content-Disposition"],
  });
  await app.register(rateLimit, { global: false });
  await app.register(multipart, { limits: { fileSize: config.maxUploadBytes, files: 1 } });

  // Browser HTTP clients commonly send `Content-Type: application/json` on
  // body-less POSTs (approve, publish, welcome…). Treat an empty body as {}
  // instead of rejecting it; everything else goes through Fastify's own parser.
  const parseJson = app.getDefaultJsonParser("error", "error");
  app.addContentTypeParser("application/json", { parseAs: "string" }, (req, body, done) => {
    if (typeof body === "string" && body.trim() === "") return done(null, {});
    parseJson(req, body as string, done);
  });

  app.setErrorHandler((err: unknown, req, reply) => {
    if (err instanceof ApiError)
      return reply.status(err.status).send({ error: { code: err.code, message: err.message, details: err.details } });
    if (err instanceof Prisma.PrismaClientKnownRequestError) {
      if (err.code === "P2002")
        return reply.status(409).send({ error: { code: "CONFLICT", message: "A record with these details already exists.", details: { target: err.meta?.target } } });
      if (err.code === "P2025") return reply.status(404).send({ error: { code: "NOT_FOUND", message: "Record not found." } });
      if (err.code === "P2003") return reply.status(409).send({ error: { code: "IN_USE", message: "This record is in use and cannot be removed." } });
    }
    const e = err as { statusCode?: number; message?: string; code?: string };
    if (e.statusCode === 429) return reply.status(429).send({ error: { code: "RATE_LIMITED", message: "Too many attempts. Please wait a moment and try again." } });
    if (e.statusCode && e.statusCode < 500)
      return reply.status(e.statusCode).send({ error: { code: e.code ?? "BAD_REQUEST", message: e.message ?? "Bad request." } });
    req.log.error(err);
    if (process.env.NODE_ENV !== "test") console.error(err);
    return reply.status(500).send({ error: { code: "INTERNAL", message: "Something went wrong on our side. Please try again." } });
  });

  // Unknown routes answer in the same error envelope as everything else.
  app.setNotFoundHandler((req, reply) =>
    reply.status(404).send({ error: { code: "NOT_FOUND", message: `No such endpoint: ${req.method} ${req.url.split("?")[0]}` } }),
  );

  app.get("/", async () => ({
    name: "DMST API",
    version: "0.1.0",
    status: "ok",
    message: "The DMST backend is running. Use /health or the /api/v1/* endpoints.",
  }));
  app.get("/health", async () => ({ ok: true, time: new Date().toISOString() }));
  await app.register(fileRoutes);
  await app.register(publicRoutes, { prefix: "/api/v1/public" });
  await app.register(authRoutes, { prefix: "/api/v1/auth" });
  await app.register(memberRoutes, { prefix: "/api/v1" });
  await app.register(adminRoutes, { prefix: "/api/v1/admin" });
  return app;
}
