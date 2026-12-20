import { mkdirSync, writeFileSync } from 'node:fs';
import * as path from 'node:path';
import { config } from './config';
import { ApiError } from './errors';
import { randomToken } from './crypto';

export type Kind = 'png' | 'jpg' | 'webp' | 'svg';

export function sniff(buf: Buffer): Kind | null {
  if (buf.length > 8 && buf.subarray(0, 8).equals(Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]))) return 'png';
  if (buf.length > 3 && buf[0] === 0xff && buf[1] === 0xd8 && buf[2] === 0xff) return 'jpg';
  if (buf.length > 12 && buf.subarray(0, 4).toString('ascii') === 'RIFF' && buf.subarray(8, 12).toString('ascii') === 'WEBP') return 'webp';
  const head = buf.subarray(0, 512).toString('utf8').trimStart();
  if (/^(<\?xml[^>]*>\s*)?(<!--[\s\S]*?-->\s*)*(<!DOCTYPE svg[^>]*>\s*)?<svg[\s>]/i.test(head)) return 'svg';
  return null;
}

export function checkImage(file: Express.Multer.File | undefined, allowed: Kind[]): Kind {
  if (!file) throw new ApiError(422, 'VALIDATION_FAILED', 'Choose a file to upload.', { fields: { file: 'Required.' } });
  if (file.size > config.maxUploadBytes) throw new ApiError(413, 'FILE_TOO_LARGE', 'The file is larger than 2 MB.');
  const kind = sniff(file.buffer);
  if (!kind || !allowed.includes(kind)) throw new ApiError(415, 'UNSUPPORTED_FILE', `Upload a ${allowed.map((k) => k.toUpperCase()).join(', ')} image.`);
  if (kind === 'svg') {
    const s = file.buffer.toString('utf8');
    if (/<script|on\w+\s*=|javascript:|<foreignObject|<iframe|<embed|<object/i.test(s)) throw new ApiError(415, 'UNSUPPORTED_FILE', 'This SVG contains scripts or embedded content and cannot be used.');
  }
  return kind;
}

export function store(dir: 'public' | 'photos', buf: Buffer, ext: Kind): string {
  const folder = path.join(config.storageDir, dir);
  mkdirSync(folder, { recursive: true });
  const name = `${randomToken(12)}.${ext}`;
  writeFileSync(path.join(folder, name), buf);
  return name;
}

export const fileUrl = (dir: 'public' | 'photos', name: string | null) => (name ? `/api/v1/files/${dir}/${name}` : null);
