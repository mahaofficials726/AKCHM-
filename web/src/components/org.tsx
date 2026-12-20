"use client";
import { useEffect, useState } from "react";
import { Users } from "lucide-react";
import type { Organization } from "@/lib/types";
import { cx } from "./ui";

let cache: Promise<Organization | null> | null = null;
const listeners = new Set<(o: Organization | null) => void>();

export function loadOrganization(force = false) {
  if (!cache || force) {
    cache = fetch("/api/v1/public/organization", { cache: "no-store" })
      .then((r) => (r.ok ? (r.json() as Promise<Organization>) : null))
      .catch(() => null);
    void cache.then((o) => listeners.forEach((l) => l(o)));
  }
  return cache;
}

/** Public organization settings (logo, footer, address, social links). */
export function useOrganization() {
  const [org, setOrg] = useState<Organization | null>(null);
  useEffect(() => {
    listeners.add(setOrg);
    void loadOrganization().then(setOrg);
    return () => {
      listeners.delete(setOrg);
    };
  }, []);
  return org;
}

/** Resolves server-relative file URLs (e.g. /api/v1/files/public/x.png) through the same-origin BFF. */
export function fileUrl(u?: string | null) {
  if (!u) return null;
  if (u.startsWith("/api/v1/")) return u;
  if (u.startsWith("/files/")) return `/api/v1${u}`;
  try {
    const p = new URL(u);
    if (p.pathname.startsWith("/api/v1/")) return p.pathname + p.search;
  } catch {
    /* relative */
  }
  return u;
}

export function LogoTile({ org, size = 40, className }: { org: Organization | null; size?: number; className?: string }) {
  const src = fileUrl(org?.logoUrl);
  if (src) {
    // eslint-disable-next-line @next/next/no-img-element
    return <img src={src} alt="Organization logo" width={size} height={size} className={cx("rounded-xl bg-white object-contain", className)} style={{ width: size, height: size }} />;
  }
  return (
    <span className={cx("inline-flex items-center justify-center rounded-xl bg-navy text-white ring-1 ring-white/15", className)} style={{ width: size, height: size }} aria-label="DMST">
      <Users style={{ width: size * 0.5, height: size * 0.5 }} strokeWidth={1.6} aria-hidden />
    </span>
  );
}
