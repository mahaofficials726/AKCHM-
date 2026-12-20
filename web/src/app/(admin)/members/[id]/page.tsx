"use client";
import Link from "next/link";
import { useParams } from "next/navigation";
import { useState } from "react";
import { Archive, ArchiveRestore, Pencil, Printer } from "lucide-react";
import { HistoryList } from "@/components/history";
import { MemberFields, MemberPhoto, RecordMeta } from "@/components/member";
import { ConfirmDialog, useToast } from "@/components/overlay";
import { PageHeader, RequirePerm } from "@/components/shell";
import { Button, Card, ErrorState, IdBadge, Skeleton, StatusBadge, Tabs } from "@/components/ui";
import { api, errMsg, openPdf } from "@/lib/api";
import { useAuth } from "@/lib/auth";
import { useApi } from "@/lib/hooks";
import type { HistoryRow, Member } from "@/lib/types";

type Detail = Member & { family: Member["family"] & { members?: { id: string; fullName: string; memberCode: string | null; relationship: { label: string } | null; isHead: boolean; status: string }[] } };

export default function MemberPage() {
  return (
    <RequirePerm code="members.read">
      <MemberDetail />
    </RequirePerm>
  );
}

function MemberDetail() {
  const { id } = useParams<{ id: string }>();
  const { can } = useAuth();
  const toast = useToast();
  const { data: m, error, loading, reload } = useApi<Detail>(`/members/${id}`);
  const [tab, setTab] = useState<"profile" | "family" | "history">("profile");
  const hist = useApi<HistoryRow[]>(tab === "history" ? `/members/${id}/history` : null);
  const [dialog, setDialog] = useState<null | "archive" | "unarchive" | "status">(null);

  if (error && !m) return <Card><ErrorState error={error} onRetry={reload} /></Card>;
  if (loading && !m) return <div className="flex flex-col gap-4"><Skeleton className="h-8 w-72" /><Skeleton className="h-96 w-full" /></div>;
  if (!m) return null;

  const nextStatus = m.authorizedStatus === "INACTIVE" ? "ACTIVE" : "INACTIVE";

  return (
    <>
      <PageHeader
        title={m.fullName}
        crumbs={[{ label: "Member Management", href: "/members" }, { label: m.memberCode ?? m.applicationNo }]}
        subtitle={
          <span className="flex flex-wrap items-center gap-2">
            <IdBadge value={m.memberCode} placeholder={m.applicationNo} />
            {m.archivedAt ? <StatusBadge status="ARCHIVED" /> : m.status === "APPROVED" ? <StatusBadge status={m.authorizedStatus ?? "ACTIVE"} /> : <StatusBadge status={m.status} />}
          </span>
        }
        actions={
          <>
            <Button icon={<Printer className="size-4" />} onClick={() => openPdf(`/members/${m.id}/print`).catch((e) => toast(errMsg(e), "error"))}>Print member information</Button>
            {can("members.archive") && (m.archivedAt
              ? <Button icon={<ArchiveRestore className="size-4" />} onClick={() => setDialog("unarchive")}>Unarchive</Button>
              : <Button variant="danger-outline" icon={<Archive className="size-4" />} onClick={() => setDialog("archive")}>Archive</Button>)}
            {can("members.update") && m.status === "APPROVED" && (
              <Button onClick={() => setDialog("status")}>{nextStatus === "INACTIVE" ? "Mark inactive" : "Mark active"}</Button>
            )}
            {can("members.update") && <Link href={`/members/${m.id}/edit`} className="inline-flex h-10 items-center gap-2 rounded-[10px] bg-navy px-4 text-sm font-semibold text-white hover:bg-navy-2"><Pencil className="size-4" /> Edit member</Link>}
          </>
        }
      />
      <div className="mb-4">
        <Tabs label="Member sections" value={tab} onChange={setTab} tabs={[{ value: "profile", label: "Profile" }, { value: "family", label: "Family" }, { value: "history", label: "History" }]} />
      </div>
      <div className="grid grid-cols-1 gap-5 xl:grid-cols-[1fr_320px]">
        <div className="min-w-0">
          {tab === "profile" && <Card><MemberFields m={m} /></Card>}
          {tab === "family" && (
            <Card title={m.family?.familyCode ? `Family ${m.family.familyCode}` : "Family"} action={m.family && can("families.read") && <Link className="text-sm font-semibold text-royal hover:underline" href={`/families/${m.family.id}`}>Open family details</Link>}>
              {m.family?.members?.length ? (
                <ul className="divide-y divide-line">
                  {m.family.members.map((x) => (
                    <li key={x.id} className="flex flex-wrap items-center justify-between gap-2 py-2.5">
                      <div>
                        <Link href={`/members/${x.id}`} className="font-semibold hover:underline">{x.fullName}</Link>
                        <p className="text-xs text-muted">{x.isHead ? "Family head" : x.relationship?.label}</p>
                      </div>
                      <div className="flex items-center gap-2"><IdBadge value={x.memberCode} /><StatusBadge status={x.status} /></div>
                    </li>
                  ))}
                </ul>
              ) : <p className="text-sm text-muted">Head: {m.family?.headName ?? "—"}</p>}
            </Card>
          )}
          {tab === "history" && (
            <Card title="Member history">
              {hist.error ? <ErrorState error={hist.error} onRetry={hist.reload} /> : hist.loading || !hist.data ? <Skeleton className="h-40 w-full" /> : <HistoryList rows={hist.data} />}
            </Card>
          )}
        </div>
        <aside className="flex flex-col gap-5">
          <Card>
            <div className="mb-4 flex items-center gap-3">
              <MemberPhoto m={m} />
              <div><p className="font-semibold">{m.fullName}</p><p className="text-xs text-muted">{m.isHead ? "Family head" : m.relationship?.label}</p></div>
            </div>
            <RecordMeta m={m} />
          </Card>
          {m.lastDecision && (
            <Card title="Last decision">
              <p className="text-sm"><StatusBadge status={m.lastDecision.action} /></p>
              <p className="mt-2 text-xs text-muted">{m.lastDecision.reviewer?.name}</p>
              {m.lastDecision.reason && <p className="mt-2 text-sm">{m.lastDecision.reason}</p>}
            </Card>
          )}
        </aside>
      </div>

      <ConfirmDialog
        open={dialog === "archive"}
        onClose={() => setDialog(null)}
        danger
        title={`Archive ${m.fullName}?`}
        body="Archived members are hidden from lists and reports unless a filter includes them. The Member ID is kept and the record can be unarchived."
        reason
        reasonLabel="Reason for archiving"
        confirmLabel="Archive member"
        onConfirm={async (reason) => {
          await api(`/members/${m.id}/archive`, { body: { reason: reason || undefined } });
          toast("Member archived");
          reload();
        }}
      />
      <ConfirmDialog
        open={dialog === "unarchive"}
        onClose={() => setDialog(null)}
        title={`Unarchive ${m.fullName}?`}
        body="The member will appear in lists and reports again."
        confirmLabel="Unarchive member"
        onConfirm={async () => {
          await api(`/members/${m.id}/unarchive`, { body: {} });
          toast("Member unarchived");
          reload();
        }}
      />
      <ConfirmDialog
        open={dialog === "status"}
        onClose={() => setDialog(null)}
        title={nextStatus === "INACTIVE" ? `Mark ${m.fullName} inactive?` : `Mark ${m.fullName} active?`}
        body={nextStatus === "INACTIVE" ? "Inactive members keep their Member ID but are no longer counted as authorized." : "The member becomes authorized again."}
        reason
        reasonLabel="Reason"
        confirmLabel={nextStatus === "INACTIVE" ? "Mark inactive" : "Mark active"}
        onConfirm={async (reason) => {
          await api(`/members/${m.id}/authorized-status`, { method: "PATCH", body: { authorizedStatus: nextStatus, reason: reason || undefined } });
          toast(nextStatus === "INACTIVE" ? "Member marked inactive" : "Member marked active");
          reload();
        }}
      />
    </>
  );
}
