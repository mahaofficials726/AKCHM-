"use client";
import { useEffect, useMemo, useState } from "react";
import { AlertTriangle, FileSpreadsheet, FileText, Play, Plus, RotateCcw, Trash2, Users, UsersRound } from "lucide-react";
import { ConfirmDialog } from "@/components/overlay";
import { Analytics } from "@/components/reports/analytics";
import { ColumnPicker } from "@/components/reports/column-picker";
import { EMPTY, defaults, fromTemplate, rowError, toBody } from "@/components/reports/config";
import { FilterBuilder } from "@/components/reports/filter-builder";
import { GroupTable, ResultsTable } from "@/components/reports/report-results";
import type { AgeGroup, Config, Entity, Metadata, RunResult, Templates } from "@/components/reports/types";
import { PageHeader, RequirePerm } from "@/components/shell";
import { Button, ErrorState, Skeleton, Tabs, cx, inputCls } from "@/components/ui";
import { api, download, errMsg } from "@/lib/api";
import { useApi } from "@/lib/hooks";

export default function ReportsPage() {
  return (
    <RequirePerm code="reports.read">
      <ReportsScreen />
    </RequirePerm>
  );
}

type Tab = "analytics" | "builder";

/** Reports & analytics (default) and the custom report builder. */
function ReportsScreen() {
  const [tab, setTabState] = useState<Tab>(() => (typeof window !== "undefined" && new URLSearchParams(window.location.search).get("tab") === "builder" ? "builder" : "analytics"));
  const setTab = (t: Tab) => {
    setTabState(t);
    window.history.replaceState(null, "", t === "builder" ? "?tab=builder" : window.location.pathname);
  };
  return (
    <div className="flex flex-col gap-5">
      <PageHeader
        title="Reports & Analytics"
        subtitle={tab === "analytics"
          ? "Registered persons by any registration field: summary, charts, the full list, and Excel, PDF or print downloads."
          : "Build a person or family report in four steps, then export the complete result to Excel or CSV."}
        crumbs={[{ label: "Reports" }]}
      />
      <Tabs label="Report sections" value={tab} onChange={setTab} tabs={[{ value: "analytics", label: "Analytics" }, { value: "builder", label: "Report builder" }]} />
      {tab === "analytics" ? <Analytics /> : <Reports />}
    </div>
  );
}

function Step({ n, title, subtitle, children, action }: { n: number; title: string; subtitle?: string; children: React.ReactNode; action?: React.ReactNode }) {
  return (
    <section aria-labelledby={`step-${n}`} className="rounded-2xl border border-line bg-white">
      <header className="flex flex-wrap items-start gap-3 border-b border-line px-4 py-3.5 sm:px-5">
        <span aria-hidden className="flex size-8 shrink-0 items-center justify-center rounded-full bg-navy font-display text-sm font-extrabold text-white">{n}</span>
        <div className="min-w-0 flex-1">
          <h2 id={`step-${n}`} className="font-display text-[16px] font-bold text-navy">{n}. {title}</h2>
          {subtitle && <p className="mt-0.5 text-[13px] text-muted">{subtitle}</p>}
        </div>
        {action}
      </header>
      <div className="p-4 sm:p-5">{children}</div>
    </section>
  );
}

const Placeholder = ({ children }: { children: React.ReactNode }) => <p className="rounded-xl border border-dashed border-line px-4 py-6 text-center text-sm text-muted">{children}</p>;

function Reports() {
  const metaQ = useApi<Metadata>("/reports/metadata");
  const tplQ = useApi<Templates>("/reports/templates");
  const meta = metaQ.data;
  const [cfg, setCfg] = useState<Config>(EMPTY);
  const [ran, setRan] = useState<{ body: NonNullable<ReturnType<typeof toBody>>; key: string } | null>(null);
  const [res, setRes] = useState<RunResult | null>(null);
  const [err, setErr] = useState<unknown>(null);
  const [loading, setLoading] = useState(false);
  const [page, setPage] = useState(1);
  const [pageSize, setPageSize] = useState(50);
  const [showErrors, setShowErrors] = useState(false);
  const [confirmReset, setConfirmReset] = useState(false);
  const [variant, setVariant] = useState("summary");
  const [exporting, setExporting] = useState<"xlsx" | "csv" | null>(null);
  const [exportMsg, setExportMsg] = useState<{ ok: boolean; text: string } | null>(null);

  const body = meta ? toBody(cfg, meta) : null;
  const key = JSON.stringify(body);
  const outdated = !!ran && !!res && key !== ran.key;

  useEffect(() => {
    if (!ran) return;
    let live = true;
    setLoading(true);
    setErr(null);
    api<RunResult>("/reports/run", { body: { ...ran.body, page, pageSize } })
      .then((r) => live && setRes(r))
      .catch((e) => live && setErr(e))
      .finally(() => live && setLoading(false));
    return () => { live = false; };
  }, [ran, page, pageSize]);

  const update = (p: Partial<Config>) => setCfg((c) => ({ ...c, ...p }));
  const chooseEntity = (e: Entity) => {
    if (!meta || cfg.entity === e) return;
    setCfg(defaults(meta, e));
    setShowErrors(false);
  };
  const run = () => {
    if (!body) { setShowErrors(true); return; }
    setShowErrors(false);
    setExportMsg(null);
    setPage(1);
    setRan({ body, key });
  };
  const resetAll = () => {
    setCfg(EMPTY);
    setRan(null);
    setRes(null);
    setErr(null);
    setPage(1);
    setShowErrors(false);
    setExportMsg(null);
    setVariant("summary");
  };
  const doExport = async (fmt: "xlsx" | "csv") => {
    if (!ran) return;
    setExporting(fmt);
    setExportMsg(null);
    try {
      const name = await download(`/reports/export/${fmt}`, { body: { ...ran.body, ...(ran.body.entity === "families" ? { variant } : {}) }, fallbackName: `report.${fmt}` });
      setExportMsg({ ok: true, text: `Downloaded ${name} — all ${res?.total.toLocaleString("en-IN") ?? ""} matching ${ran.body.entity === "families" ? "families" : "records"}.` });
    } catch (e) {
      setExportMsg({ ok: false, text: `Export failed: ${errMsg(e)}` });
    } finally {
      setExporting(null);
    }
  };

  if (metaQ.error) return <div className="rounded-2xl border border-line bg-white"><ErrorState error={metaQ.error} onRetry={metaQ.reload} /></div>;
  if (!meta) return <div className="flex flex-col gap-4"><Skeleton className="h-10 w-48" /><Skeleton className="h-40 w-full" /><Skeleton className="h-64 w-full" /></div>;

  const P = meta.permissions;
  const em = cfg.entity === "families" ? meta.family : meta.member;
  const configured = !!cfg.entity;
  const badRows = cfg.entity ? cfg.rows.filter((r) => rowError(r, meta, cfg.entity!)).length : 0;
  const blockMsg = !cfg.entity ? "Choose a report type." : !cfg.columns.length ? "Select at least one column." : badRows ? `Complete or remove ${badRows === 1 ? "the highlighted filter" : `the ${badRows} highlighted filters`}.` : null;

  return (
    <div className="flex flex-col gap-5">
      <Step n={1} title="Select report type" subtitle="Person Report lists individual people. Family Report lists families with their linked people. Or start from a ready-made template.">
        <div className="flex flex-col gap-4">
          <div role="radiogroup" aria-label="Report type" className="grid grid-cols-1 gap-3 sm:grid-cols-2">
            {([
              ["members", "Person Report", "One row per person, any of the 34 registration fields.", Users, true],
              ["families", "Family Report", "One row per family; expand a row to see its people.", UsersRound, P.families],
            ] as const).map(([k, title, text, Icon, allowed]) => (
              <button
                key={k} type="button" role="radio" aria-checked={cfg.entity === k} disabled={!allowed} onClick={() => chooseEntity(k)}
                className={cx("flex items-start gap-3 rounded-xl border-2 p-4 text-left transition-colors disabled:cursor-not-allowed disabled:opacity-50", cfg.entity === k ? "border-navy bg-navy/[0.04]" : "border-line hover:border-navy/40")}
              >
                <span className={cx("flex size-10 shrink-0 items-center justify-center rounded-full", cfg.entity === k ? "bg-navy text-white" : "bg-royal/10 text-royal")}><Icon className="size-5" aria-hidden /></span>
                <span className="min-w-0">
                  <span className="block font-display text-[15px] font-bold text-navy">{title}</span>
                  <span className="block text-[13px] text-muted">{allowed ? text : "Needs the Family Management: Read permission."}</span>
                </span>
              </button>
            ))}
          </div>
          <div className="max-w-xl">
            <label htmlFor="tpl" className="text-[13px] font-semibold text-ink">Template (optional)</label>
            <select
              id="tpl" className={cx(inputCls(), "mt-1.5 pr-8")} value={cfg.template ?? ""}
              onChange={(e) => {
                const t = tplQ.data?.categories.flatMap((c) => c.templates).find((x) => x.key === e.target.value);
                if (t) { setCfg(fromTemplate(meta, t)); setShowErrors(false); }
              }}
            >
              <option value="">{tplQ.data ? "Choose a template…" : "Loading templates…"}</option>
              {tplQ.data?.categories.map((c) => (
                <optgroup key={c.key} label={c.label}>
                  {c.templates.map((t) => <option key={t.key} value={t.key} disabled={t.entity === "families" && !P.families}>{t.label}{t.entity === "families" ? " (family report)" : ""}</option>)}
                </optgroup>
              ))}
            </select>
            <p className="mt-1 text-xs text-muted">A template fills in the type, columns, filters, sorting and grouping. You can change any of them before running.</p>
          </div>
        </div>
      </Step>

      <Step n={2} title="Select columns" subtitle={cfg.entity === "families" ? "Family-level columns. Linked people appear when you expand a row and in the person exports." : "Choose the fields to show, in the order you want them."}>
        {!cfg.entity ? <Placeholder>Choose a report type first.</Placeholder> : (
          <ColumnPicker categories={em.categories} value={cfg.columns} onChange={(columns) => update({ columns })} />
        )}
        {showErrors && cfg.entity && !cfg.columns.length && <p role="alert" className="mt-3 text-sm font-medium text-danger">Select at least one column.</p>}
      </Step>

      <Step n={3} title="Apply filters" subtitle={cfg.entity === "families" ? "Family filters apply to the family; person filters find families with at least one matching person (each family is listed once)." : "Each filter has a field, a condition and a value."}>
        {!cfg.entity ? <Placeholder>Choose a report type first.</Placeholder> : (
          <FilterBuilder meta={meta} entity={cfg.entity} rows={cfg.rows} combinator={cfg.combinator} onRows={(rows) => update({ rows })} onCombinator={(combinator) => update({ combinator })} showErrors={showErrors} />
        )}
      </Step>

      <Step n={4} title="Generate report" subtitle="Choose sorting and grouping, then run the report.">
        {!cfg.entity ? <Placeholder>Choose a report type first.</Placeholder> : (
          <SortGroup meta={meta} cfg={cfg} update={update} />
        )}
        <div className="mt-5 flex flex-wrap items-center gap-3 border-t border-line pt-4">
          <Button variant="primary" icon={<Play className="size-4" />} onClick={run} disabled={!P.run || !configured} loading={loading && !res}>Run report</Button>
          <Button variant="danger-outline" icon={<RotateCcw className="size-4" />} onClick={() => (configured || ran ? setConfirmReset(true) : resetAll())}>Reset all</Button>
          {!P.run && <span className="text-sm text-muted">Your role can view reports but not run them (Reports: Create).</span>}
          {showErrors && blockMsg && <span role="alert" className="text-sm font-medium text-danger">{blockMsg}</span>}
        </div>
      </Step>

      {ran && (
        <section aria-label="Report results" className="flex flex-col gap-4">
          {outdated && (
            <div role="status" data-testid="outdated" className="flex flex-wrap items-center gap-3 rounded-xl border border-warning/40 bg-warning/10 px-4 py-3 text-sm text-warning">
              <AlertTriangle className="size-4 shrink-0" aria-hidden />
              <span className="flex-1 font-medium">The configuration has changed since this report was run. These results are out of date.</span>
              <Button size="sm" variant="primary" icon={<Play className="size-4" />} onClick={run}>Run again</Button>
            </div>
          )}
          {res && <Applied res={res} />}
          {res && P.export && (
            <div className="flex flex-wrap items-center gap-3 rounded-2xl border border-line bg-white px-4 py-3">
              <span className="text-sm font-semibold text-navy">Export all {res.total.toLocaleString("en-IN")} {res.entity === "families" ? "families" : "records"}</span>
              {res.entity === "families" && (
                <label className="flex items-center gap-2 text-sm">
                  <span className="sr-only">Family export</span>
                  <select aria-label="Family export" value={variant} onChange={(e) => setVariant(e.target.value)} className={cx(inputCls(), "h-9 w-auto pr-8")}>
                    {meta.family.exportVariants.map((v) => <option key={v.key} value={v.key}>{v.label}</option>)}
                  </select>
                </label>
              )}
              <div className="flex flex-wrap gap-2">
                <Button icon={<FileSpreadsheet className="size-4" />} onClick={() => doExport("xlsx")} loading={exporting === "xlsx"} disabled={!!exporting || outdated || loading}>Export Excel (.xlsx)</Button>
                <Button icon={<FileText className="size-4" />} onClick={() => doExport("csv")} loading={exporting === "csv"} disabled={!!exporting || outdated || loading}>Export CSV (.csv)</Button>
              </div>
              <span role="status" className={cx("min-w-0 flex-1 text-sm", exportMsg?.ok === false ? "text-danger" : "text-success")}>
                {exporting ? `Preparing ${exporting === "xlsx" ? "Excel" : "CSV"} file…` : outdated ? <span className="text-muted">Run the report again to export the new configuration.</span> : exportMsg?.text}
              </span>
            </div>
          )}
          {res && <GroupTable res={res} />}
          <ResultsTable
            res={res} loading={loading} error={err} onRetry={() => ran && setRan({ ...ran })}
            page={page} pageSize={pageSize} onPage={setPage} onPageSize={(s) => { setPageSize(s); setPage(1); }}
            linkedColumns={meta.family.linkedMemberColumns}
          />
        </section>
      )}

      <ConfirmDialog
        open={confirmReset} onClose={() => setConfirmReset(false)} title="Reset the whole report?"
        body="This clears the report type, columns, filters, sorting, grouping and results."
        confirmLabel="Reset all" danger onConfirm={() => resetAll()}
      />
    </div>
  );
}

function SortGroup({ meta, cfg, update }: { meta: Metadata; cfg: Config; update: (p: Partial<Config>) => void }) {
  const em = cfg.entity === "families" ? meta.family : meta.member;
  const sorts = em.sorts;
  const dims = em.groupBy;
  const sel = (id: string, label: string, value: string, onChange: (v: string) => void, children: React.ReactNode) => (
    <div className="flex min-w-0 flex-col gap-1.5">
      <label htmlFor={id} className="text-[13px] font-semibold">{label}</label>
      <select id={id} value={value} onChange={(e) => onChange(e.target.value)} className={cx(inputCls(), "pr-8")}>{children}</select>
    </div>
  );
  const dimOptions = (exclude: string[]) => (
    <>
      {dims.filter((d) => d.primary && !exclude.includes(d.key)).map((d) => <option key={d.key} value={d.key}>{d.label}</option>)}
      {dims.some((d) => !d.primary) && (
        <optgroup label="More groupings">
          {dims.filter((d) => !d.primary && !exclude.includes(d.key)).map((d) => <option key={d.key} value={d.key}>{d.label}</option>)}
        </optgroup>
      )}
    </>
  );
  const setGroup = (i: number, v: string) => {
    const g = cfg.groupBy.slice(0, i);
    if (v) g.push(v);
    update({ groupBy: g });
  };
  const sort = cfg.sort ?? em.defaultSort;
  return (
    <div className="flex flex-col gap-4">
      <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 xl:grid-cols-4">
        {sel("sort-field", "Sort by", sort.field, (v) => update({ sort: { ...sort, field: v } }), <>
          {sorts.filter((s) => s.primary).map((s) => <option key={s.key} value={s.key}>{s.label}</option>)}
          {sorts.some((s) => !s.primary) && <optgroup label="More">{sorts.filter((s) => !s.primary).map((s) => <option key={s.key} value={s.key}>{s.label}</option>)}</optgroup>}
        </>)}
        {sel("sort-dir", "Order", sort.dir, (v) => update({ sort: { ...sort, dir: v as "asc" | "desc" } }), <>
          <option value="asc">Ascending (A→Z, 1→9)</option>
          <option value="desc">Descending (Z→A, 9→1)</option>
        </>)}
        {sel("group-1", "Group by", cfg.groupBy[0] ?? "", (v) => setGroup(0, v), <><option value="">No grouping</option>{dimOptions([])}</>)}
        {cfg.groupBy[0] ? sel("group-2", "Then group by", cfg.groupBy[1] ?? "", (v) => setGroup(1, v), <><option value="">No second level</option>{dimOptions([cfg.groupBy[0]])}</>) : <div className="hidden xl:block" />}
      </div>
      {cfg.groupBy.includes("ageGroup") && <AgeGroups value={cfg.ageGroups} defaults={meta.defaultAgeGroups} onChange={(ageGroups) => update({ ageGroups })} />}
    </div>
  );
}

function AgeGroups({ value, defaults: def, onChange }: { value: AgeGroup[]; defaults: AgeGroup[]; onChange: (g: AgeGroup[]) => void }) {
  const set = (i: number, p: Partial<AgeGroup>) => onChange(value.map((g, j) => (j === i ? { ...g, ...p } : g)));
  const num = (s: string) => (s === "" ? null : Math.max(0, Math.min(150, Math.floor(Number(s)))));
  const problem = useMemo(() => {
    const s = [...value].sort((a, b) => a.from - b.from);
    for (let i = 0; i < s.length; i++) {
      if (s[i].to !== null && s[i].to! < s[i].from) return `Group ${i + 1}: "to" is below "from".`;
      if (i && (s[i - 1].to === null || s[i - 1].to! >= s[i].from)) return "Age groups overlap.";
    }
    return null;
  }, [value]);
  return (
    <fieldset className="rounded-xl border border-line p-3">
      <legend className="px-1 text-[13px] font-semibold">Age groups (years)</legend>
      <ul className="flex flex-wrap gap-2">
        {value.map((g, i) => (
          <li key={i} className="flex items-center gap-1 rounded-lg bg-bg px-2 py-1 text-sm">
            <input aria-label={`Age group ${i + 1} from`} type="number" min={0} max={150} value={g.from} onChange={(e) => set(i, { from: num(e.target.value) ?? 0 })} className="h-8 w-16 rounded-md border border-line bg-white px-2" />
            <span className="text-muted">to</span>
            <input aria-label={`Age group ${i + 1} to`} type="number" min={0} max={150} value={g.to ?? ""} placeholder="no limit" onChange={(e) => set(i, { to: num(e.target.value) })} className="h-8 w-20 rounded-md border border-line bg-white px-2" />
            <button type="button" aria-label={`Remove age group ${i + 1}`} onClick={() => onChange(value.filter((_, j) => j !== i))} className="rounded p-1 text-muted hover:text-danger"><Trash2 className="size-3.5" /></button>
          </li>
        ))}
      </ul>
      <div className="mt-2 flex flex-wrap items-center gap-2">
        <Button size="sm" variant="text" icon={<Plus className="size-4" />} onClick={() => { const last = value[value.length - 1]; const from = last ? (last.to ?? last.from) + 1 : 0; onChange([...value, { from, to: null }]); }}>Add age group</Button>
        <Button size="sm" variant="text" onClick={() => onChange(def.map((g) => ({ ...g })))}>Use default groups</Button>
        {problem && <span role="alert" className="text-xs font-medium text-danger">{problem}</span>}
      </div>
    </fieldset>
  );
}

function Applied({ res }: { res: RunResult }) {
  const a = res.applied;
  const items: [string, React.ReactNode][] = [
    ["Report type", res.entity === "families" ? "Family Report" : "Person Report"],
    ["Filters", a.conditions.length ? (
      <ul className="flex flex-wrap gap-1.5">
        {a.conditions.map((c, i) => (
          <li key={i} className="rounded-full bg-royal/10 px-2.5 py-0.5 text-[13px] text-navy">
            {i > 0 && <span className="mr-1 font-bold">{a.combinator}</span>}{c.fieldLabel} {c.opLabel} {c.values.join(c.op === "between" ? " and " : ", ")}
          </li>
        ))}
      </ul>
    ) : "None"],
    ...(a.memberStatusDefault ? [["Registration status", a.memberStatusDefault] as [string, string]] : []),
    ["Grouping", a.groupBy.length ? `${a.groupBy.join(" → ")}${a.ageGroups ? ` (${a.ageGroups.join(", ")})` : ""}` : "None"],
    ["Sorted by", `${a.sort.label}, ${a.sort.dir === "asc" ? "ascending" : "descending"}`],
  ];
  return (
    <div className="flex flex-col gap-3 rounded-2xl border border-line bg-white p-4 sm:flex-row sm:items-start sm:justify-between">
      <dl className="grid min-w-0 flex-1 grid-cols-1 gap-x-6 gap-y-2 text-sm md:grid-cols-[max-content_1fr]">
        {items.map(([k, v]) => (
          <div key={k} className="contents">
            <dt className="font-semibold text-muted">{k}</dt>
            <dd className="min-w-0">{v}</dd>
          </div>
        ))}
      </dl>
      <div className="shrink-0 rounded-xl bg-navy px-4 py-3 text-white">
        <p className="text-[11px] font-bold tracking-wider uppercase opacity-80">Total matching</p>
        <p className="num font-display text-2xl font-extrabold" data-testid="report-total">{res.total.toLocaleString("en-IN")}</p>
        <p className="text-xs opacity-80">{res.entity === "families" ? `families · ${(res.memberTotal ?? 0).toLocaleString("en-IN")} people` : "people"}</p>
      </div>
    </div>
  );
}

