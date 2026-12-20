"use client";
import { useEffect, useId, useState } from "react";
import { Plus, Trash2, X } from "lucide-react";
import { Button, cx, inputCls } from "@/components/ui";
import { fieldsFor, isPlaceLevel, loadOptions, rid, rowError } from "./config";
import type { Entity, FieldMeta, FilterRow, Metadata } from "./types";
import { LEVEL_LABEL, PLACE_LABEL, PLACE_LEVELS } from "./types";

type Opt = { value: string; label: string };

function useOptionList(entity: Entity, field: string | null, parent?: string | null, enabled = true) {
  const [state, setState] = useState<{ key: string; items: Opt[] } | null>(null);
  const key = `${entity}|${field}|${parent ?? ""}`;
  useEffect(() => {
    if (!field || !enabled) return;
    let live = true;
    loadOptions(entity, field, parent ?? undefined).then((items) => live && setState({ key, items })).catch(() => live && setState({ key, items: [] }));
    return () => { live = false; };
  }, [entity, field, parent, enabled, key]);
  return state?.key === key ? state.items : null;
}

const newFieldRow = (): FilterRow => ({ id: rid(), kind: "field", field: "", op: "", value: "", value2: "", values: [] });

/** Step 3: Field / Condition / Value / Remove rows, AND/OR, readable summary. */
export function FilterBuilder({
  meta, entity, rows, combinator, onRows, onCombinator, showErrors,
}: {
  meta: Metadata; entity: Entity; rows: FilterRow[]; combinator: "AND" | "OR";
  onRows: (r: FilterRow[]) => void; onCombinator: (c: "AND" | "OR") => void; showErrors: boolean;
}) {
  const [descs, setDescs] = useState<Record<string, string>>({});
  const setRow = (id: string, r: FilterRow) => onRows(rows.map((x) => (x.id === id ? r : x)));
  const remove = (id: string) => onRows(rows.filter((x) => x.id !== id));
  const complete = rows.filter((r) => !rowError(r, meta, entity));
  const radio = useId();

  return (
    <div className="flex flex-col gap-4">
      {rows.length > 1 && (
        <fieldset className="flex flex-wrap items-center gap-x-5 gap-y-2 text-sm">
          <legend className="sr-only">Combine filters</legend>
          <span className="font-semibold text-ink">Show records that match</span>
          {(["AND", "OR"] as const).map((c) => (
            <label key={c} className="inline-flex cursor-pointer items-center gap-2">
              <input type="radio" name={radio} className="size-4 accent-navy" checked={combinator === c} onChange={() => onCombinator(c)} />
              {c === "AND" ? "all filters (AND)" : "any filter (OR)"}
            </label>
          ))}
        </fieldset>
      )}

      {rows.length === 0 ? (
        <p className="rounded-xl border border-dashed border-line px-4 py-6 text-center text-sm text-muted">
          No filters — the report includes every record{entity === "members" ? " (approved members unless you filter by Registration Status)" : ""}.
        </p>
      ) : (
        <ol className="flex flex-col gap-3">
          {rows.map((r, i) => (
            <li key={r.id} aria-label={`Filter ${i + 1}`} className="rounded-xl border border-line bg-bg/50 p-3">
              <div className="mb-2 flex items-center justify-between">
                <span className="eyebrow">{i === 0 ? "Filter 1" : `${combinator === "AND" ? "and" : "or"} — filter ${i + 1}`}</span>
                <Button size="sm" variant="text" icon={<Trash2 className="size-4" />} onClick={() => remove(r.id)} aria-label={`Remove filter ${i + 1}`}>Remove</Button>
              </div>
              <RowEditor meta={meta} entity={entity} row={r} onChange={(n) => setRow(r.id, n)} showErrors={showErrors} onDesc={(d) => setDescs((s) => (s[r.id] === d ? s : { ...s, [r.id]: d }))} />
            </li>
          ))}
        </ol>
      )}

      <div className="flex flex-wrap gap-2">
        <Button variant="tonal" icon={<Plus className="size-4" />} onClick={() => onRows([...rows, newFieldRow()])}>Add filter</Button>
        <Button variant="danger-outline" onClick={() => onRows([])} disabled={!rows.length}>Clear filters</Button>
      </div>

      {complete.length > 0 && (
        <div aria-label="Active filters" className="flex flex-col gap-2">
          <span className="eyebrow">Active filters ({complete.length}) — combined with {combinator}</span>
          <ul className="flex flex-wrap gap-2">
            {complete.map((r) => (
              <li key={r.id} className="inline-flex max-w-full items-center gap-1 rounded-full bg-royal/10 py-1 pr-1 pl-3 text-[13px] text-navy">
                <span className="truncate">{descs[r.id] ?? "…"}</span>
                <button type="button" onClick={() => remove(r.id)} className="rounded-full p-1 hover:bg-royal/15" aria-label={`Remove filter: ${descs[r.id] ?? ""}`}><X className="size-3.5" /></button>
              </li>
            ))}
          </ul>
        </div>
      )}
    </div>
  );
}

function RowEditor({ meta, entity, row, onChange, showErrors, onDesc }: { meta: Metadata; entity: Entity; row: FilterRow; onChange: (r: FilterRow) => void; showErrors: boolean; onDesc: (d: string) => void }) {
  const err = showErrors ? rowError(row, meta, entity) : null;
  const fields = fieldsFor(meta, entity, "filters").filter((f) => f.filterable && !isPlaceLevel(f.key));
  const famKeys = new Set(meta.family.categories.flatMap((c) => c.fields.map((f) => f.key)));
  const cats = entity === "members" ? meta.member.categories : [...meta.family.categories, ...meta.family.memberFilterCategories];
  const scopes: ("native" | "present" | "family")[] =entity === "families" ? ["family", "present", "native"] : ["present", "native"];
  const placeLabel = (s: "native" | "present" | "family") => (entity === "families" && s !== "family" ? `Member ${PLACE_LABEL[s].toLowerCase()}` : PLACE_LABEL[s]);
  const fieldValue = row.kind === "place" ? `place:${row.scope}` : row.field;

  const pickField = (v: string) => {
    if (v.startsWith("place:")) onChange({ id: row.id, kind: "place", scope: v.slice(6) as "native", op: "is", d: "", t: "", g: "", v: "" });
    else {
      const f = fields.find((x) => x.key === v);
      const ops = f ? meta.operators[f.type].filter((o) => f.operators.includes(o.key)) : [];
      onChange({ id: row.id, kind: "field", field: v, op: ops[0]?.key ?? "", value: "", value2: "", values: [] });
    }
  };

  return (
    <div className="grid grid-cols-1 gap-3 md:grid-cols-[minmax(0,1.1fr)_minmax(0,0.8fr)_minmax(0,1.6fr)]">
      <LabeledSelect label="Field" value={fieldValue} onChange={pickField} error={err?.field}>
        <option value="">Choose a field…</option>
        <optgroup label="Location (cascading)">
          {scopes.map((s) => <option key={s} value={`place:${s}`}>{placeLabel(s)}</option>)}
        </optgroup>
        {cats.map((c) => {
          const fs = c.fields.filter((f) => fields.some((x) => x.key === f.key));
          const isMember = entity === "families" && !c.fields.every((f) => famKeys.has(f.key));
          return fs.length ? (
            <optgroup key={`${isMember ? "m" : "f"}${c.key}`} label={isMember ? `Member: ${c.label}` : c.label}>
              {fs.map((f) => <option key={f.key} value={f.key}>{isMember ? `Member ${f.label.charAt(0).toLowerCase()}${f.label.slice(1)}` : f.label}</option>)}
            </optgroup>
          ) : null;
        })}
      </LabeledSelect>
      {row.kind === "place" ? (
        <PlaceEditor entity={entity} row={row} onChange={onChange} error={err?.value} onDesc={(d) => onDesc(`${placeLabel(row.scope)} ${row.op === "is" ? "is" : "is not"} ${d}`)} />
      ) : (
        <FieldEditor meta={meta} entity={entity} row={row} field={fields.find((f) => f.key === row.field)} onChange={onChange} err={err} onDesc={onDesc} />
      )}
    </div>
  );
}

function LabeledSelect({ label, value, onChange, children, error, disabled }: { label: string; value: string; onChange: (v: string) => void; children: React.ReactNode; error?: string; disabled?: boolean }) {
  const id = useId();
  return (
    <div className="flex min-w-0 flex-col gap-1">
      <label htmlFor={id} className="text-[12px] font-semibold text-muted">{label}</label>
      <select id={id} value={value} disabled={disabled} onChange={(e) => onChange(e.target.value)} aria-invalid={!!error || undefined} className={cx(inputCls(!!error), "pr-8")}>{children}</select>
      {error && <p role="alert" className="text-xs font-medium text-danger">{error}</p>}
    </div>
  );
}

function FieldEditor({ meta, entity, row, field, onChange, err, onDesc }: { meta: Metadata; entity: Entity; row: FilterRow & { kind: "field" }; field?: FieldMeta; onChange: (r: FilterRow) => void; err: { op?: string; value?: string } | null; onDesc: (d: string) => void }) {
  const ops = field ? meta.operators[field.type].filter((o) => field.operators.includes(o.key)) : [];
  const op = ops.find((o) => o.key === row.op);
  const isChoice = field?.type === "enum" || field?.type === "location";
  const options = useOptionList(entity, isChoice ? row.field : null);
  const set = (p: Partial<typeof row>) => onChange({ ...row, ...p });
  const vid = useId();

  useEffect(() => {
    if (!field || !op) return;
    const lab = (v: string) => options?.find((o) => o.value === v)?.label ?? v;
    const fmt = (v: string) => (field.type === "date" && /^\d{4}-\d{2}-\d{2}$/.test(v) ? v.split("-").reverse().join("-") : v);
    const val = op.arity === 0 ? "" : op.arity === "many" ? row.values.map(lab).join(", ") : op.arity === 2 ? `${fmt(row.value)} and ${fmt(row.value2)}` : isChoice ? lab(row.value) : `“${fmt(row.value)}”`;
    onDesc(`${field.label} ${op.label}${val ? ` ${val}` : ""}`);
  }, [field, op, row, options, isChoice, onDesc]);

  const inputType = field?.type === "number" ? "number" : field?.type === "date" ? "date" : "text";
  return (
    <>
      <LabeledSelect label="Condition" value={row.op} onChange={(v) => set({ op: v, values: v === "anyOf" && row.value ? [row.value] : row.values })} error={err?.op} disabled={!field}>
        {!field && <option value="">—</option>}
        {ops.map((o) => <option key={o.key} value={o.key}>{o.label}</option>)}
      </LabeledSelect>
      <div className="flex min-w-0 flex-col gap-1">
        <label htmlFor={vid} className="text-[12px] font-semibold text-muted">Value</label>
        {!field || !op ? (
          <input id={vid} disabled className={inputCls()} placeholder="Choose a field first" />
        ) : op.arity === 0 ? (
          <p id={vid} className="flex h-10 items-center text-sm text-muted">No value needed</p>
        ) : isChoice && op.arity === "many" ? (
          <div id={vid} role="group" aria-label={`${field.label} values`} className={cx("max-h-40 overflow-y-auto rounded-[10px] border bg-white px-3 py-2", err?.value ? "border-danger" : "border-line")}>
            {!options ? <p className="text-sm text-muted">Loading…</p> : options.map((o) => (
              <label key={o.value} className="flex min-h-7 cursor-pointer items-center gap-2 text-sm">
                <input type="checkbox" className="size-4 accent-navy" checked={row.values.includes(o.value)} onChange={(e) => set({ values: e.target.checked ? [...row.values, o.value] : row.values.filter((x) => x !== o.value) })} />
                {o.label}
              </label>
            ))}
          </div>
        ) : isChoice ? (
          <select id={vid} value={row.value} onChange={(e) => set({ value: e.target.value })} aria-invalid={!!err?.value || undefined} className={cx(inputCls(!!err?.value), "pr-8")}>
            <option value="">{options ? "Choose…" : "Loading…"}</option>
            {options?.map((o) => <option key={o.value} value={o.value}>{o.label}</option>)}
          </select>
        ) : (
          <div className="flex items-center gap-2">
            <input id={vid} type={inputType} min={inputType === "number" ? 0 : undefined} inputMode={inputType === "number" ? "numeric" : undefined} value={row.value} onChange={(e) => set({ value: e.target.value })} aria-invalid={!!err?.value || undefined} className={inputCls(!!err?.value)} placeholder={field.sensitive ? "12-digit number" : undefined} />
            {op.arity === 2 && (
              <>
                <span className="text-sm text-muted">and</span>
                <input aria-label="Second value" type={inputType} min={inputType === "number" ? 0 : undefined} value={row.value2} onChange={(e) => set({ value2: e.target.value })} aria-invalid={!!err?.value || undefined} className={inputCls(!!err?.value)} />
              </>
            )}
          </div>
        )}
        {err?.value && <p role="alert" className="text-xs font-medium text-danger">{err.value}</p>}
      </div>
    </>
  );
}

function PlaceEditor({ entity, row, onChange, error, onDesc }: { entity: Entity; row: FilterRow & { kind: "place" }; onChange: (r: FilterRow) => void; error?: string; onDesc: (d: string) => void }) {
  const keys = PLACE_LEVELS[row.scope];
  const optEntity: Entity = row.scope === "family" ? "families" : "members";
  const d = useOptionList(optEntity, keys[0]);
  const t = useOptionList(optEntity, keys[1], row.d, !!row.d);
  const g = useOptionList(optEntity, keys[2], row.t, !!row.t);
  const v = useOptionList(optEntity, keys[3], row.g, !!row.g);
  const lists = [d, t, g, v];
  const vals = [row.d, row.t, row.g, row.v];

  useEffect(() => {
    const names = vals.map((x, i) => lists[i]?.find((o) => o.value === x)?.label).filter(Boolean);
    onDesc(names.join(" › ") || "…");
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [row, d, t, g, v, onDesc]);

  const set = (i: number, val: string) => {
    const n = [...vals];
    n[i] = val;
    for (let j = i + 1; j < 4; j++) n[j] = "";
    onChange({ ...row, d: n[0], t: n[1], g: n[2], v: n[3] });
  };
  return (
    <>
      <LabeledSelect label="Condition" value={row.op} onChange={(o) => onChange({ ...row, op: o as "is" | "isNot" })}>
        <option value="is">is</option>
        <option value="isNot">is not</option>
      </LabeledSelect>
      <div className="flex min-w-0 flex-col gap-1">
        <div role="group" aria-label={`${PLACE_LABEL[row.scope]} value`} className="grid grid-cols-1 gap-2 sm:grid-cols-2">
          {LEVEL_LABEL.map((lab, i) => (
            <LabeledSelect key={lab} label={lab} value={vals[i]} onChange={(x) => set(i, x)} disabled={i > 0 && !vals[i - 1]} error={i === 0 ? error : undefined}>
              <option value="">{i > 0 && !vals[i - 1] ? `Choose ${LEVEL_LABEL[i - 1].toLowerCase()} first` : lists[i] ? (i === 0 ? "Choose…" : "Any") : "Loading…"}</option>
              {lists[i]?.map((o) => <option key={o.value} value={o.value}>{o.label}</option>)}
            </LabeledSelect>
          ))}
        </div>
        {entity === "families" && row.scope !== "family" && <p className="text-xs text-muted">Matches families with at least one member living in / native to this place.</p>}
      </div>
    </>
  );
}
