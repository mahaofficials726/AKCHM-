"use client";
import { useParams, useRouter } from "next/navigation";
import { useEffect, useState } from "react";
import { MemberForm, cleanInput, memberToInput, validateMember } from "@/components/member";
import { useToast } from "@/components/overlay";
import { PageHeader, RequirePerm } from "@/components/shell";
import { Button, Card, ErrorState, Skeleton } from "@/components/ui";
import { ApiError, api, errMsg } from "@/lib/api";
import { useApi, useOptions } from "@/lib/hooks";
import type { Member, MemberInput } from "@/lib/types";

export default function EditMemberPage() {
  return (
    <RequirePerm code="members.update">
      <EditMember />
    </RequirePerm>
  );
}

function EditMember() {
  const { id } = useParams<{ id: string }>();
  const router = useRouter();
  const toast = useToast();
  const opts = useOptions();
  const { data: m, error, reload } = useApi<Member>(`/members/${id}`);
  const [v, setV] = useState<MemberInput | null>(null);
  const [orig, setOrig] = useState<MemberInput | null>(null);
  const [errors, setErrors] = useState<Record<string, string>>({});
  const [formErr, setFormErr] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    if (m && !v) {
      const i = memberToInput(m);
      setV(i);
      setOrig(i);
    }
  }, [m, v]);

  if (error && !m) return <Card><ErrorState error={error} onRetry={reload} /></Card>;
  if (!m || !v || !orig) return <div className="flex flex-col gap-4"><Skeleton className="h-8 w-72" /><Skeleton className="h-[600px] w-full" /></div>;

  async function save() {
    if (!v || !orig || !m) return;
    const e = validateMember(v, opts, { head: m.isHead });
    setErrors(e);
    setFormErr(null);
    if (Object.keys(e).length) {
      setFormErr("Some fields need attention. They are marked below.");
      return;
    }
    const clean = cleanInput(v, opts, "patch") as Record<string, unknown>;
    const before = cleanInput(orig, opts, "patch") as Record<string, unknown>;
    const patch: Record<string, unknown> = {};
    for (const k of new Set([...Object.keys(clean), ...Object.keys(before)])) {
      if (k === "isHead") continue;
      if (JSON.stringify(clean[k] ?? null) !== JSON.stringify(before[k] ?? null)) patch[k] = clean[k] ?? null;
    }
    if (!Object.keys(patch).length) {
      toast("No changes to save", "info");
      return;
    }
    setBusy(true);
    try {
      await api(`/members/${m.id}`, { method: "PATCH", body: patch });
      toast("Member details saved");
      router.push(`/members/${m.id}`);
    } catch (er) {
      if (er instanceof ApiError && Object.keys(er.fields).length) {
        setErrors(er.fields);
        setFormErr(er.message);
      } else setFormErr(errMsg(er));
    } finally {
      setBusy(false);
    }
  }

  return (
    <>
      <PageHeader
        title={`Edit ${m.fullName}`}
        crumbs={[{ label: "Member Management", href: "/members" }, { label: m.memberCode ?? m.applicationNo, href: `/members/${m.id}` }, { label: "Edit" }]}
        subtitle="All 22 registration fields. Sl No. and Member ID are assigned by the system and do not change. Changing the present place does not change an issued Member ID."
      />
      <form onSubmit={(e) => { e.preventDefault(); void save(); }}>
        <Card>
          <MemberForm value={v} onChange={(p) => setV((x) => ({ ...x!, ...p }))} errors={errors} head={m.isHead} existingAadhaar={m.aadhaar?.masked} />
        </Card>
        {formErr && <p role="alert" className="mt-4 rounded-lg bg-danger/10 px-4 py-3 text-sm text-danger">{formErr}</p>}
        <div className="sticky bottom-0 mt-4 flex justify-end gap-2 border-t border-line bg-bg/95 py-3 backdrop-blur">
          <Button onClick={() => router.push(`/members/${m.id}`)}>Cancel</Button>
          <Button type="submit" variant="primary" loading={busy}>Save changes</Button>
        </div>
      </form>
    </>
  );
}
