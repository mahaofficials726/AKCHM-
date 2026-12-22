import { Prisma } from '@prisma/client';

/**
 * Kannada versions of the app content.
 *
 * Each content row keeps its Kannada text in a `kn` JSON object with the same
 * keys as the English fields (`title`, `body`, `benefits`, ...). The app asks
 * for Kannada with `?lang=kn`; a field with no Kannada text falls back to the
 * English one, so a half-translated item still shows everything.
 */

export type ContentLang = 'en' | 'kn';
type Kn = Record<string, unknown>;

/** `?lang=kn` → Kannada; anything else → English. */
export const contentLang = (q?: string): ContentLang => (q === 'kn' ? 'kn' : 'en');

/** The stored `kn` object, or an empty one. */
export const knOf = (v: unknown): Kn => (v && typeof v === 'object' && !Array.isArray(v) ? (v as Kn) : {});

/** Kannada fields as stored: empty strings and empty lists are dropped. */
export function cleanKn(v: object | undefined): Prisma.InputJsonValue | undefined {
  if (v === undefined) return undefined;
  const out: Record<string, string | string[]> = {};
  for (const [k, x] of Object.entries(v)) {
    if (typeof x === 'string' && x.trim()) out[k] = x.trim();
    else if (Array.isArray(x) && x.length) out[k] = x.filter((s): s is string => typeof s === 'string');
  }
  return out;
}

/** The Kannada `key` of `kn` when Kannada is asked for and saved; otherwise `en`. */
export function local<T extends string | string[] | null>(lang: ContentLang, kn: unknown, key: string, en: T): T {
  if (lang !== 'kn') return en;
  const v = knOf(kn)[key];
  if (typeof v === 'string' && v.trim()) return v as T;
  if (Array.isArray(v) && v.length) return v as T;
  return en;
}
