"use client";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { useState } from "react";
import { Crown, Eye, FileSpreadsheet, FileText, Heart, House, Printer, Sheet, UserRound, Users } from "lucide-react";
import { BarList, Donut, type Datum } from "@/components/charts";
import { DataTable } from "@/components/data-table";
import { FilterBar, MemberFilterFields, useListState, type Filters } from "@/components/filters";
import { useToast } from "@/components/overlay";
import { Button, Card, ErrorState, IdBadge, Skeleton, StatusBadge, cx, inputCls } from "@/components/ui";
import { download, errMsg, openPdf } from "@/lib/api";
import { useAuth } from "@/lib/auth";
import { useApi, useDebounced, useOptions } from "@/lib/hooks";
import type { Paged } from "@/lib/types";

/* ---------------- API shapes (GET /reports/analytics/*) ---------------- */

type Item = { id: string | null; code?: string | null; label: string; count: number };
type TalukItem = Item & { district: string | null; districtId: string | null };
type AgeItem = Item & { ageMin: number; ageMax: number | null };
type Summary = {
  totals: { persons: number; familyHeads: number; families: number };
  byGender: Item[]; byCaste: Item[]; byEducation: Item[]; byOccupation: Item[]; byMaritalStatus: Item[];
  byDistrict: Item[]; byTaluk: TalukItem[]; byAgeBand: AgeItem[];
};
type PersonRow = {
  id: string; serialNo: number; memberCode: string | null; applicationNo: string; fullName: string; fatherOrHusbandName: string; mobile: string | null;
  gender: string | null; caste: string | null; age: number; nativeDistrict: string | null; nativeTaluk: string | null; presentDistrict: string | null; presentTaluk: string | null;
  education: string | null; occupation: string | null; maritalStatus: string | null; familyCode: string | null; isHead: boolean; status: string;
};

/* ---------------- Choices ---------------- */

const STATUSES = [
  { value: "", label: "Approved (registered)" },
  { value: "PENDING", label: "Pending approval" },
  { value: "CORRECTION_REQUESTED", label: "Correction requested" },
  { value: "REJECTED", label: "Rejected" },
  { value: "ALL_SUBMITTED", label: "All submitted registrations" },
];

const REPORTS = [
  { value: "none", label: "Complete registered persons report" },
  { value: "district", label: "District-wise report" },
  { value: "taluk", label: "Taluk-wise report" },
  { value: "caste", label: "Caste-wise report" },
  { value: "occupation", label: "Occupation-wise report" },
  { value: "education", label: "Qualification-wise report" },
  { value: "gender", label: "Gender-wise report" },
  { value: "marital", label: "Marital status-wise report" },
];

const CHIP_LABELS: Record<string, string> = {
  districtId: "Present district", talukId: "Present taluk", gramPanchayatId: "Present GP", villageId: "Present village",
  nativeDistrictId: "Native district", nativeTalukId: "Native taluk", nativeGramPanchayatId: "Native GP", nativeVillageId: "Native village",
  genderId: "Gender", casteId: "Caste", educationId: "Qualification", occupationId: "Occupation", maritalStatusId: "Marital status",
  ageMin: "Age from", ageMax: "Age to", dobFrom: "Born from", dobTo: "Born to", status: "Registration status",
};

const pct = (n: number, of: number) => (of ? Math.round((n / of) * 100) : 0);
const place = (taluk: string | null, district: string | null) => [taluk, district].filter(Boolean).join(", ") || "—";
const toData = (items: Item[] = []): Datum[] => items.map((i) => ({ id: i.id, label: i.label, count: i.count }));

/**
 * Reports & analytics: one set of filters drives the summary cards, charts,
 * the detailed table and every download, so all of them describe the same
 * registered persons. Aadhaar is never shown here.
 */
export function Analytics() {
  const router = useRouter();
  const { can } = useAuth();
  const toast = useToast();
  const ls = useListState({ sort: "serialNo", dir: "asc", pageSize: 50 });
  const q = useDebounced(ls.q);
  const filters = { ...ls.filters, q };
  const summary = useApi<Summary>("/reports/analytics/summary", filters);
  const persons = useApi<Paged<PersonRow>>("/reports/analytics/persons", { ...filters, page: ls.page, pageSize: ls.pageSize, sort: ls.sort, dir: ls.dir });
  const [report, setReport] = useState("none");
  const options = useOptions();
  const [placeNames, setPlaceNames] = useState<Record<string, string>>({});
  const [busy, setBusy] = useState<string | null>(null);

  const s = summary.data;
  const t = s?.totals;
  // Remember district/taluk names seen in the charts so filter chips can show them.
  const seen = [...(s?.byDistrict ?? []), ...(s?.byTaluk ?? [])].filter((x) => x.id && !placeNames[x.id]);
  if (seen.length) setPlaceNames((p) => ({ ...p, ...Object.fromEntries(seen.map((x) => [x.id!, x.label])) }));
  /** Filter chip text: option and place names instead of ids. */
  const chipValue = (key: string, value: string) => {
    const ids = value.split(",");
    const all = options ? Object.values(options).flat() : [];
    const names = ids.map((id) => all.find((o) => o.id === id)?.label ?? placeNames[id]);
    if (names.some((n) => !n)) return undefined;
    return names.length > 2 ? `${names.slice(0, 2).join(", ")} +${names.length - 2}` : names.join(", ");
  };
  const total = t?.persons ?? 0;
  const count = (list: Item[] | undefined, code: string) => list?.find((x) => x.code === code)?.count ?? 0;

  /** Adds one filter (from a card or chart) on top of the current ones. */
  const narrow = (patch: Filters) => ls.setFilters({ ...ls.filters, ...patch });
  const exportQuery = (format: string, extra: Record<string, string> = {}) => ({ ...filters, sort: ls.sort, dir: ls.dir, format, breakdown: report, ...extra });
  const reportLabel = REPORTS.find((r) => r.value === report)!.label;

  const run = async (key: string, fn: () => Promise<unknown>, done?: string) => {
    setBusy(key);
    try {
      const name = await fn();
      toast(done ?? (typeof name === "string" ? `Downloaded ${name}` : "Ready"));
    } catch (e) {
      toast(errMsg(e), "error");
    } finally {
      setBusy(null);
    }
  };

  if (!can("reports.create")) {
    return <Card><p className="py-6 text-center text-sm text-muted">Your role can open Reports but not run them. Ask an administrator for the Reports: Create permission.</p></Card>;
  }

  return (
    <div className="flex flex-col gap-5">
      {/* Filters */}
      <section aria-label="Report filters" className="flex flex-col gap-3 rounded-2xl border border-line bg-white p-4 sm:p-5">
        <div className="flex flex-wrap items-end justify-between gap-3">
          <div>
            <h2 className="font-display text-[16px] font-bold text-navy">Filter registered persons</h2>
            <p className="text-[13px] text-muted">Combine any registration fields. Cards, charts, the table and downloads all update together.</p>
          </div>
          <label className="flex min-w-[230px] flex-col gap-1.5">
            <span className="text-[13px] font-semibold">Registration status</span>
            <select aria-label="Registration status" value={ls.filters.status ?? ""} onChange={(e) => ls.setFilters({ ...ls.filters, status: e.target.value })} className={cx(inputCls(), "pr-8")}>
              {STATUSES.map((o) => <option key={o.value} value={o.value}>{o.label}</option>)}
            </select>
          </label>
        </div>
        <FilterBar
          q={ls.q}
          onQ={ls.setQ}
          placeholder="Search name, father's/husband's name, mobile, Person ID or Family ID"
          filters={ls.filters}
          onFilters={ls.setFilters}
          ignore={["status"]}
          chipLabels={CHIP_LABELS}
          chipValue={chipValue}
          panel={(d, set) => <MemberFilterFields f={d} set={set} groups={["identity", "personal", "location", "property"]} />}
        />
      </section>

      {summary.error && !s ? (
        <Card><ErrorState error={summary.error} onRetry={summary.reload} /></Card>
      ) : (
        <div className={cx("flex flex-col gap-5 transition-opacity", summary.loading && s && "opacity-60")} aria-busy={summary.loading || undefined}>
          {/* Summary cards */}
          <div className="grid grid-cols-1 gap-3 sm:grid-cols-3">
            <HeroCard icon={<Users className="size-5" />} label="Registered persons" value={t?.persons} note="Matching the filters" />
            <HeroCard icon={<House className="size-5" />} label="Families" value={t?.families} note={t ? `${t.families ? (t.persons / t.families).toFixed(1) : "0"} persons per family` : undefined} />
            <HeroCard icon={<Crown className="size-5" />} label="Family heads" value={t?.familyHeads} note={t ? `${pct(t.familyHeads, t.persons)}% of persons` : undefined} />
          </div>
          <div className="grid grid-cols-2 gap-3 md:grid-cols-5 [&>*:last-child]:col-span-2 md:[&>*:last-child]:col-span-1">
            {([
              ["Male", count(s?.byGender, "MALE"), "MALE", s?.byGender, "genderId"],
              ["Female", count(s?.byGender, "FEMALE"), "FEMALE", s?.byGender, "genderId"],
              ["Other", count(s?.byGender, "OTHER"), "OTHER", s?.byGender, "genderId"],
              ["Married", count(s?.byMaritalStatus, "MARRIED"), "MARRIED", s?.byMaritalStatus, "maritalStatusId"],
              ["Unmarried", count(s?.byMaritalStatus, "UNMARRIED"), "UNMARRIED", s?.byMaritalStatus, "maritalStatusId"],
            ] as const).map(([label, n, code, list, key]) => {
              const id = list?.find((x) => x.code === code)?.id;
              return (
                <StatCard
                  key={label} label={label} value={s ? n : undefined} share={pct(n, total)}
                  icon={key === "genderId" ? <UserRound className="size-4" /> : <Heart className="size-4" />}
                  onClick={id && n ? () => narrow({ [key]: id }) : undefined}
                />
              );
            })}
          </div>

          {/* Charts */}
          <div className="grid grid-cols-1 gap-5 xl:grid-cols-2">
            <ChartCard title="District-wise (present residence)" loading={!s} more={(s?.byDistrict.length ?? 0) - 12}>
              <BarList horizontal ariaLabel="District-wise persons" emptyText="No persons match these filters." data={toData(s?.byDistrict).slice(0, 12)} onSelect={(d) => narrow({ districtId: d.id!, talukId: "", gramPanchayatId: "", villageId: "" })} />
            </ChartCard>
            <ChartCard title="Taluk-wise (present residence)" loading={!s} more={(s?.byTaluk.length ?? 0) - 12}>
              <BarList
                horizontal ariaLabel="Taluk-wise persons" emptyText="No persons match these filters."
                data={(s?.byTaluk ?? []).slice(0, 12).map((x) => ({ id: x.id, label: x.district ? `${x.label} (${x.district})` : x.label, count: x.count }))}
                onSelect={(d) => { const tk = s?.byTaluk.find((x) => x.id === d.id); narrow({ districtId: tk?.districtId ?? "", talukId: d.id!, gramPanchayatId: "", villageId: "" }); }}
              />
            </ChartCard>
            <ChartCard title="Gender" loading={!s}><Donut ariaLabel="Gender" emptyText="No persons match these filters." data={toData(s?.byGender)} onSelect={(d) => narrow({ genderId: d.id! })} /></ChartCard>
            <ChartCard title="Caste" loading={!s}><Donut ariaLabel="Caste" emptyText="No persons match these filters." data={toData(s?.byCaste)} onSelect={(d) => narrow({ casteId: d.id! })} /></ChartCard>
            <ChartCard title="Qualification" loading={!s}><BarList horizontal ariaLabel="Qualification" emptyText="No persons match these filters." data={toData(s?.byEducation)} onSelect={(d) => narrow({ educationId: d.id! })} /></ChartCard>
            <ChartCard title="Occupation" loading={!s}><BarList horizontal ariaLabel="Occupation" emptyText="No persons match these filters." data={toData(s?.byOccupation)} onSelect={(d) => narrow({ occupationId: d.id! })} /></ChartCard>
            <ChartCard title="Marital status" loading={!s}><Donut ariaLabel="Marital status" emptyText="No persons match these filters." data={toData(s?.byMaritalStatus)} onSelect={(d) => narrow({ maritalStatusId: d.id! })} /></ChartCard>
            <ChartCard title="Age groups" loading={!s}>
              <BarList
                ariaLabel="Age groups" emptyText="No persons match these filters."
                data={toData(s?.byAgeBand)}
                onSelect={(d) => { const b = s?.byAgeBand.find((x) => x.id === d.id); if (b) narrow({ ageMin: String(b.ageMin), ageMax: b.ageMax === null ? "" : String(b.ageMax) }); }}
              />
            </ChartCard>
          </div>
          <p className="-mt-2 text-xs text-muted">Tip: click a bar, a legend row or a card to narrow the report to it.</p>
        </div>
      )}

      {/* Downloads */}
      {can("reports.export") && (
        <section aria-label="Download report" className="flex flex-col gap-3 rounded-2xl border border-line bg-white p-4 sm:flex-row sm:items-end sm:p-5">
          <label className="flex min-w-0 flex-1 flex-col gap-1.5">
            <span className="text-[13px] font-semibold">Report</span>
            <select aria-label="Report to download" value={report} onChange={(e) => setReport(e.target.value)} className={cx(inputCls(), "pr-8")}>
              {REPORTS.map((r) => <option key={r.value} value={r.value}>{r.label}</option>)}
            </select>
            <span className="text-xs text-muted">
              Includes all {t ? t.persons.toLocaleString("en-IN") : "…"} matching persons, not just this page{report !== "none" ? ", grouped with totals" : ""}. Aadhaar numbers are never included.
            </span>
          </label>
          <div className="flex flex-wrap gap-2">
            <Button icon={<FileSpreadsheet className="size-4" />} loading={busy === "xlsx"} disabled={!!busy || !total} onClick={() => run("xlsx", () => download("/reports/analytics/export", { query: exportQuery("xlsx"), fallbackName: "report.xlsx" }))}>Excel</Button>
            <Button icon={<FileText className="size-4" />} loading={busy === "pdf"} disabled={!!busy || !total} onClick={() => run("pdf", () => download("/reports/analytics/export", { query: exportQuery("pdf"), fallbackName: "report.pdf" }))}>PDF</Button>
            <Button icon={<Sheet className="size-4" />} loading={busy === "csv"} disabled={!!busy || !total} onClick={() => run("csv", () => download("/reports/analytics/export", { query: exportQuery("csv"), fallbackName: "report.csv" }))}>CSV</Button>
            <Button variant="primary" icon={<Printer className="size-4" />} loading={busy === "print"} disabled={!!busy || !total} onClick={() => run("print", () => openPdf("/reports/analytics/export", exportQuery("pdf", { inline: "true" })), `${reportLabel} opened for printing`)}>Print</Button>
          </div>
        </section>
      )}

      {/* Detailed persons report */}
      <section aria-label="Detailed persons report" className="flex flex-col gap-3">
        <div className="flex flex-wrap items-baseline justify-between gap-2">
          <h2 className="font-display text-[17px] font-bold">Detailed persons report</h2>
          <span className="text-sm text-muted" data-testid="analytics-total">
            {persons.data ? `${persons.data.total.toLocaleString("en-IN")} matching ${persons.data.total === 1 ? "person" : "persons"}` : "Loading…"}
          </span>
        </div>
        <DataTable
          label="Matching persons"
          rowKey={(r) => r.id}
          rows={persons.data?.items}
          total={persons.data?.total}
          page={ls.page}
          pageSize={ls.pageSize}
          onPage={ls.setPage}
          onPageSize={ls.setPageSize}
          sort={{ field: ls.sort, dir: ls.dir }}
          onSort={(x) => ls.setSort(x.field, x.dir)}
          loading={persons.loading}
          error={persons.error}
          onRetry={persons.reload}
          onRowClick={can("members.read") ? (r) => router.push(`/members/${r.id}`) : undefined}
          columns={[
            { key: "serialNo", header: "Sl no.", sortable: true, align: "right", cell: (r) => r.serialNo },
            {
              key: "fullName", header: "Name", sortable: true,
              cell: (r) => (
                <span className="flex items-center gap-1.5">
                  <span className="font-semibold text-ink">{r.fullName}</span>
                  {r.isHead && <span title="Head of family" className="rounded-full bg-royal/10 px-1.5 text-[11px] font-semibold text-royal">Head</span>}
                </span>
              ),
            },
            { key: "father", header: "Father / husband", cell: (r) => r.fatherOrHusbandName },
            { key: "mobile", header: "Mobile", cell: (r) => <span className="num">{r.mobile ?? "—"}</span> },
            { key: "gender", header: "Gender", cell: (r) => r.gender ?? "—" },
            { key: "caste", header: "Caste", cell: (r) => r.caste ?? "—" },
            { key: "age", header: "Age", sortable: true, align: "right", cell: (r) => r.age },
            { key: "native", header: "Native taluk, district", cell: (r) => place(r.nativeTaluk, r.nativeDistrict) },
            { key: "present", header: "Present taluk, district", cell: (r) => place(r.presentTaluk, r.presentDistrict) },
            { key: "education", header: "Qualification", cell: (r) => r.education ?? "—" },
            { key: "occupation", header: "Occupation", cell: (r) => r.occupation ?? "—" },
            { key: "marital", header: "Marital status", cell: (r) => r.maritalStatus ?? "—" },
            { key: "family", header: "Family ID", cell: (r) => <IdBadge value={r.familyCode} placeholder="Pending" /> },
            ...(ls.filters.status ? [{ key: "status", header: "Status", cell: (r: PersonRow) => <StatusBadge status={r.status} /> }] : []),
            ...(can("members.read")
              ? [{
                key: "view", header: "Profile",
                cell: (r: PersonRow) => (
                  <Link href={`/members/${r.id}`} onClick={(e) => e.stopPropagation()} aria-label={`View profile of ${r.fullName}`} className="inline-flex items-center gap-1 rounded-lg px-2 py-1 text-[13px] font-semibold text-royal hover:bg-royal/[0.06]">
                    <Eye className="size-4" aria-hidden /> View
                  </Link>
                ),
              }]
              : []),
          ]}
        />
      </section>
    </div>
  );
}

/* ---------------- Pieces ---------------- */

function HeroCard({ icon, label, value, note }: { icon: React.ReactNode; label: string; value?: number; note?: string }) {
  return (
    <div className="relative overflow-hidden rounded-2xl bg-navy p-4 text-white sm:p-5">
      <div className="pointer-events-none absolute -top-8 -right-8 size-28 rounded-full bg-white/[0.06]" aria-hidden />
      <div className="flex items-center gap-2 text-white/80">
        <span className="flex size-8 items-center justify-center rounded-full bg-white/10">{icon}</span>
        <span className="text-[13px] font-semibold">{label}</span>
      </div>
      {value === undefined ? <Skeleton className="mt-3 h-9 w-24 bg-white/15" /> : <p className="num mt-2 font-display text-[32px] leading-10 font-extrabold">{value.toLocaleString("en-IN")}</p>}
      <p className="mt-0.5 h-4 text-xs text-white/70">{note}</p>
    </div>
  );
}

function StatCard({ label, value, share, icon, onClick }: { label: string; value?: number; share: number; icon: React.ReactNode; onClick?: () => void }) {
  const body = (
    <>
      <div className="flex items-center justify-between gap-2">
        <span className="flex items-center gap-1.5 text-[13px] font-semibold text-muted">{icon}{label}</span>
        {value !== undefined && <span className="num text-xs text-muted">{share}%</span>}
      </div>
      {value === undefined ? <Skeleton className="mt-2 h-7 w-16" /> : <p className="num mt-1 font-display text-[24px] leading-8 font-extrabold text-ink">{value.toLocaleString("en-IN")}</p>}
      <div className="mt-2 h-1.5 overflow-hidden rounded-full bg-line" aria-hidden>
        <div className="h-full rounded-full bg-royal transition-[width] duration-500" style={{ width: `${value === undefined ? 0 : share}%` }} />
      </div>
    </>
  );
  return onClick ? (
    <button type="button" onClick={onClick} title={`Show only ${label.toLowerCase()}`} className="rounded-2xl border border-line bg-white p-4 text-left transition-colors hover:border-royal/40">{body}</button>
  ) : (
    <div className="rounded-2xl border border-line bg-white p-4">{body}</div>
  );
}

function ChartCard({ title, loading, more = 0, children }: { title: string; loading: boolean; more?: number; children: React.ReactNode }) {
  return (
    <Card title={title} action={more > 0 ? <span className="text-xs text-muted">Top 12 of {12 + more}; all are in the downloads</span> : undefined}>
      {loading ? <Skeleton className="h-[220px] w-full" /> : children}
    </Card>
  );
}
