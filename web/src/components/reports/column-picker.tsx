"use client";
import { useMemo, useState } from "react";
import { ArrowDown, ArrowUp, ChevronDown, Lock, Search, X } from "lucide-react";
import { Button, cx } from "@/components/ui";
import type { Category } from "./types";

/** Step 2: choose and order report columns. */
export function ColumnPicker({ categories, value, onChange }: { categories: Category[]; value: string[]; onChange: (cols: string[]) => void }) {
  const [q, setQ] = useState("");
  const all = useMemo(() => categories.flatMap((c) => c.fields), [categories]);
  const label = (k: string) => all.find((f) => f.key === k)?.label ?? k;
  const needle = q.trim().toLowerCase();
  const shown = categories.map((c) => ({ ...c, fields: c.fields.filter((f) => !needle || f.label.toLowerCase().includes(needle)) })).filter((c) => c.fields.length);
  const toggle = (k: string, on: boolean) => onChange(on ? [...value, k] : value.filter((x) => x !== k));
  const move = (i: number, d: -1 | 1) => {
    const n = [...value];
    [n[i], n[i + d]] = [n[i + d], n[i]];
    onChange(n);
  };

  return (
    <div className="grid grid-cols-1 gap-5 lg:grid-cols-[minmax(0,1fr)_320px]">
      <div className="flex min-w-0 flex-col gap-3">
        <div className="flex flex-wrap items-center gap-2">
          <label className="relative min-w-[200px] flex-1">
            <span className="sr-only">Search fields</span>
            <Search className="pointer-events-none absolute top-1/2 left-3 size-4 -translate-y-1/2 text-muted" aria-hidden />
            <input type="search" value={q} onChange={(e) => setQ(e.target.value)} placeholder="Search fields" className="h-10 w-full rounded-[10px] border border-line bg-white pr-3 pl-9 text-sm outline-none focus:border-royal focus:ring-4 focus:ring-royal/15" />
          </label>
          <Button size="sm" onClick={() => onChange([...value, ...all.map((f) => f.key).filter((k) => !value.includes(k))])}>Select all</Button>
          <Button size="sm" variant="danger-outline" onClick={() => onChange([])} disabled={!value.length}>Clear columns</Button>
        </div>
        <p className="text-sm text-muted" data-testid="column-count"><strong className="text-ink">{value.length}</strong> of {all.length} columns selected</p>
        <div className="flex flex-col gap-2">
          {shown.map((c) => {
            const on = c.fields.filter((f) => value.includes(f.key)).length;
            return (
              <details key={c.key} open={!!needle || c.key === categories[0]?.key} className="group rounded-xl border border-line bg-white">
                <summary className="flex cursor-pointer list-none items-center gap-2 px-4 py-2.5 text-sm font-semibold text-navy">
                  <ChevronDown className="size-4 transition-transform group-open:rotate-180" aria-hidden />
                  <span className="flex-1">{c.label}</span>
                  <span className="text-xs font-medium text-muted">{on}/{c.fields.length}</span>
                </summary>
                <div className="grid grid-cols-1 gap-x-4 gap-y-1 border-t border-line px-4 py-3 sm:grid-cols-2 xl:grid-cols-3">
                  {c.fields.map((f) => (
                    <label key={f.key} className="flex min-h-8 cursor-pointer items-center gap-2 rounded-md px-1 text-sm hover:bg-bg">
                      <input type="checkbox" className="size-4 shrink-0 accent-navy" checked={value.includes(f.key)} onChange={(e) => toggle(f.key, e.target.checked)} />
                      <span>{f.label}</span>
                      {f.sensitive && <Lock className="size-3.5 text-warning" aria-label="Restricted field" />}
                    </label>
                  ))}
                </div>
              </details>
            );
          })}
          {!shown.length && <p className="px-1 py-4 text-sm text-muted">No field matches “{q}”.</p>}
        </div>
      </div>

      <div className="flex flex-col gap-2 rounded-xl border border-line bg-bg/60 p-3" aria-label="Selected columns in order">
        <h3 className="eyebrow px-1">Selected columns (report order)</h3>
        {!value.length ? (
          <p className="px-1 py-6 text-center text-sm text-muted">No columns selected. Choose at least one column to run the report.</p>
        ) : (
          <ol className="flex max-h-[420px] flex-col gap-1 overflow-y-auto">
            {value.map((k, i) => (
              <li key={k} className="flex items-center gap-1 rounded-lg bg-white px-2 py-1 text-sm shadow-[0_0_0_1px_var(--color-line)]">
                <span className="w-6 shrink-0 text-right text-xs text-muted">{i + 1}.</span>
                <span className="min-w-0 flex-1 truncate" title={label(k)}>{label(k)}</span>
                <button type="button" className={cx("rounded p-1 text-muted hover:bg-bg hover:text-ink disabled:opacity-30")} disabled={i === 0} onClick={() => move(i, -1)} aria-label={`Move ${label(k)} up`}><ArrowUp className="size-3.5" /></button>
                <button type="button" className="rounded p-1 text-muted hover:bg-bg hover:text-ink disabled:opacity-30" disabled={i === value.length - 1} onClick={() => move(i, 1)} aria-label={`Move ${label(k)} down`}><ArrowDown className="size-3.5" /></button>
                <button type="button" className="rounded p-1 text-muted hover:bg-danger/10 hover:text-danger" onClick={() => toggle(k, false)} aria-label={`Remove ${label(k)}`}><X className="size-3.5" /></button>
              </li>
            ))}
          </ol>
        )}
      </div>
    </div>
  );
}
