"use client";
import { useCallback, useEffect, useState } from "react";
import { api, type Query } from "./api";
import type { Options, Ref } from "./types";

export function useApi<T>(path: string | null, query?: Query) {
  const [data, setData] = useState<T | null>(null);
  const [error, setError] = useState<unknown>(null);
  const [loading, setLoading] = useState(!!path);
  const [tick, setTick] = useState(0);
  const key = path ? path + JSON.stringify(query ?? {}) : null;

  useEffect(() => {
    if (!path) return;
    const ac = new AbortController();
    setLoading(true);
    setError(null);
    api<T>(path, { query: JSON.parse(key!.slice(path.length)) as Query, signal: ac.signal })
      .then((d) => setData(d))
      .catch((e) => {
        if ((e as Error)?.name !== "AbortError") setError(e);
      })
      .finally(() => {
        if (!ac.signal.aborted) setLoading(false);
      });
    return () => ac.abort();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [key, tick]);

  const reload = useCallback(() => setTick((t) => t + 1), []);
  return { data, error, loading, reload, setData };
}

let optionsCache: Promise<Options> | null = null;
export function useOptions() {
  const [opts, setOpts] = useState<Options | null>(null);
  useEffect(() => {
    optionsCache ??= api<Options>("/lookups/options").catch((e) => {
      optionsCache = null;
      throw e;
    });
    optionsCache.then(setOpts).catch(() => setOpts(null));
  }, []);
  return opts;
}

const locCache = new Map<string, Promise<Ref[]>>();
export function fetchLocations(kind: "districts" | "taluks" | "gram-panchayats" | "villages", parentId?: string) {
  const parentKey = kind === "taluks" ? "districtId" : kind === "gram-panchayats" ? "talukId" : kind === "villages" ? "gramPanchayatId" : "";
  const key = `${kind}:${parentId ?? ""}`;
  if (!locCache.has(key)) {
    const p = api<Ref[] | { items: Ref[] }>(`/lookups/${kind}`, { query: parentKey ? { [parentKey]: parentId } : {} })
      .then((r) => (Array.isArray(r) ? r : r.items))
      .catch((e) => {
        locCache.delete(key);
        throw e;
      });
    locCache.set(key, p);
  }
  return locCache.get(key)!;
}
export function clearLocationCache() {
  locCache.clear();
}

export function useDebounced<T>(v: T, ms = 300) {
  const [d, setD] = useState(v);
  useEffect(() => {
    const t = setTimeout(() => setD(v), ms);
    return () => clearTimeout(t);
  }, [v, ms]);
  return d;
}
