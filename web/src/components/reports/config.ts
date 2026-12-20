// Report configuration helpers: defaults, validation and the request body.
import { api } from "@/lib/api";
import type { Cond, Config, Entity, FieldMeta, FilterRow, Metadata, Template } from "./types";
import { PLACE_LEVELS } from "./types";

export const EMPTY: Config = { entity: null, template: null, columns: [], rows: [], combinator: "AND", sort: null, groupBy: [], ageGroups: [] };

let seq = 0;
export const rid = () => `r${Date.now().toString(36)}${(seq++).toString(36)}`;

export function fieldsFor(meta: Metadata, entity: Entity, purpose: "columns" | "filters"): FieldMeta[] {
  if (entity === "members") return meta.member.categories.flatMap((c) => c.fields);
  const fam = meta.family.categories.flatMap((c) => c.fields);
  return purpose === "columns" ? fam : [...fam, ...meta.family.memberFilterCategories.flatMap((c) => c.fields)];
}

/** Location level fields are edited through "place" rows, not one by one. */
export const isPlaceLevel = (key: string) => Object.values(PLACE_LEVELS).some((l) => (l as readonly string[]).includes(key));

export function defaults(meta: Metadata, entity: Entity): Config {
  const m = entity === "members" ? meta.member : meta.family;
  return { ...EMPTY, entity, columns: [...m.defaultColumns], sort: { ...m.defaultSort }, ageGroups: meta.defaultAgeGroups.map((g) => ({ ...g })) };
}

/** Turns a template's conditions back into builder rows (location cascades are regrouped). */
export function fromTemplate(meta: Metadata, t: Template): Config {
  const rows: FilterRow[] = [];
  for (const c of t.conditions) rows.push(condToRow(c));
  return { ...defaults(meta, t.entity), template: t.key, columns: [...t.columns], rows, combinator: t.combinator, sort: { ...t.sort }, groupBy: [...t.groupBy] };
}

function condToRow(c: Cond): FilterRow {
  const many = Array.isArray(c.value) ? (c.value as string[]) : [];
  return { id: rid(), kind: "field", field: c.field, op: c.op, value: many.length ? "" : String(c.value ?? ""), value2: String(c.value2 ?? ""), values: many };
}

export type RowError = { field?: string; op?: string; value?: string };

/** Client-side check; the server validates again. */
export function rowError(row: FilterRow, meta: Metadata, entity: Entity): RowError | null {
  if (row.kind === "place") return row.d ? null : { value: "Choose at least a district." };
  if (!row.field) return { field: "Choose a field." };
  const f = fieldsFor(meta, entity, "filters").find((x) => x.key === row.field);
  if (!f) return { field: "Choose a field." };
  if (!row.op) return { op: "Choose a condition." };
  const arity = meta.operators[f.type].find((o) => o.key === row.op)?.arity;
  if (arity === 0) return null;
  if (arity === "many") return row.values.length ? null : { value: "Choose at least one value." };
  if (!row.value.trim()) return { value: "Enter a value." };
  if (f.type === "number" && !/^\d+$/.test(row.value.trim())) return { value: "Enter a whole number." };
  if (arity === 2) {
    if (!row.value2.trim()) return { value: "Enter both values." };
    if (f.type === "number" && (!/^\d+$/.test(row.value2.trim()) || Number(row.value2) < Number(row.value))) return { value: "The second number must not be smaller than the first." };
    if (f.type === "date" && row.value2 < row.value) return { value: "The end date must not be before the start date." };
  }
  return null;
}

export function rowToConds(row: FilterRow, meta: Metadata, entity: Entity): Cond[] {
  if (row.kind === "place") {
    const keys = PLACE_LEVELS[row.scope];
    const vals = [row.d, row.t, row.g, row.v];
    const chosen = vals.map((v, i) => ({ field: keys[i] as string, value: v })).filter((x) => x.value);
    // The deepest chosen level implies the ones above it, so one condition is
    // exact — and stays correct when filters are combined with OR.
    const last = chosen[chosen.length - 1];
    return [{ field: last.field, op: row.op, value: last.value }];
  }
  const f = fieldsFor(meta, entity, "filters").find((x) => x.key === row.field)!;
  const arity = meta.operators[f.type].find((o) => o.key === row.op)?.arity;
  const conv = (v: string) => (f.type === "number" ? Number(v) : v.trim());
  if (arity === 0) return [{ field: row.field, op: row.op }];
  if (arity === "many") return [{ field: row.field, op: row.op, value: row.values }];
  if (arity === 2) return [{ field: row.field, op: row.op, value: conv(row.value), value2: conv(row.value2) }];
  return [{ field: row.field, op: row.op, value: conv(row.value) }];
}

/** Body for /reports/run and /reports/export/* — null while the configuration is incomplete. */
export function toBody(cfg: Config, meta: Metadata) {
  if (!cfg.entity || !cfg.columns.length) return null;
  if (cfg.rows.some((r) => rowError(r, meta, cfg.entity!))) return null;
  const conditions = cfg.rows.flatMap((r) => rowToConds(r, meta, cfg.entity!));
  return {
    entity: cfg.entity, columns: cfg.columns, conditions, combinator: cfg.combinator,
    sort: cfg.sort ?? undefined, groupBy: cfg.groupBy,
    ageGroups: cfg.groupBy.includes("ageGroup") ? cfg.ageGroups.map((g) => ({ from: g.from, ...(g.to === null ? {} : { to: g.to }) })) : undefined,
  };
}

// ───────── option lists (field-options), cached per session ─────────

const cache = new Map<string, Promise<{ value: string; label: string }[]>>();
export function loadOptions(entity: Entity, field: string, parent?: string) {
  const k = `${entity}|${field}|${parent ?? ""}`;
  if (!cache.has(k)) {
    const p = api<{ items: { value: string; label: string }[] }>("/reports/field-options", { query: { entity, field, parent } }).then((r) => r.items);
    p.catch(() => cache.delete(k));
    cache.set(k, p);
  }
  return cache.get(k)!;
}
