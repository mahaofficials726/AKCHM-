"use client";
import Link from "next/link";
import { useParams } from "next/navigation";
import { Printer } from "lucide-react";
import { DataTable } from "@/components/data-table";
import { ExportMenu } from "@/components/export-menu";
import { useToast } from "@/components/overlay";
import { PageHeader, RequirePerm } from "@/components/shell";
import { Button, Card, DL, ErrorState, IdBadge, Skeleton, StatusBadge } from "@/components/ui";
import { download, errMsg, openPdf } from "@/lib/api";
import { useAuth } from "@/lib/auth";
import { fmtDate, fmtDateTime, statusLabel } from "@/lib/format";
import { useApi } from "@/lib/hooks";
import type { FamilyRow, Member } from "@/lib/types";

type FamilyDetail = FamilyRow & {
  postalAddress: string | null;
  createdBy: { id: string; name: string } | null;
  members: Member[];
  registration: { firstSubmittedAt: string | null; approvedAt: string | null; channel: string | null } | null;
};

export default function FamilyPage() {
  return (
    <RequirePerm code="families.read">
      <Family />
    </RequirePerm>
  );
}

function Family() {
  const { id } = useParams<{ id: string }>();
  const { can } = useAuth();
  const toast = useToast();
  const { data: f, error, loading, reload } = useApi<FamilyDetail>(`/families/${id}`);

  if (error && !f) return <Card><ErrorState error={error} onRetry={reload} /></Card>;
  if (loading && !f) return <div className="flex flex-col gap-4"><Skeleton className="h-8 w-72" /><Skeleton className="h-96 w-full" /></div>;
  if (!f) return null;

  const head = f.members.find((m) => m.isHead);
  const sensitive = can("families.viewSensitive");

  return (
    <>
      <PageHeader
        title={`Family of ${f.head?.fullName ?? head?.fullName ?? "—"}`}
        crumbs={[{ label: "Family Management", href: "/families" }, { label: f.familyCode ?? "Family" }]}
        subtitle={<span className="flex flex-wrap items-center gap-2"><IdBadge value={f.familyCode} placeholder="Family ID not issued yet" /><StatusBadge status={f.status} /></span>}
        actions={can("families.export") && (
          <>
            <ExportMenu
              label="Export family"
              items={[
                { label: "Family details to Excel", run: () => download(`/families/${f.id}/export`, { query: { format: "xlsx" }, fallbackName: "family.xlsx" }) },
                { label: "Family details to CSV", run: () => download(`/families/${f.id}/export`, { query: { format: "csv" }, fallbackName: "family.csv" }) },
              ]}
            />
            <Button icon={<Printer className="size-4" />} onClick={() => openPdf(`/families/${f.id}/export`, { format: "pdf" }).catch((e) => toast(errMsg(e), "error"))}>Print family report</Button>
          </>
        )}
      />
      <div className="grid grid-cols-1 gap-5 xl:grid-cols-[1fr_320px]">
        <div className="min-w-0">
          <h2 className="mb-3 font-display text-[17px] font-bold">People ({f.members.length})</h2>
          <DataTable
            label="People in the family"
            rowKey={(m) => m.id}
            rows={f.members}
            maxHeight="none"
            columns={[
              { key: "serialNo", header: "Sl no.", align: "right", cell: (m) => m.serialNo },
              { key: "name", header: "Name", cell: (m) => can("members.read") && m.status === "APPROVED" ? <Link href={`/members/${m.id}`} className="font-semibold hover:underline">{m.fullName}</Link> : <span className="font-semibold">{m.fullName}</span> },
              { key: "rel", header: "Relationship", cell: (m) => (m.isHead ? "Family head" : (m.relationship?.label ?? "—")) },
              { key: "code", header: "Person ID", cell: (m) => <IdBadge value={m.memberCode} placeholder={m.applicationNo} /> },
              { key: "gender", header: "Gender", cell: (m) => m.gender?.label ?? "—" },
              { key: "age", header: "Age", align: "right", cell: (m) => m.age ?? "—" },
              { key: "mobile", header: "Mobile", cell: (m) => <span className="num">{m.mobile ?? "—"}</span> },
              ...(sensitive ? [{ key: "aadhaar", header: "Aadhaar", cell: (m: Member) => <span className="num">{m.aadhaar?.full ?? m.aadhaar?.masked ?? "—"}</span> }] : []),
              { key: "edu", header: "Qualification", cell: (m) => m.education?.label ?? "—" },
              { key: "job", header: "Job", cell: (m) => m.occupation?.label ?? "—" },
              { key: "status", header: "Status", cell: (m) => <StatusBadge status={m.status} /> },
            ]}
          />
        </div>
        <aside className="flex flex-col gap-5">
          <Card title="Family location">
            <DL cols={1} items={[["District", f.district?.name], ["Taluk", f.taluk?.name], ["Gram panchayat", f.gramPanchayat?.name], ["Village", f.village?.name], ["Postal address", f.postalAddress ?? head?.postalAddress]]} />
          </Card>
          <Card title="Registration details">
            <DL cols={1} items={[
              ["Family serial number", f.familySerial != null ? String(f.familySerial).padStart(4, "0") : "Issued on first approval"],
              ["Total people", f.memberCount ?? f.members.length],
              ["Approved people", f.approvedCount],
              ["First submitted", fmtDateTime(f.registration?.firstSubmittedAt)],
              ["Approved", f.registration?.approvedAt ? fmtDate(f.registration.approvedAt) : "—"],
              ["Channel", statusLabel(f.registration?.channel)],
              ["Registered by", f.createdBy?.name],
            ]} />
          </Card>
          {head && (
            <Card title="Head contact">
              <DL cols={1} items={[["Name", head.fullName], ["Mobile", head.mobile ? `+91 ${head.mobile}` : null]]} />
            </Card>
          )}
        </aside>
      </div>
    </>
  );
}
