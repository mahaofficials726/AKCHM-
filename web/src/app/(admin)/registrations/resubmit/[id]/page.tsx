"use client";
import { useParams, useRouter } from "next/navigation";
import { useEffect, useState } from "react";
import { MemberForm, cleanInput, memberToInput, validateMember } from "@/components/member";
import { useToast } from "@/components/overlay";
import { PageHeader, RequirePerm } from "@/components/shell";
import { Button, Card, ErrorState, Skeleton } from "@/components/ui";
import { ApiError, api, errMsg } from "@/lib/api";
import { useAuth } from "@/lib/auth";
import { useApi, useOptions } from "@/lib/hooks";
import type { Member, MemberInput } from "@/lib/types";

export default function ResubmitPage() {
  return (
    <RequirePerm code="registrations.update">
      <Resubmit />
    </RequirePerm>
  );
}

function Resubmit() {
  const { id } = useParams<{ id: string }>();
  const { can } = useAuth();
  const router = useRouter();
  const toast = useToast();
  const opts = useOptions();
  const { data: m, error, reload } = useApi<Member>(can("approvals.read") ? `/approvals/${id}` : `/members/${id}`);
  const [v, setV] = useState<MemberInput | null>(null);
  const [errors, setErrors] = useState<Record<string, string>>({});
  const [err, setErr] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  useEffect(() => {
    if (m && !v) setV(memberToInput(m));
  }, [m, v]);

  if (error && !m) return <Card><ErrorState error={error} onRetry={reload} /></Card>;
  if (!m || !v) return <Skeleton className="h-96 w-full" />;

  return (
    <>
      <PageHeader
        title={`Correct ${m.fullName}`}
        crumbs={[{ label: "Registrations", href: "/registrations" }, { label: m.applicationNo }]}
        subtitle={m.status === "CORRECTION_REQUESTED" ? "Fix the details below and resubmit. The application returns to the approval queue." : "Only applications returned for correction can be resubmitted."}
      />
      {m.lastDecision?.reason && (
        <div className="mb-4 rounded-2xl border border-warning/30 bg-warning/8 px-5 py-3 text-sm"><strong>Requested correction:</strong> {m.lastDecision.reason}</div>
      )}
      <form onSubmit={async (e) => {
        e.preventDefault();
        const ve = validateMember(v, opts, { head: m.isHead });
        setErrors(ve);
        if (Object.keys(ve).length) return setErr("Some fields need attention. They are marked below.");
        setBusy(true);
        setErr(null);
        try {
          const body = cleanInput(v, opts, "patch") as Record<string, unknown>;
          delete body.isHead;
          await api(`/registrations/${m.id}/resubmit`, { body });
          toast("Application resubmitted for approval");
          router.push("/registrations");
        } catch (er) {
          if (er instanceof ApiError) setErrors(er.fields);
          setErr(errMsg(er));
        } finally {
          setBusy(false);
        }
      }}>
        <Card><MemberForm value={v} onChange={(p) => setV((x) => ({ ...x!, ...p }))} errors={errors} head={m.isHead} existingAadhaar={m.aadhaar?.masked} /></Card>
        {err && <p role="alert" className="mt-4 rounded-lg bg-danger/10 px-4 py-3 text-sm text-danger">{err}</p>}
        <div className="mt-4 flex justify-end gap-2">
          <Button onClick={() => router.push("/registrations")}>Cancel</Button>
          <Button type="submit" variant="primary" loading={busy} disabled={m.status !== "CORRECTION_REQUESTED"}>Resubmit application</Button>
        </div>
      </form>
    </>
  );
}
