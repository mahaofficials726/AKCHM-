"use client";
import { ArrowDown, ArrowUp, ArrowUpDown, ChevronLeft, ChevronRight } from "lucide-react";
import { EmptyState, ErrorState, Skeleton, cx } from "./ui";

export type Column<T> = {
  key: string;
  header: string;
  cell: (row: T) => React.ReactNode;
  sortable?: boolean;
  align?: "left" | "right";
  className?: string;
};

export type Sort = { field: string; dir: "asc" | "desc" };

type Props<T> = {
  label: string;
  columns: Column<T>[];
  rows: T[] | undefined;
  rowKey: (r: T) => string;
  total?: number;
  page?: number;
  pageSize?: number;
  onPage?: (p: number) => void;
  onPageSize?: (s: number) => void;
  sort?: Sort;
  onSort?: (s: Sort) => void;
  loading?: boolean;
  error?: unknown;
  onRetry?: () => void;
  empty?: React.ReactNode;
  onRowClick?: (r: T) => void;
  selectable?: boolean;
  selected?: Set<string>;
  onSelect?: (s: Set<string>) => void;
  maxHeight?: string;
  footerExtra?: React.ReactNode;
};

export function DataTable<T>({
  label, columns, rows, rowKey, total = 0, page = 1, pageSize = 20, onPage, onPageSize, sort, onSort, loading, error, onRetry, empty,
  onRowClick, selectable, selected, onSelect, maxHeight = "calc(100vh - 280px)", footerExtra,
}: Props<T>) {
  const pages = Math.max(1, Math.ceil(total / pageSize));
  const ids = rows?.map(rowKey) ?? [];
  const allOn = selectable && ids.length > 0 && ids.every((i) => selected?.has(i));
  const showSkeleton = loading && !rows?.length;

  return (
    <div className="overflow-hidden rounded-2xl border border-line bg-white">
      <div className="overflow-auto" style={{ maxHeight }}>
        <table className="w-full min-w-max border-separate border-spacing-0 text-sm" aria-label={label} aria-busy={loading || undefined}>
          <thead>
            <tr>
              {selectable && (
                <th className="sticky top-0 z-10 w-10 border-b border-line bg-[#F8FAFD] px-3 py-2.5 text-left">
                  <input
                    type="checkbox"
                    aria-label="Select all rows on this page"
                    className="size-4 accent-navy"
                    checked={!!allOn}
                    onChange={() => {
                      const n = new Set(selected);
                      if (allOn) ids.forEach((i) => n.delete(i));
                      else ids.forEach((i) => n.add(i));
                      onSelect?.(n);
                    }}
                  />
                </th>
              )}
              {columns.map((c) => {
                const active = sort?.field === c.key;
                const ariaSort = active ? (sort!.dir === "asc" ? "ascending" : "descending") : "none";
                return (
                  <th
                    key={c.key}
                    scope="col"
                    aria-sort={c.sortable ? ariaSort : undefined}
                    className={cx("eyebrow sticky top-0 z-10 border-b border-line bg-[#F8FAFD] px-3 py-2.5 whitespace-nowrap", c.align === "right" ? "text-right" : "text-left")}
                  >
                    {c.sortable && onSort ? (
                      <button
                        className="inline-flex items-center gap-1 uppercase transition-colors duration-150 hover:text-ink"
                        onClick={() => onSort({ field: c.key, dir: active && sort!.dir === "asc" ? "desc" : "asc" })}
                      >
                        {c.header}
                        {active ? sort!.dir === "asc" ? <ArrowUp className="size-3.5" /> : <ArrowDown className="size-3.5" /> : <ArrowUpDown className="size-3.5 opacity-40" />}
                      </button>
                    ) : (
                      c.header
                    )}
                  </th>
                );
              })}
            </tr>
          </thead>
          <tbody className={cx("transition-opacity duration-200", loading && rows?.length ? "opacity-60" : "")}>
            {showSkeleton &&
              Array.from({ length: 8 }).map((_, i) => (
                <tr key={i}>
                  {selectable && <td className="border-b border-line px-3 py-3"><Skeleton className="size-4" /></td>}
                  {columns.map((c) => (
                    <td key={c.key} className="border-b border-line px-3 py-3"><Skeleton className="w-24" /></td>
                  ))}
                </tr>
              ))}
            {!loading && !!error && (
              <tr><td colSpan={columns.length + (selectable ? 1 : 0)}><ErrorState error={error} onRetry={onRetry} /></td></tr>
            )}
            {!loading && !error && rows && rows.length === 0 && (
              <tr><td colSpan={columns.length + (selectable ? 1 : 0)}>{empty ?? <EmptyState title="No records match" body="Change the search or clear filters to see more." />}</td></tr>
            )}
            {!error &&
              rows?.map((r) => {
                const id = rowKey(r);
                return (
                  <tr
                    key={id}
                    onClick={onRowClick ? () => onRowClick(r) : undefined}
                    className={cx("group transition-colors duration-150", onRowClick && "cursor-pointer hover:shadow-[inset_3px_0_0_var(--color-royal)]", selected?.has(id) ? "bg-royal/5" : "hover:bg-[#F5F8FE]")}
                  >
                    {selectable && (
                      <td className="border-b border-line px-3 py-2.5" onClick={(e) => e.stopPropagation()}>
                        <input
                          type="checkbox"
                          aria-label="Select row"
                          className="size-4 accent-navy"
                          checked={!!selected?.has(id)}
                          onChange={() => {
                            const n = new Set(selected);
                            if (n.has(id)) n.delete(id);
                            else n.add(id);
                            onSelect?.(n);
                          }}
                        />
                      </td>
                    )}
                    {columns.map((c) => (
                      <td key={c.key} className={cx("border-b border-line px-3 py-2.5 align-middle", c.align === "right" && "num text-right", c.className)}>
                        {c.cell(r)}
                      </td>
                    ))}
                  </tr>
                );
              })}
          </tbody>
        </table>
      </div>
      {onPage && (
        <div className="flex flex-wrap items-center justify-between gap-3 border-t border-line px-4 py-2.5 text-sm text-muted">
          <div className="flex items-center gap-3">
            <span className="num">
              {total === 0 ? "0 records" : `${(page - 1) * pageSize + 1}–${Math.min(total, page * pageSize)} of ${total.toLocaleString("en-IN")}`}
            </span>
            {selectable && selected && selected.size > 0 && <span className="font-semibold text-ink">{selected.size} selected</span>}
            {footerExtra}
          </div>
          <div className="flex items-center gap-2">
            {onPageSize && (
              <label className="flex items-center gap-1.5">
                <span className="hidden sm:inline">Rows</span>
                <select aria-label="Rows per page" className="h-8 rounded-lg border border-line bg-white px-2 text-ink transition-colors duration-150 hover:border-[#C5D0E2]" value={pageSize} onChange={(e) => onPageSize(Number(e.target.value))}>
                  {[20, 50, 100, 200].map((n) => <option key={n} value={n}>{n}</option>)}
                </select>
              </label>
            )}
            <button aria-label="Previous page" disabled={page <= 1} onClick={() => onPage(page - 1)} className="press rounded-lg border border-line p-1.5 text-ink enabled:hover:border-royal/40 enabled:hover:bg-bg disabled:opacity-40"><ChevronLeft className="size-4" /></button>
            <span className="num text-ink">Page {page} of {pages}</span>
            <button aria-label="Next page" disabled={page >= pages} onClick={() => onPage(page + 1)} className="press rounded-lg border border-line p-1.5 text-ink enabled:hover:border-royal/40 enabled:hover:bg-bg disabled:opacity-40"><ChevronRight className="size-4" /></button>
          </div>
        </div>
      )}
    </div>
  );
}
