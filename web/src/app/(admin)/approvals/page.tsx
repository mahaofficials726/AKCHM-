"use client";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { useState } from "react";
import { DataTable } from "@/components/data-table";
import { FilterBar, MemberFilterFields, RangeFilter, useListState } from "@/components/filters";
import { PageHeader, RequirePerm } from "@/components/shell";
import { IdBadge, Select, StatusBadge, Tabs } from "@/components/ui";
import { fmtDateTime } from "@/lib/format";
import { useApi, useDebounced } from "@/lib/hooks";
import type { Member, Paged } from "@/lib/types";

type Tab = "PENDING" | "CORRECTION_REQUESTED" | "REJECTED" | "APPROVED" | "history";
type Decision = { id: string; action: string; fromStatus: string | null; toStatus: string | null; reason: string | null; reviewer: { id: string; name: string } | null; createdAt: string; member: { id: string; fullName: string; applicationNo: string; memberCode: string | null; serialNo: number } };

export default function ApprovalsPage() {
  return (
    <RequirePerm code="approvals.read">
      <Approvals />
    </RequirePerm>
  );
}

function Approvals() {
  const [tab, setTabState] = useState<Tab>(() => (typeof window !== "undefined" ? ((new URLSearchParams(window.location.search).get("tab") as Tab) ?? "PENDING") : "PENDING"));
  const counts = {
    PENDING: useApi<Paged<Member>>("/approvals", { status: "PENDING", pageSize: 1 }).data?.total,
    CORRECTION_REQUESTED: useApi<Paged<Member>>("/approvals", { status: "CORRECTION_REQUESTED", pageSize: 1 }).data?.total,
  };
  const setTab = (t: Tab) => {
    setTabState(t);
    const p = new URLSearchParams();
    p.set("tab", t);
    window.history.replaceState(null, "", `?${p}`);
  };
  return (
    <>
      <PageHeader title="Approvals" subtitle="Review applications, approve to issue the Person ID, or return them with a reason." crumbs={[{ label: "Approvals" }]} />
      <div className="mb-4">
        <Tabs
          label="Approval queues"
          value={tab}
          onChange={setTab}
          tabs={[
            { value: "PENDING", label: "Pending", count: counts.PENDING },
            { value: "CORRECTION_REQUESTED", label: "Returned for correction", count: counts.CORRECTION_REQUESTED },
            { value: "REJECTED", label: "Rejected" },
            { value: "APPROVED", label: "Approved" },
            { value: "history", label: "Approval history" },
          ]}
        />
      </div>
      {tab === "history" ? <DecisionLog key="h" /> : <Queue key={tab} status={tab} />}
    </>
  );
}

function Queue({ status }: { status: Exclude<Tab, "history"> }) {
  const router = useRouter();
  const ls = useListState({ sort: "submittedAt", dir: status === "PENDING" ? "asc" : "desc" });
  const q = useDebounced(ls.q);
  const { data, error, loading, reload } = useApi<Paged<Member>>("/approvals", { ...ls.filters, status, q, page: ls.page, pageSize: ls.pageSize, sort: ls.sort, dir: ls.dir });
  return (
    <div className="flex flex-col gap-4">
      <FilterBar
        q={ls.q}
        onQ={ls.setQ}
        placeholder="Search application no., name, mobile, Family ID"
        filters={ls.filters}
        onFilters={ls.setFilters}
        panel={(d, set) => <MemberFilterFields f={d} set={set} groups={["identity", "personal", "location", "registration"]} />}
      />
      <DataTable
        label="Applications"
        rowKey={(m) => m.id}
        rows={data?.items}
        total={data?.total}
        page={ls.page}
        pageSize={ls.pageSize}
        onPage={ls.setPage}
        onPageSize={ls.setPageSize}
        sort={{ field: ls.sort, dir: ls.dir }}
        onSort={(s) => ls.setSort(s.field, s.dir)}
        loading={loading}
        error={error}
        onRetry={reload}
        onRowClick={(m) => router.push(`/approvals/${m.id}`)}
        empty={status === "PENDING" ? <div className="py-12 text-center"><p className="font-display font-bold">No applications are waiting</p><p className="text-sm text-muted">New registrations from the app and the admin appear here for review.</p></div> : undefined}
        columns={[
          { key: "serialNo", header: "Sl no.", sortable: true, align: "right", cell: (m) => m.serialNo },
          { key: "applicationNo", header: "Application", cell: (m) => <span className="num">{m.applicationNo}</span> },
          { key: "fullName", header: "Applicant", sortable: true, cell: (m) => <Link href={`/approvals/${m.id}`} onClick={(e) => e.stopPropagation()} className="font-semibold hover:underline">{m.fullName}</Link> },
          { key: "rel", header: "Relationship", cell: (m) => (m.isHead ? "Family head" : (m.relationship?.label ?? "—")) },
          { key: "family", header: "Family", cell: (m) => m.family?.familyCode ? <IdBadge value={m.family.familyCode} /> : <span className="text-muted">{m.family?.headName ? `New family of ${m.family.headName}` : "New family"}</span> },
          { key: "place", header: "Present place", cell: (m) => [m.presentPlace?.taluk?.name, m.presentPlace?.district?.name].filter(Boolean).join(", ") || "—" },
          { key: "channel", header: "Channel", cell: (m) => (m.channel === "APP" ? "App" : "Admin") },
          { key: "submittedAt", header: "Submitted", sortable: true, cell: (m) => fmtDateTime(m.submittedAt) },
          ...(status !== "PENDING" ? [{ key: "decision", header: "Decided by", cell: (m: Member) => m.lastDecision ? `${m.lastDecision.reviewer?.name ?? "—"}, ${fmtDateTime(m.lastDecision.at)}` : "—" }] : []),
          { key: "status", header: "Status", cell: (m) => <StatusBadge status={m.status} /> },
        ]}
      />
    </div>
  );
}

function DecisionLog() {
  const router = useRouter();
  const ls = useListState();
  const q = useDebounced(ls.q);
  const { data, error, loading, reload } = useApi<Paged<Decision>>("/approvals/history", { ...ls.filters, q, page: ls.page, pageSize: ls.pageSize });
  return (
    <div className="flex flex-col gap-4">
      <FilterBar
        q={ls.q}
        onQ={ls.setQ}
        placeholder="Search person name, application no. or Person ID"
        filters={ls.filters}
        onFilters={ls.setFilters}
        actions={<div className="w-52"><Select aria-label="Decision" placeholder="All decisions" value={ls.filters.action ?? ""} onChange={(e) => ls.setFilters({ ...ls.filters, action: e.target.value })} options={["SUBMITTED", "RESUBMITTED", "APPROVED", "DIRECT_APPROVED", "REJECTED", "CORRECTION_REQUESTED"].map((a) => ({ value: a, label: a === "CORRECTION_REQUESTED" ? "Returned for correction" : a.charAt(0) + a.slice(1).toLowerCase().replace("_", " ") }))} /></div>}
        panel={(d, set) => <RangeFilter label="Decision date" from={d.from ?? ""} to={d.to ?? ""} onChange={(a, b) => set({ from: a, to: b })} />}
      />
      <DataTable
        label="Approval history"
        rowKey={(r) => r.id}
        rows={data?.items}
        total={data?.total}
        page={ls.page}
        pageSize={ls.pageSize}
        onPage={ls.setPage}
        onPageSize={ls.setPageSize}
        loading={loading}
        error={error}
        onRetry={reload}
        onRowClick={(r) => router.push(`/approvals/${r.member.id}`)}
        columns={[
          { key: "createdAt", header: "Date", cell: (r) => fmtDateTime(r.createdAt) },
          { key: "action", header: "Decision", cell: (r) => <StatusBadge status={r.action} /> },
          { key: "member", header: "Person", cell: (r) => <span className="font-semibold">{r.member.fullName}</span> },
          { key: "id", header: "Person ID / application", cell: (r) => (r.member.memberCode ? <IdBadge value={r.member.memberCode} /> : <span className="num text-muted">{r.member.applicationNo}</span>) },
          { key: "reviewer", header: "Reviewer", cell: (r) => r.reviewer?.name ?? "—" },
          { key: "reason", header: "Reason", cell: (r) => <span className="line-clamp-2 max-w-sm whitespace-normal">{r.reason ?? "—"}</span> },
        ]}
      />
    </div>
  );
}
