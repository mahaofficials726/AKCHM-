"use client";
import { Fragment, useState } from "react";
import { ChevronDown, ChevronLeft, ChevronRight } from "lucide-react";
import { EmptyState, ErrorState, Skeleton, cx } from "@/components/ui";
import type { RunResult } from "./types";

const fmtDate = (v: string) => (/^\d{4}-\d{2}-\d{2}$/.test(v) ? v.split("-").reverse().join("-") : v);
const n = (x: number) => x.toLocaleString("en-IN");

function Cell({ v, type }: { v: unknown; type: "text" | "int" | "date" }) {
  if (v === null || v === undefined || v === "") return <span className="text-muted">—</span>;
  if (type === "date") return <span className="num whitespace-nowrap">{fmtDate(String(v))}</span>;
  if (type === "int") return <span className="num">{String(v)}</span>;
  return <>{String(v)}</>;
}

/** Group counts with overall total (spec §7). */
export function GroupTable({ res }: { res: RunResult }) {
  if (!res.groups.length) return null;
  const fam = res.entity === "families";
  return (
    <div className="overflow-x-auto rounded-2xl border border-line bg-white">
      <table className="w-full text-sm" aria-label="Group totals">
        <thead>
          <tr className="bg-[#F8FAFD]">
            <th scope="col" className="eyebrow px-4 py-2.5 text-left">{res.groupByLabel}</th>
            <th scope="col" className="eyebrow px-4 py-2.5 text-right">{fam ? "Families" : "People"}</th>
            {fam && <th scope="col" className="eyebrow px-4 py-2.5 text-right">People</th>}
          </tr>
        </thead>
        <tbody>
          {res.groups.map((g) => (
            <tr key={g.label} className="border-t border-line">
              <td className="px-4 py-2">{g.label}</td>
              <td className="num px-4 py-2 text-right font-semibold">{n(g.count)}</td>
              {fam && <td className="num px-4 py-2 text-right">{n(g.memberTotal ?? 0)}</td>}
            </tr>
          ))}
          <tr className="border-t-2 border-navy/20 bg-bg font-bold">
            <td className="px-4 py-2">Overall total</td>
            <td className="num px-4 py-2 text-right" data-testid="group-overall">{n(res.total)}</td>
            {fam && <td className="num px-4 py-2 text-right">{n(res.memberTotal ?? 0)}</td>}
          </tr>
        </tbody>
      </table>
    </div>
  );
}

export function ResultsTable({
  res, loading, error, onRetry, page, pageSize, onPage, onPageSize, linkedColumns,
}: {
  res: RunResult | null; loading: boolean; error: unknown; onRetry: () => void;
  page: number; pageSize: number; onPage: (p: number) => void; onPageSize: (s: number) => void;
  linkedColumns: { key: string; label: string }[];
}) {
  const [open, setOpen] = useState<Set<string>>(new Set());
  if (error) return <div className="rounded-2xl border border-line bg-white"><ErrorState error={error} onRetry={onRetry} /></div>;
  if (!res) return <div className="rounded-2xl border border-line bg-white p-5"><Skeleton className="h-48 w-full" /></div>;
  const fam = res.entity === "families";
  const pages = Math.max(1, Math.ceil(res.total / pageSize));
  const from = res.total ? (page - 1) * pageSize + 1 : 0;
  const to = Math.min(res.total, page * pageSize);
  const toggle = (id: string) => setOpen((s) => { const x = new Set(s); if (x.has(id)) x.delete(id); else x.add(id); return x; });

  return (
    <div className="overflow-hidden rounded-2xl border border-line bg-white">
      <div className="max-h-[70vh] overflow-auto">
        <table className="w-full min-w-max border-separate border-spacing-0 text-sm" aria-label="Report results" aria-busy={loading || undefined}>
          <thead>
            <tr>
              {fam && <th scope="col" className="sticky top-0 z-10 w-10 border-b border-line bg-[#F8FAFD] px-2 py-2.5"><span className="sr-only">People</span></th>}
              {res.columns.map((c) => (
                <th key={c.key} scope="col" className={cx("eyebrow sticky top-0 z-10 border-b border-line bg-[#F8FAFD] px-3 py-2.5 whitespace-nowrap", c.type === "int" ? "text-right" : "text-left")}>{c.label}</th>
              ))}
            </tr>
          </thead>
          <tbody className={cx(loading && "opacity-50")}>
            {res.items.map((r) => {
              const isOpen = open.has(r._id);
              return (
                <Fragment key={r._id}>
                  <tr className="transition-colors duration-150 hover:bg-bg/70">
                    {fam && (
                      <td className="border-b border-line px-2 py-1.5">
                        <button type="button" onClick={() => toggle(r._id)} aria-expanded={isOpen} aria-label={`${isOpen ? "Hide" : "Show"} people of ${String(r.familyCode ?? r.headName ?? "family")}`} className="press rounded-md p-1 text-royal hover:bg-royal/10">
                          <ChevronDown className={cx("size-4 transition-transform duration-200", isOpen && "rotate-180")} />
                        </button>
                      </td>
                    )}
                    {res.columns.map((c) => (
                      <td key={c.key} className={cx("border-b border-line px-3 py-2 align-top", c.type === "int" && "text-right", c.key === "memberCode" || c.key === "familyCode" ? "id-text whitespace-nowrap" : "max-w-[320px]")}>
                        <Cell v={r[c.key]} type={c.type} />
                      </td>
                    ))}
                  </tr>
                  {fam && isOpen && (
                    <tr>
                      <td colSpan={res.columns.length + 1} className="anim-fade border-b border-line bg-bg/60 px-4 py-3">
                        {!r._members?.length ? <p className="text-sm text-muted">No linked people.</p> : (
                          <table className="text-[13px]" aria-label={`People of ${String(r.familyCode ?? "family")}`}>
                            <thead><tr>{linkedColumns.map((c) => <th key={c.key} scope="col" className="eyebrow px-3 py-1.5 text-left">{c.label}</th>)}</tr></thead>
                            <tbody>
                              {r._members.map((m, i) => (
                                <tr key={i} className="border-t border-line">
                                  {linkedColumns.map((c) => <td key={c.key} className="px-3 py-1.5"><Cell v={m[c.key]} type={c.key === "age" ? "int" : "text"} /></td>)}
                                </tr>
                              ))}
                            </tbody>
                          </table>
                        )}
                      </td>
                    </tr>
                  )}
                </Fragment>
              );
            })}
          </tbody>
        </table>
        {!res.items.length && !loading && (
          <EmptyState title="No matching records" body="No record matches these filters. Change or clear the filters and run the report again." />
        )}
      </div>
      <div className="flex flex-wrap items-center justify-between gap-3 border-t border-line px-4 py-2.5 text-sm">
        <span className="text-muted" data-testid="report-range">{res.total ? `Showing ${n(from)}–${n(to)} of ${n(res.total)}` : "0 records"}</span>
        <div className="flex items-center gap-2">
          <label className="flex items-center gap-2 text-muted">
            Rows per page
            <select value={pageSize} onChange={(e) => onPageSize(Number(e.target.value))} className="h-8 rounded-lg border border-line bg-white px-2 text-ink">
              {[25, 50, 100, 200].map((s) => <option key={s} value={s}>{s}</option>)}
            </select>
          </label>
          <button type="button" className="inline-flex size-8 items-center justify-center rounded-lg border border-line disabled:opacity-40" disabled={page <= 1 || loading} onClick={() => onPage(page - 1)} aria-label="Previous page"><ChevronLeft className="size-4" /></button>
          <span className="num min-w-16 text-center">{page} / {pages}</span>
          <button type="button" className="inline-flex size-8 items-center justify-center rounded-lg border border-line disabled:opacity-40" disabled={page >= pages || loading} onClick={() => onPage(page + 1)} aria-label="Next page"><ChevronRight className="size-4" /></button>
        </div>
      </div>
    </div>
  );
}
