"use client";
import Link from "next/link";
import { useParams } from "next/navigation";
import { useState } from "react";
import { AlertTriangle, CheckCircle2 } from "lucide-react";
import { HistoryList } from "@/components/history";
import { MemberFields, MemberPhoto, RecordMeta } from "@/components/member";
import { ConfirmDialog, useToast } from "@/components/overlay";
import { PageHeader, RequirePerm } from "@/components/shell";
import { Button, Card, ErrorState, IdBadge, Skeleton, StatusBadge } from "@/components/ui";
import { api } from "@/lib/api";
import { useAuth } from "@/lib/auth";
import { useApi } from "@/lib/hooks";
import type { HistoryRow, Member } from "@/lib/types";

type Application = Member & {
  history: HistoryRow[];
  familyMembers: { id: string; fullName: string; relationship: { label: string } | null; status: string; memberCode: string | null; isHead?: boolean }[];
  duplicates: { code: string; message: string; refs?: unknown }[];
};

export default function ApplicationPage() {
  return (
    <RequirePerm code="approvals.read">
      <ApplicationDetail />
    </RequirePerm>
  );
}

function ApplicationDetail() {
  const { id } = useParams<{ id: string }>();
  const { can } = useAuth();
  const toast = useToast();
  const { data: a, error, loading, reload } = useApi<Application>(`/approvals/${id}`);
  const [dialog, setDialog] = useState<null | "approve" | "reject" | "return">(null);
  const [issued, setIssued] = useState<Member | null>(null);

  if (error && !a) return <Card><ErrorState error={error} onRetry={reload} /></Card>;
  if (loading && !a) return <div className="flex flex-col gap-4"><Skeleton className="h-8 w-72" /><Skeleton className="h-96 w-full" /></div>;
  if (!a) return null;

  const pending = a.status === "PENDING";
  const name = `${a.applicationNo} for ${a.fullName}`;

  return (
    <>
      <PageHeader
        title={a.fullName}
        crumbs={[{ label: "Approvals", href: "/approvals" }, { label: a.applicationNo }]}
        subtitle={<span className="flex flex-wrap items-center gap-2"><span className="num">Application {a.applicationNo}</span><StatusBadge status={a.status} /></span>}
        actions={
          <>
            {can("approvals.update") && pending && <Button onClick={() => setDialog("return")}>Return for correction</Button>}
            {can("approvals.reject") && (pending || a.status === "CORRECTION_REQUESTED") && <Button variant="danger-outline" onClick={() => setDialog("reject")}>Reject application</Button>}
            {can("approvals.approve") && pending && <Button variant="primary" onClick={() => setDialog("approve")}>Approve application</Button>}
          </>
        }
      />

      {issued?.memberCode && (
        <div role="status" className="mb-5 flex flex-wrap items-center gap-3 rounded-2xl border border-success/30 bg-success/8 px-5 py-4">
          <CheckCircle2 className="size-6 text-success" />
          <div className="flex-1">
            <p className="font-semibold">Application approved. Member ID issued.</p>
            <p className="text-sm text-muted">Family ID {issued.family?.familyCode ?? "—"}</p>
          </div>
          <span data-testid="issued-member-id" className="text-lg"><IdBadge value={issued.memberCode} /></span>
          {can("members.read") && <Link href={`/members/${issued.id}`} className="text-sm font-semibold text-royal hover:underline">Open member record</Link>}
        </div>
      )}

      {a.duplicates?.length > 0 && (
        <div role="alert" className="mb-5 rounded-2xl border border-warning/30 bg-warning/8 px-5 py-4">
          <p className="flex items-center gap-2 font-semibold text-warning"><AlertTriangle className="size-4" /> Check before deciding</p>
          <ul className="mt-1 list-disc pl-6 text-sm">{a.duplicates.map((d, i) => <li key={i}>{d.message}</li>)}</ul>
        </div>
      )}

      <div className="grid grid-cols-1 gap-5 xl:grid-cols-[1fr_340px]">
        <div className="flex min-w-0 flex-col gap-5">
          <Card title="Registration details"><MemberFields m={a} /></Card>
          <Card title="Approval history"><HistoryList rows={a.history ?? []} /></Card>
        </div>
        <aside className="flex flex-col gap-5">
          <Card>
            <div className="mb-4 flex items-center gap-3"><MemberPhoto m={a} /><div><p className="font-semibold">{a.fullName}</p><p className="text-xs text-muted">{a.isHead ? "Family head" : a.relationship?.label}</p></div></div>
            <RecordMeta m={a} />
          </Card>
          <Card title="Family">
            <p className="mb-3 text-sm">{a.family?.familyCode ? <IdBadge value={a.family.familyCode} /> : <span className="text-muted">Family ID is issued when the first member is approved.</span>}</p>
            <ul className="divide-y divide-line">
              {(a.familyMembers ?? []).map((x) => (
                <li key={x.id} className="flex items-center justify-between gap-2 py-2 text-sm">
                  <span><span className={x.id === a.id ? "font-bold" : "font-medium"}>{x.fullName}</span><span className="block text-xs text-muted">{x.relationship?.label}</span></span>
                  <StatusBadge status={x.status} />
                </li>
              ))}
            </ul>
          </Card>
        </aside>
      </div>

      <ConfirmDialog
        open={dialog === "approve"}
        onClose={() => setDialog(null)}
        title={`Approve application ${name}?`}
        body="Approval issues the permanent Member ID (and the Family ID if this is the family's first approved member). IDs never change once issued."
        reason
        reasonLabel="Note (optional)"
        confirmLabel="Approve application"
        onConfirm={async (note) => {
          const m = await api<Member>(`/approvals/${a.id}/approve`, { body: { note: note || undefined } });
          setIssued(m);
          toast(`Application approved. Member ID ${m.memberCode}`);
          reload();
        }}
      />
      <ConfirmDialog
        open={dialog === "reject"}
        onClose={() => setDialog(null)}
        danger
        title={`Reject application ${name}?`}
        body="The applicant sees this reason. A rejected application cannot be approved later; a new registration is needed."
        reason
        reasonRequired
        reasonLabel="Reason for rejection"
        confirmLabel="Reject application"
        onConfirm={async (reason) => {
          await api(`/approvals/${a.id}/reject`, { body: { reason } });
          toast("Application rejected");
          reload();
        }}
      />
      <ConfirmDialog
        open={dialog === "return"}
        onClose={() => setDialog(null)}
        title={`Return application ${name} for correction?`}
        body="The application moves to Returned for correction. It comes back to this queue when it is resubmitted."
        reason
        reasonRequired
        reasonLabel="What needs correcting"
        confirmLabel="Return for correction"
        onConfirm={async (reason) => {
          await api(`/approvals/${a.id}/return`, { body: { reason } });
          toast("Application returned for correction");
          reload();
        }}
      />
    </>
  );
}
