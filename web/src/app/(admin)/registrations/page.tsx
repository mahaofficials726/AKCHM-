"use client";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { useState } from "react";
import { Plus, Trash2 } from "lucide-react";
import { DataTable } from "@/components/data-table";
import { FilterBar, MemberFilterFields, useListState } from "@/components/filters";
import { ConfirmDialog, useToast } from "@/components/overlay";
import { PageHeader, RequirePerm } from "@/components/shell";
import { EmptyState, IconButton, IdBadge, StatusBadge, Tabs } from "@/components/ui";
import { api } from "@/lib/api";
import { useAuth } from "@/lib/auth";
import { fmtDateTime } from "@/lib/format";
import { useApi, useDebounced } from "@/lib/hooks";
import type { Member, Paged } from "@/lib/types";

type Draft = { id: string; title: string | null; familyId: string | null; memberCount: number; createdBy: { id: string; name: string } | null; updatedAt: string };

export default function RegistrationsPage() {
  return (
    <RequirePerm code="registrations.read">
      <Registrations />
    </RequirePerm>
  );
}

const STATUS_OPTS = ["PENDING", "APPROVED", "REJECTED", "CORRECTION_REQUESTED"].map((s) => ({ value: s, label: s === "CORRECTION_REQUESTED" ? "Correction requested" : s.charAt(0) + s.slice(1).toLowerCase() }));

function Registrations() {
  const { can } = useAuth();
  const [tab, setTabState] = useState<"history" | "drafts">(() => (typeof window !== "undefined" && new URLSearchParams(window.location.search).get("tab") === "drafts" ? "drafts" : "history"));
  const setTab = (t: "history" | "drafts") => {
    setTabState(t);
    window.history.replaceState(null, "", `?tab=${t}`);
  };
  return (
    <>
      <PageHeader
        title="Registrations"
        subtitle="Register families and members. Registrations follow the approval process unless you hold direct approval."
        crumbs={[{ label: "Registrations" }]}
        actions={can("registrations.create") && <Link href="/registrations/new" className="inline-flex h-10 items-center gap-2 rounded-[10px] bg-navy px-4 text-sm font-semibold text-white hover:bg-navy-2"><Plus className="size-4" /> New registration</Link>}
      />
      <div className="mb-4"><Tabs label="Registration lists" value={tab} onChange={setTab} tabs={[{ value: "history", label: "Registration history" }, { value: "drafts", label: "Drafts" }]} /></div>
      {tab === "history" ? <History key="h" /> : <Drafts key="d" />}
    </>
  );
}

function History() {
  const router = useRouter();
  const { can } = useAuth();
  const ls = useListState({ sort: "createdAt", dir: "desc" });
  const q = useDebounced(ls.q);
  const { data, error, loading, reload } = useApi<Paged<Member>>("/registrations", { ...ls.filters, q, page: ls.page, pageSize: ls.pageSize, sort: ls.sort, dir: ls.dir });
  return (
    <div className="flex flex-col gap-4">
      <FilterBar q={ls.q} onQ={ls.setQ} placeholder="Search application no., name, mobile, Member ID or Family ID" filters={ls.filters} onFilters={ls.setFilters}
        panel={(d, set) => <MemberFilterFields f={d} set={set} groups={["identity", "personal", "location", "registration"]} statusOptions={STATUS_OPTS} />} />
      <DataTable
        label="Registration history"
        rowKey={(m) => m.id}
        rows={data?.items}
        total={data?.total}
        page={ls.page}
        pageSize={ls.pageSize}
        onPage={ls.setPage}
        onPageSize={ls.setPageSize}
        loading={loading}
        error={error}
        onRetry={reload}
        onRowClick={(m) => m.status === "CORRECTION_REQUESTED" && can("registrations.update") ? router.push(`/registrations/resubmit/${m.id}`) : can("approvals.read") ? router.push(`/approvals/${m.id}`) : can("members.read") && m.status === "APPROVED" ? router.push(`/members/${m.id}`) : undefined}
        columns={[
          { key: "serialNo", header: "Sl no.", align: "right", cell: (m) => m.serialNo },
          { key: "applicationNo", header: "Application", cell: (m) => <span className="num">{m.applicationNo}</span> },
          { key: "fullName", header: "Name", cell: (m) => <span className="font-semibold">{m.fullName}</span> },
          { key: "memberCode", header: "Member ID", cell: (m) => <IdBadge value={m.memberCode} /> },
          { key: "family", header: "Family", cell: (m) => m.family?.familyCode ? <IdBadge value={m.family.familyCode} /> : (m.family?.headName ? `Head: ${m.family.headName}` : "—") },
          { key: "channel", header: "Channel", cell: (m) => (m.channel === "APP" ? "App" : "Admin") },
          { key: "createdBy", header: "Registered by", cell: (m) => m.createdBy?.name ?? "Applicant (app)" },
          { key: "createdAt", header: "Registered", cell: (m) => fmtDateTime(m.createdAt) },
          { key: "status", header: "Status", cell: (m) => (
            <span className="flex items-center gap-2"><StatusBadge status={m.status} />{m.status === "CORRECTION_REQUESTED" && can("registrations.update") && <span className="text-xs font-semibold text-royal">Correct and resubmit</span>}</span>
          ) },
        ]}
      />
    </div>
  );
}

function Drafts() {
  const router = useRouter();
  const toast = useToast();
  const { can } = useAuth();
  const [page, setPage] = useState(1);
  const { data, error, loading, reload } = useApi<Paged<Draft>>("/registrations/drafts", { page, pageSize: 20 });
  const [del, setDel] = useState<Draft | null>(null);
  return (
    <>
      <DataTable
        label="Drafts"
        rowKey={(d) => d.id}
        rows={data?.items}
        total={data?.total}
        page={page}
        pageSize={20}
        onPage={setPage}
        loading={loading}
        error={error}
        onRetry={reload}
        onRowClick={(d) => router.push(`/registrations/new?draft=${d.id}`)}
        empty={<EmptyState title="No drafts yet" body="Registrations started but not submitted appear here." action={can("registrations.create") && <Link href="/registrations/new" className="text-sm font-semibold text-royal underline">Start a registration</Link>} />}
        columns={[
          { key: "title", header: "Draft", cell: (d) => <span className="font-semibold">{d.title || "Untitled draft"}</span> },
          { key: "memberCount", header: "Members", align: "right", cell: (d) => d.memberCount },
          { key: "family", header: "Family", cell: (d) => (d.familyId ? "Existing family" : "New family") },
          { key: "createdBy", header: "Started by", cell: (d) => d.createdBy?.name ?? "—" },
          { key: "updatedAt", header: "Last saved", cell: (d) => fmtDateTime(d.updatedAt) },
          { key: "actions", header: "", align: "right", cell: (d) => (
            <span className="flex justify-end gap-1" onClick={(e) => e.stopPropagation()}>
              <Link href={`/registrations/new?draft=${d.id}`} className="rounded-lg px-3 py-1.5 text-sm font-semibold text-royal hover:bg-royal/8">Resume</Link>
              {(can("registrations.delete") || can("registrations.create")) && <IconButton label={`Delete draft ${d.title || ""}`} onClick={() => setDel(d)}><Trash2 className="size-4" /></IconButton>}
            </span>
          ) },
        ]}
      />
      <ConfirmDialog
        open={!!del}
        onClose={() => setDel(null)}
        danger
        title={`Delete draft "${del?.title || "Untitled draft"}"?`}
        body="The draft and everything entered in it is removed. This cannot be undone."
        confirmLabel="Delete draft"
        onConfirm={async () => {
          await api(`/registrations/drafts/${del!.id}`, { method: "DELETE" });
          toast("Draft deleted");
          reload();
        }}
      />
    </>
  );
}
