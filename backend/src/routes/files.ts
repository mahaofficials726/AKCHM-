import type { FastifyInstance, FastifyRequest } from "fastify";
import { createReadStream, existsSync } from "node:fs";
import { mkdir, writeFile } from "node:fs/promises";
import path from "node:path";
import { config } from "../config.js";
import { prisma } from "../db.js";
import { badRequest, notFound } from "../lib/errors.js";
import { sha256 } from "../lib/crypto.js";

const ALLOWED: Record<string, { ext: string; magic: (b: Buffer) => boolean }> = {
  "image/png": { ext: "png", magic: (b) => b.subarray(0, 8).equals(Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a])) },
  "image/jpeg": { ext: "jpg", magic: (b) => b[0] === 0xff && b[1] === 0xd8 && b[2] === 0xff },
  "image/webp": { ext: "webp", magic: (b) => b.subarray(0, 4).toString() === "RIFF" && b.subarray(8, 12).toString() === "WEBP" },
  "image/x-icon": { ext: "ico", magic: (b) => b[0] === 0 && b[1] === 0 && b[2] === 1 && b[3] === 0 },
  "image/vnd.microsoft.icon": { ext: "ico", magic: (b) => b[0] === 0 && b[1] === 0 && b[2] === 1 && b[3] === 0 },
};

function pngSize(b: Buffer) {
  return b.length > 24 ? { width: b.readUInt32BE(16), height: b.readUInt32BE(20) } : {};
}

// Stores an uploaded image after checking its declared type against its
// actual bytes. SVG is refused: it can carry script.
export async function saveUpload(req: FastifyRequest, purpose: string, createdById?: string) {
  const file = await req.file();
  if (!file) throw badRequest("Choose a file to upload.");
  const kind = ALLOWED[file.mimetype];
  if (!kind) throw badRequest("Use a PNG, JPG, WebP or ICO image.");
  const buf = await file.toBuffer();
  if (file.file.truncated) throw badRequest(`Images must be ${config.maxUploadBytes / 1024 / 1024} MB or smaller.`);
  if (!kind.magic(buf)) throw badRequest("The file content does not match its type.");
  const hash = sha256(buf);
  const dir = path.resolve(config.storageDir, "uploads", hash.slice(0, 2));
  await mkdir(dir, { recursive: true });
  const storagePath = path.join(dir, `${hash}.${kind.ext}`);
  if (!existsSync(storagePath)) await writeFile(storagePath, buf);
  const dims = kind.ext === "png" ? pngSize(buf) : {};
  return prisma.upload.create({
    data: { sha256: hash, mime: file.mimetype, size: buf.length, ext: kind.ext, originalName: file.filename.slice(0, 200), purpose, storagePath, createdById, ...dims },
  });
}

export async function fileRoutes(app: FastifyInstance) {
  // URLs carry a content-hash segment, so a changed image gets a new URL and
  // the old one can be cached forever.
  app.get<{ Params: { id: string; name: string } }>("/files/:id/:name", async (req, reply) => {
    const f = await prisma.upload.findUnique({ where: { id: req.params.id } });
    if (!f || !existsSync(f.storagePath)) throw notFound("File");
    reply.header("Content-Type", f.mime);
    reply.header("Cache-Control", "public, max-age=31536000, immutable");
    reply.header("X-Content-Type-Options", "nosniff");
    return reply.send(createReadStream(f.storagePath));
  });
}
