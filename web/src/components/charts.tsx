"use client";
import { Bar, BarChart, CartesianGrid, Cell, Pie, PieChart, ResponsiveContainer, Tooltip, XAxis, YAxis } from "recharts";
import { EmptyState } from "./ui";

export const SERIES = ["#2864F0", "#7558D8", "#43C6D9", "#101B3A", "#16865A", "#B7791F", "#D23F3F", "#8CA6E8"];

/** `id` is set when the item can be used as a filter (see `onSelect`). */
export type Datum = { label: string; count: number; id?: string | null };

const tip = { contentStyle: { borderRadius: 10, border: "1px solid #E4EAF3", fontSize: 13 }, cursor: { fill: "rgba(40,100,240,0.06)" } };

/** Click handler for chart items that carry an `id`. */
type Select = ((d: Datum) => void) | undefined;
const pick = (onSelect: Select, d: Datum | undefined) => d && d.id && onSelect?.(d);

export function BarList({ data, height = 260, horizontal, ariaLabel, onSelect, emptyText = "Approved people will be counted here." }: { data: Datum[]; height?: number; horizontal?: boolean; ariaLabel: string; onSelect?: (d: Datum) => void; emptyText?: string }) {
  if (!data.length) return <EmptyState title="No data yet" body={emptyText} />;
  const click = onSelect ? (e: { payload?: Datum }) => pick(onSelect, e.payload) : undefined;
  const h = horizontal ? Math.max(height, data.length * 30 + 20) : height;
  return (
    <figure aria-label={ariaLabel}>
      <div style={{ height: h }}>
        <ResponsiveContainer width="100%" height="100%">
          {horizontal ? (
            <BarChart data={data} layout="vertical" margin={{ left: 8, right: 16, top: 4, bottom: 4 }}>
              <CartesianGrid horizontal={false} stroke="#E4EAF3" />
              <XAxis type="number" allowDecimals={false} tick={{ fontSize: 12, fill: "#5f6b80" }} />
              <YAxis type="category" dataKey="label" width={130} tick={{ fontSize: 12, fill: "#17233C" }} />
              <Tooltip {...tip} />
              <Bar dataKey="count" name="People" fill="#2864F0" radius={[0, 4, 4, 0]} barSize={16} onClick={click} cursor={onSelect ? "pointer" : undefined} />
            </BarChart>
          ) : (
            <BarChart data={data} margin={{ left: -12, right: 8, top: 8, bottom: 4 }}>
              <CartesianGrid vertical={false} stroke="#E4EAF3" />
              <XAxis dataKey="label" tick={{ fontSize: 12, fill: "#17233C" }} interval={0} />
              <YAxis allowDecimals={false} tick={{ fontSize: 12, fill: "#5f6b80" }} />
              <Tooltip {...tip} />
              <Bar dataKey="count" name="People" fill="#2864F0" radius={[4, 4, 0, 0]} maxBarSize={44} onClick={click} cursor={onSelect ? "pointer" : undefined} />
            </BarChart>
          )}
        </ResponsiveContainer>
      </div>
      <DataSummary data={data} />
    </figure>
  );
}

export function Donut({ data, ariaLabel, onSelect, emptyText = "Approved people will be counted here." }: { data: Datum[]; ariaLabel: string; onSelect?: (d: Datum) => void; emptyText?: string }) {
  const total = data.reduce((s, d) => s + d.count, 0);
  if (!total) return <EmptyState title="No data yet" body={emptyText} />;
  return (
    <figure aria-label={ariaLabel} className="flex flex-col items-center gap-4 sm:flex-row">
      <div className="relative size-[180px] shrink-0">
        <ResponsiveContainer width="100%" height="100%">
          <PieChart>
            <Pie data={data} dataKey="count" nameKey="label" innerRadius={56} outerRadius={84} paddingAngle={2} stroke="none" onClick={onSelect ? (e: { payload?: Datum }) => pick(onSelect, e.payload) : undefined} cursor={onSelect ? "pointer" : undefined}>
              {data.map((_, i) => <Cell key={i} fill={SERIES[i % SERIES.length]} />)}
            </Pie>
            <Tooltip {...tip} />
          </PieChart>
        </ResponsiveContainer>
        <div className="pointer-events-none absolute inset-0 flex flex-col items-center justify-center">
          <span className="num font-display text-xl font-extrabold">{total.toLocaleString("en-IN")}</span>
          <span className="text-xs text-muted">people</span>
        </div>
      </div>
      <ul className="flex w-full flex-col gap-1.5 text-sm">
        {data.map((d, i) => {
          const row = (
            <>
              <span className="size-2.5 shrink-0 rounded-sm" style={{ background: SERIES[i % SERIES.length] }} aria-hidden />
              <span className="flex-1 truncate text-left">{d.label}</span>
              <span className="num font-semibold">{d.count.toLocaleString("en-IN")}</span>
              <span className="num w-12 text-right text-muted">{Math.round((d.count / total) * 100)}%</span>
            </>
          );
          return (
            <li key={d.label}>
              {onSelect && d.id && d.count > 0 ? (
                <button type="button" onClick={() => onSelect(d)} title={`Show only ${d.label}`} className="-mx-1.5 flex w-[calc(100%+12px)] items-center gap-2 rounded-md px-1.5 py-0.5 hover:bg-royal/[0.06]">{row}</button>
              ) : (
                <div className="flex items-center gap-2 py-0.5">{row}</div>
              )}
            </li>
          );
        })}
      </ul>
    </figure>
  );
}

/** Screen-reader table equivalent for every chart. */
function DataSummary({ data }: { data: Datum[] }) {
  return (
    <table className="sr-only">
      <tbody>
        {data.map((d) => (
          <tr key={d.label}><th scope="row">{d.label}</th><td>{d.count}</td></tr>
        ))}
      </tbody>
    </table>
  );
}
