"use client";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { useState } from "react";
import { DataTable } from "@/components/data-table";
import { ExportMenu } from "@/components/export-menu";
import { FilterBar, MemberFilterFields, useListState } from "@/components/filters";
import { PageHeader, RequirePerm } from "@/components/shell";
import { IdBadge, Select, StatusBadge } from "@/components/ui";
import { download } from "@/lib/api";
import { useAuth } from "@/lib/auth";
import { fmtDate } from "@/lib/format";
import { useApi, useDebounced } from "@/lib/hooks";
import type { Member, Paged } from "@/lib/types";

export default function MembersPage() {
  return (
    <RequirePerm code="members.read">
      <Members />
    </RequirePerm>
  );
}

function Members() {
  const router = useRouter();
  const { can } = useAuth();
  const ls = useListState({ sort: "serialNo", dir: "asc" });
  const q = useDebounced(ls.q);
  const [sensitive, setSensitive] = useState(false);
  const query = { ...ls.filters, q, page: ls.page, pageSize: ls.pageSize, sort: ls.sort, dir: ls.dir };
  const { data, error, loading, reload } = useApi<Paged<Member>>("/members", query);
  const exportQuery = (format: string) => ({ ...ls.filters, q, sort: ls.sort, dir: ls.dir, format, includeSensitive: sensitive ? "true" : undefined });

  return (
    <>
      <PageHeader
        title="Member Management"
        subtitle={data ? `${data.total.toLocaleString("en-IN")} members match` : "Approved member records"}
        crumbs={[{ label: "Member Management" }]}
        actions={
          can("members.export") && (
            <ExportMenu
              sensitive={sensitive}
              onSensitive={can("members.viewSensitive") ? setSensitive : undefined}
              items={[
                { label: "Export to Excel (current filters)", run: () => download("/members/export", { query: exportQuery("xlsx"), fallbackName: "members.xlsx" }) },
                { label: "Export to CSV (current filters)", run: () => download("/members/export", { query: exportQuery("csv"), fallbackName: "members.csv" }) },
                { label: "Export to PDF (current filters)", run: () => download("/members/export", { query: exportQuery("pdf"), fallbackName: "members.pdf" }) },
              ]}
            />
          )
        }
      />
      <div className="mb-4">
        <FilterBar
          q={ls.q}
          onQ={ls.setQ}
          placeholder="Search Sl no., Member ID, name, father's/husband's name, mobile or Family ID"
          filters={ls.filters}
          onFilters={ls.setFilters}
          actions={
            <div className="flex gap-2">
              <div className="w-44"><Select aria-label="Authorized status" placeholder="Active and inactive" value={ls.filters.authorizedStatus ?? ""} onChange={(e) => ls.setFilters({ ...ls.filters, authorizedStatus: e.target.value })} options={[{ value: "ACTIVE", label: "Active" }, { value: "INACTIVE", label: "Inactive" }]} /></div>
              <div className="w-44"><Select aria-label="Archived records" value={ls.filters.archived ?? ""} onChange={(e) => ls.setFilters({ ...ls.filters, archived: e.target.value })} options={[{ value: "", label: "Hide archived" }, { value: "include", label: "Include archived" }, { value: "only", label: "Archived only" }]} /></div>
            </div>
          }
          panel={(d, set) => <MemberFilterFields f={d} set={set} groups={["identity", "personal", "location", "property", "registration", ...(can("members.viewSensitive") ? (["sensitive"] as const) : [])]} />}
        />
      </div>
      <DataTable
        label="Members"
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
        onRowClick={(m) => router.push(`/members/${m.id}`)}
        columns={[
          { key: "serialNo", header: "Sl no.", sortable: true, align: "right", cell: (m) => m.serialNo },
          { key: "memberCode", header: "Member ID", sortable: true, cell: (m) => <IdBadge value={m.memberCode} /> },
          { key: "fullName", header: "Name", sortable: true, cell: (m) => <Link href={`/members/${m.id}`} onClick={(e) => e.stopPropagation()} className="font-semibold text-ink hover:underline">{m.fullName}</Link> },
          { key: "father", header: "Father / husband", cell: (m) => m.fatherOrHusbandName },
          { key: "mobile", header: "Mobile", cell: (m) => <span className="num">{m.mobile ?? "—"}</span> },
          { key: "family", header: "Family ID", cell: (m) => <IdBadge value={m.family?.familyCode} /> },
          { key: "gender", header: "Gender", cell: (m) => m.gender?.label ?? "—" },
          { key: "dateOfBirth", header: "Age", sortable: true, align: "right", cell: (m) => m.age ?? "—" },
          { key: "district", header: "District", cell: (m) => m.presentPlace?.district?.name ?? "—" },
          { key: "taluk", header: "Taluk", cell: (m) => m.presentPlace?.taluk?.name ?? "—" },
          { key: "gp", header: "Gram panchayat", cell: (m) => m.presentPlace?.gramPanchayat?.name ?? "—" },
          { key: "village", header: "Village", cell: (m) => m.presentPlace?.village?.name ?? "—" },
          { key: "authorized", header: "Status", cell: (m) => (m.archivedAt ? <StatusBadge status="ARCHIVED" /> : <StatusBadge status={m.authorizedStatus ?? "ACTIVE"} />) },
          { key: "approvedAt", header: "Approved", sortable: true, cell: (m) => fmtDate(m.approvedAt) },
        ]}
      />
    </>
  );
}
