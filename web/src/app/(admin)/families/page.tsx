"use client";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { useState } from "react";
import { DataTable } from "@/components/data-table";
import { ExportMenu } from "@/components/export-menu";
import { FilterBar, Filters, MemberFilterFields, useListState } from "@/components/filters";
import { PageHeader, RequirePerm } from "@/components/shell";
import { IdBadge, Input, Select, StatusBadge } from "@/components/ui";
import { download } from "@/lib/api";
import { useAuth } from "@/lib/auth";
import { useApi, useDebounced } from "@/lib/hooks";
import type { FamilyRow, Paged } from "@/lib/types";

export default function FamiliesPage() {
  return (
    <RequirePerm code="families.read">
      <Families />
    </RequirePerm>
  );
}

const STATUS = [{ value: "APPROVED", label: "Approved" }, { value: "PENDING", label: "Pending" }, { value: "REJECTED", label: "Rejected" }];
const MEMBER_STATUS = [{ value: "PENDING", label: "Pending" }, { value: "APPROVED", label: "Approved" }, { value: "REJECTED", label: "Rejected" }, { value: "CORRECTION_REQUESTED", label: "Correction requested" }];

function Families() {
  const router = useRouter();
  const { can } = useAuth();
  const ls = useListState({ sort: "familySerial", dir: "asc" });
  const q = useDebounced(ls.q);
  const [sensitive, setSensitive] = useState(false);
  const { data, error, loading, reload } = useApi<Paged<FamilyRow>>("/families", { ...ls.filters, q, page: ls.page, pageSize: ls.pageSize, sort: ls.sort, dir: ls.dir });
  const ex = (format: string, scope: string) => ({ ...ls.filters, q, sort: ls.sort, dir: ls.dir, format, scope, includeSensitive: sensitive ? "true" : undefined });

  return (
    <>
      <PageHeader
        title="Family Management"
        subtitle={data ? `${data.total.toLocaleString("en-IN")} families match` : "Families and their members"}
        crumbs={[{ label: "Family Management" }]}
        actions={can("families.export") && (
          <ExportMenu
            sensitive={sensitive}
            onSensitive={can("families.viewSensitive") ? setSensitive : undefined}
            items={[
              { label: "Filtered families to Excel", run: () => download("/families/export", { query: ex("xlsx", "families"), fallbackName: "families.xlsx" }) },
              { label: "Filtered families to CSV", run: () => download("/families/export", { query: ex("csv", "families"), fallbackName: "families.csv" }) },
              { label: "All members of these families to Excel", run: () => download("/families/export", { query: ex("xlsx", "members"), fallbackName: "family-members.xlsx" }) },
              { label: "All members of these families to CSV", run: () => download("/families/export", { query: ex("csv", "members"), fallbackName: "family-members.csv" }) },
              { label: "Filtered families to PDF", run: () => download("/families/export", { query: ex("pdf", "families"), fallbackName: "families.pdf" }) },
            ]}
          />
        )}
      />
      <div className="mb-4">
        <FilterBar
          q={ls.q}
          onQ={ls.setQ}
          placeholder="Search Family ID, head, any member name, mobile or Member ID"
          filters={ls.filters}
          onFilters={ls.setFilters}
          actions={<div className="w-44"><Select aria-label="Family status" placeholder="Any family status" value={ls.filters.familyStatus ?? ""} onChange={(e) => ls.setFilters({ ...ls.filters, familyStatus: e.target.value })} options={STATUS} /></div>}
          chipLabels={{ familyStatus: "Family status", memberStatus: "Member registration status" }}
          panel={(d, set) => <FamilyFilters d={d} set={set} sensitive={can("families.viewSensitive")} />}
        />
      </div>
      <DataTable
        label="Families"
        rowKey={(f) => f.id}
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
        onRowClick={(f) => router.push(`/families/${f.id}`)}
        columns={[
          { key: "familyCode", header: "Family ID", sortable: true, cell: (f) => <IdBadge value={f.familyCode} /> },
          { key: "familySerial", header: "Family serial", sortable: true, align: "right", cell: (f) => (f.familySerial != null ? String(f.familySerial).padStart(4, "0") : "—") },
          { key: "head", header: "Family head", cell: (f) => <Link href={`/families/${f.id}`} onClick={(e) => e.stopPropagation()} className="font-semibold hover:underline">{f.head?.fullName ?? "—"}</Link> },
          { key: "memberCount", header: "Total members", sortable: true, align: "right", cell: (f) => f.memberCount },
          { key: "district", header: "District", cell: (f) => f.district?.name ?? "—" },
          { key: "taluk", header: "Taluk", cell: (f) => f.taluk?.name ?? "—" },
          { key: "gp", header: "Gram panchayat", cell: (f) => f.gramPanchayat?.name ?? "—" },
          { key: "village", header: "Village", cell: (f) => f.village?.name ?? "—" },
          { key: "status", header: "Status", cell: (f) => <StatusBadge status={f.status} /> },
        ]}
      />
    </>
  );
}

/** Family filters: the family's own fields plus every member field (a family matches when any member matches). */
function FamilyFilters({ d, set, sensitive }: { d: Filters; set: (p: Filters) => void; sensitive: boolean }) {
  return (
    <div className="flex flex-col gap-6">
      <section className="grid grid-cols-1 gap-3 sm:grid-cols-2">
        <h3 className="eyebrow sm:col-span-2">Family</h3>
        <Input label="Family serial number" inputMode="numeric" value={d.familySerial ?? ""} onChange={(e) => set({ familySerial: e.target.value.replace(/\D/g, "") })} />
        <div className="grid grid-cols-2 gap-2">
          <Input label="Members from" type="number" min={1} value={d.memberCountMin ?? ""} onChange={(e) => set({ memberCountMin: e.target.value })} />
          <Input label="Members to" type="number" min={1} value={d.memberCountMax ?? ""} onChange={(e) => set({ memberCountMax: e.target.value })} />
        </div>
      </section>
      <p className="-mb-2 text-xs text-muted">Member filters match a family when any of its members matches.</p>
      <MemberFilterFields f={d} set={set} groups={["identity", "personal", "location", "property", "registration", ...(sensitive ? (["sensitive"] as const) : [])]} statusOptions={MEMBER_STATUS} statusKey="memberStatus" />
    </div>
  );
}
