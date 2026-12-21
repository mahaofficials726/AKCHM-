"use client";
import Link from "next/link";
import { BarList, Donut } from "@/components/charts";
import { DataTable } from "@/components/data-table";
import { PageHeader, RequirePerm } from "@/components/shell";
import { Card, ErrorState, IdBadge, Skeleton, StatusBadge, cx } from "@/components/ui";
import { fmtDateTime } from "@/lib/format";
import { useApi } from "@/lib/hooks";

type Count = { label?: string; name?: string; band?: string; code?: string; count: number; districtName?: string };
type Summary = {
  totals: { totalMembers: number; approvedMembers: number; pendingApprovals: number; rejectedApplications: number; correctionRequested?: number; totalFamilies: number; approvedFamilies?: number };
  byDistrict: Count[]; byTaluk: Count[]; byGender: Count[]; byAgeBand: Count[]; byCaste: Count[]; byEducation: Count[]; byOccupation: Count[];
  recentRegistrations: { id: string; serialNo: number; applicationNo: string; memberCode: string | null; fullName: string; familyCode: string | null; status: string; channel: string; district: string | null; taluk: string | null; submittedAt: string | null }[];
};

const toData = (a: Count[] = []) => a.map((d) => ({ label: d.label ?? d.name ?? d.band ?? d.code ?? "—", count: d.count ?? 0 }));

export default function DashboardPage() {
  return (
    <RequirePerm code="dashboard.read">
      <Dashboard />
    </RequirePerm>
  );
}

function Dashboard() {
  const { data, error, loading, reload } = useApi<Summary>("/dashboard/summary");
  const t = data?.totals;

  const kpis: { label: string; value?: number; href: string; tone?: string }[] = [
    { label: "Total people", value: t?.totalMembers, href: "/registrations?tab=history" },
    { label: "Approved people", value: t?.approvedMembers, href: "/members" },
    { label: "Pending approvals", value: t?.pendingApprovals, href: "/approvals", tone: "text-warning" },
    { label: "Rejected applications", value: t?.rejectedApplications, href: "/approvals?tab=REJECTED", tone: "text-danger" },
    { label: "Total families", value: t?.totalFamilies, href: "/families" },
  ];

  return (
    <>
      <PageHeader title="Dashboard" subtitle="Live figures from the registry. Charts count approved people." />
      {error && !data ? (
        <Card><ErrorState error={error} onRetry={reload} /></Card>
      ) : (
        <div className={cx("flex flex-col gap-5", loading && data && "opacity-70")}>
          <div className="anim-stagger grid grid-cols-2 gap-3 md:grid-cols-3 xl:grid-cols-5">
            {kpis.map((k, i) => (
              <Link key={k.label} href={k.href} style={{ "--i": i } as React.CSSProperties} className="hover-lift rounded-2xl border border-line bg-white p-4 hover:border-royal/40">
                <p className="text-[13px] font-medium text-muted">{k.label}</p>
                {k.value === undefined ? <Skeleton className="mt-2 h-8 w-20" /> : <p className={cx("num mt-1 font-display text-[28px] leading-9 font-extrabold", k.tone)}>{k.value.toLocaleString("en-IN")}</p>}
              </Link>
            ))}
          </div>

          <div className="grid grid-cols-1 gap-5 xl:grid-cols-2 [&>section]:transition-[box-shadow,border-color] [&>section]:duration-200 [&>section:hover]:border-[#D5DDEA] [&>section:hover]:shadow-[0_8px_24px_-14px_rgba(16,27,58,0.18)]">
            <Card title="District-wise people"><Chart loading={!data}><BarList horizontal ariaLabel="District-wise people" data={toData(data?.byDistrict).slice(0, 15)} /></Chart></Card>
            <Card title="Taluk-wise people"><Chart loading={!data}><BarList horizontal ariaLabel="Taluk-wise people" data={toData(data?.byTaluk).slice(0, 15)} /></Chart></Card>
            <Card title="Gender distribution"><Chart loading={!data}><Donut ariaLabel="Gender distribution" data={toData(data?.byGender)} /></Chart></Card>
            <Card title="Age distribution"><Chart loading={!data}><BarList ariaLabel="Age distribution" data={toData(data?.byAgeBand)} /></Chart></Card>
            <Card title="Caste / category distribution"><Chart loading={!data}><Donut ariaLabel="Caste distribution" data={toData(data?.byCaste)} /></Chart></Card>
            <Card title="Education distribution"><Chart loading={!data}><BarList horizontal ariaLabel="Education distribution" data={toData(data?.byEducation)} /></Chart></Card>
            <Card title="Occupation distribution" className="xl:col-span-2"><Chart loading={!data}><BarList horizontal ariaLabel="Occupation distribution" data={toData(data?.byOccupation)} /></Chart></Card>
          </div>

          <section>
            <div className="mb-3 flex items-center justify-between">
              <h2 className="font-display text-[17px] font-bold">Recent registrations</h2>
              <Link href="/registrations?tab=history" className="text-sm font-semibold text-royal hover:underline">View registration history</Link>
            </div>
            <DataTable
              label="Recent registrations"
              rowKey={(r) => r.id}
              rows={data?.recentRegistrations}
              loading={!data}
              maxHeight="none"
              columns={[
                { key: "serialNo", header: "Sl no.", align: "right", cell: (r) => r.serialNo },
                { key: "fullName", header: "Name", cell: (r) => <span className="font-medium">{r.fullName}</span> },
                { key: "id", header: "Person ID / application", cell: (r) => (r.memberCode ? <IdBadge value={r.memberCode} /> : <span className="num text-muted">{r.applicationNo}</span>) },
                { key: "place", header: "District / taluk", cell: (r) => [r.taluk, r.district].filter(Boolean).join(", ") || "—" },
                { key: "channel", header: "Channel", cell: (r) => (r.channel === "APP" ? "App" : "Admin") },
                { key: "status", header: "Status", cell: (r) => <StatusBadge status={r.status} /> },
                { key: "submittedAt", header: "Submitted", cell: (r) => fmtDateTime(r.submittedAt) },
              ]}
            />
          </section>
        </div>
      )}
    </>
  );
}

function Chart({ loading, children }: { loading: boolean; children: React.ReactNode }) {
  return loading ? <Skeleton className="h-[220px] w-full" /> : <div className="anim-fade">{children}</div>;
}
