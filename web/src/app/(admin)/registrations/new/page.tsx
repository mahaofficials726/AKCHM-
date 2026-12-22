"use client";
import Link from "next/link";
import { useEffect, useState } from "react";
import { CheckCircle2, ChevronDown, Plus, Save, Trash2, UserPlus } from "lucide-react";
import { DataTable } from "@/components/data-table";
import { MemberForm, cleanInput, splitMemberErrors, validateMember } from "@/components/member";
import { useToast } from "@/components/overlay";
import { PageHeader, RequirePerm } from "@/components/shell";
import { Button, Card, Checkbox, Collapse, ErrorState, IdBadge, Input, Skeleton, StatusBadge, cx } from "@/components/ui";
import { ApiError, api, errMsg } from "@/lib/api";
import { useAuth } from "@/lib/auth";
import { ageFrom } from "@/lib/format";
import { useApi, useDebounced, useOptions } from "@/lib/hooks";
import type { Member, MemberInput, Paged } from "@/lib/types";

type FamilyHit = { id: string; familyCode: string | null; familySerial: number | null; headName: string; memberCount: number; district: { name: string } | null; taluk: { name: string } | null; gramPanchayat: { name: string } | null; village: { name: string } | null; status: string };
type Draft = { id: string; title: string | null; familyId: string | null; payload: { familyId: string | null; members: MemberInput[]; familyLabel?: string } };
type Result = { family: { id: string; familyCode: string | null; familySerial: number | null }; members: Member[]; directlyApproved: boolean };

const STEPS = ["Family", "People", "Review and submit"];

export default function NewRegistrationPage() {
  return (
    <RequirePerm code="registrations.create">
      <Wizard />
    </RequirePerm>
  );
}

function Wizard() {
  const toast = useToast();
  const { can } = useAuth();
  const opts = useOptions();
  const [step, setStep] = useState(0);
  const [mode, setMode] = useState<"new" | "existing">("new");
  const [family, setFamily] = useState<FamilyHit | null>(null);
  const [members, setMembers] = useState<MemberInput[]>([{ isHead: true }]);
  const [open, setOpen] = useState(0);
  const [errors, setErrors] = useState<Record<number, Record<string, string>>>({});
  const [topErr, setTopErr] = useState<string | null>(null);
  const [draftId, setDraftId] = useState<string | null>(null);
  const [title, setTitle] = useState("");
  const [direct, setDirect] = useState(false);
  const [busy, setBusy] = useState<null | "draft" | "submit">(null);
  const [result, setResult] = useState<Result | null>(null);
  const [loadingDraft, setLoadingDraft] = useState(false);
  const canDirect = can("registrations.directApproval");

  useEffect(() => {
    setDirect(canDirect);
  }, [canDirect]);

  useEffect(() => {
    const id = new URLSearchParams(window.location.search).get("draft");
    if (!id) return;
    setLoadingDraft(true);
    api<Draft>(`/registrations/drafts/${id}`)
      .then(async (d) => {
        setDraftId(d.id);
        setTitle(d.title ?? "");
        const ms = d.payload?.members?.length ? d.payload.members : [{ isHead: !d.familyId }];
        setMembers(ms);
        const fid = d.payload?.familyId ?? d.familyId;
        if (fid) {
          setMode("existing");
          const r = await api<Paged<FamilyHit>>("/registrations/families/search", { query: { q: "", pageSize: 200 } }).catch(() => null);
          setFamily(r?.items.find((f) => f.id === fid) ?? { id: fid, familyCode: null, familySerial: null, headName: d.payload.familyLabel ?? "Selected family", memberCount: 0, district: null, taluk: null, gramPanchayat: null, village: null, status: "" });
        }
        setStep(1);
      })
      .catch((e) => toast(errMsg(e), "error"))
      .finally(() => setLoadingDraft(false));
  }, [toast]);

  const isNew = mode === "new";
  const fixHeads = (ms: MemberInput[]) => ms.map((m, i) => ({ ...m, isHead: isNew && i === 0 }));

  function validateAll() {
    const all: Record<number, Record<string, string>> = {};
    members.forEach((m, i) => {
      const e = validateMember(m, opts, { head: isNew && i === 0 });
      if (Object.keys(e).length) all[i] = e;
    });
    setErrors(all);
    const first = Object.keys(all)[0];
    if (first !== undefined) setOpen(Number(first));
    return !Object.keys(all).length;
  }

  async function saveDraft() {
    setBusy("draft");
    setTopErr(null);
    const body = { title: title || members[0]?.fullName || "Untitled draft", familyId: isNew ? null : family?.id, members: fixHeads(members), familyLabel: family?.headName };
    try {
      const d = draftId ? await api<Draft>(`/registrations/drafts/${draftId}`, { method: "PUT", body }) : await api<Draft>("/registrations/drafts", { body });
      setDraftId(d.id);
      window.history.replaceState(null, "", `?draft=${d.id}`);
      toast("Draft saved");
    } catch (e) {
      setTopErr(errMsg(e));
    } finally {
      setBusy(null);
    }
  }

  async function submit() {
    if (!validateAll()) {
      setStep(1);
      setTopErr("Some person details need attention. They are marked in the form.");
      return;
    }
    setBusy("submit");
    setTopErr(null);
    const payload = {
      familyId: isNew ? null : family?.id,
      members: fixHeads(members).map((m) => cleanInput(m, opts, "create")),
      ...(canDirect ? { directApproval: direct } : {}),
    };
    try {
      // The current form is submitted; draftId makes the server delete the draft on success.
      const r = await api<Result>("/registrations", { body: { ...payload, ...(draftId ? { draftId } : {}) } });
      setResult(r);
      toast(r.directlyApproved ? "Registration saved and approved" : "Registration submitted for approval");
    } catch (e) {
      if (e instanceof ApiError && Object.keys(e.fields).length) {
        const { top, members: me } = splitMemberErrors(e.fields);
        setErrors(me);
        const first = Object.keys(me)[0];
        if (first !== undefined) setOpen(Number(first));
        setStep(1);
        setTopErr([e.message, ...Object.values(top)].join(" "));
      } else setTopErr(errMsg(e));
    } finally {
      setBusy(null);
    }
  }

  if (loadingDraft) return <div className="flex flex-col gap-4"><Skeleton className="h-8 w-72" /><Skeleton className="h-96 w-full" /></div>;
  if (result) return <Done result={result} onAnother={() => { window.location.href = "/registrations/new"; }} />;

  return (
    <>
      <PageHeader
        title={draftId ? "Resume registration" : "New registration"}
        crumbs={[{ label: "Registrations", href: "/registrations" }, { label: "New registration" }]}
        actions={<Button icon={<Save className="size-4" />} loading={busy === "draft"} onClick={saveDraft}>Save draft</Button>}
      />
      <ol className="mb-5 flex flex-wrap gap-2" aria-label="Registration steps">
        {STEPS.map((s, i) => (
          <li key={s}>
            <button
              type="button"
              aria-current={i === step ? "step" : undefined}
              disabled={i > 0 && mode === "existing" && !family}
              onClick={() => setStep(i)}
              className={cx("flex items-center gap-2 rounded-full border px-3 py-1.5 text-sm font-semibold disabled:opacity-50", i === step ? "border-navy bg-navy text-white" : i < step ? "border-royal/30 bg-royal/8 text-royal" : "border-line bg-white text-muted")}
            >
              <span className="num flex size-5 items-center justify-center rounded-full bg-white/20 text-xs">{i + 1}</span>{s}
            </button>
          </li>
        ))}
      </ol>

      {topErr && <p role="alert" className="mb-4 rounded-lg bg-danger/10 px-4 py-3 text-sm text-danger">{topErr}</p>}

      {step === 0 && (
        <Card title="Family">
          <div className="mb-5 grid grid-cols-1 gap-3 sm:grid-cols-2" role="radiogroup" aria-label="Family">
            {(["new", "existing"] as const).map((m) => (
              <label key={m} className={cx("flex cursor-pointer gap-3 rounded-xl border p-4", mode === m ? "border-royal bg-royal/5" : "border-line")}>
                <input type="radio" name="fmode" className="mt-1 accent-navy" checked={mode === m} onChange={() => {
                  setMode(m);
                  setMembers((ms) => ms.map((x, i) => ({ ...x, isHead: m === "new" && i === 0 })));
                }} />
                <span>
                  <span className="block font-semibold">{m === "new" ? "Create a new family" : "Add to an existing family"}</span>
                  <span className="block text-sm text-muted">{m === "new" ? "The first person you enter is the family head." : "Search by Family ID, head name, person name, mobile or Person ID."}</span>
                </span>
              </label>
            ))}
          </div>
          {mode === "existing" && <FamilyPicker selected={family} onSelect={setFamily} />}
          <div className="mt-5 flex justify-end">
            <Button variant="primary" disabled={mode === "existing" && !family} onClick={() => setStep(1)}>Continue to people</Button>
          </div>
        </Card>
      )}

      {step === 1 && (
        <div className="flex flex-col gap-4">
          {!isNew && family && (
            <p className="rounded-xl border border-line bg-white px-4 py-3 text-sm">Adding to family {family.familyCode ? <IdBadge value={family.familyCode} /> : null} headed by <strong>{family.headName}</strong></p>
          )}
          {members.map((m, i) => {
            const head = isNew && i === 0;
            const errs = errors[i] ?? {};
            const expanded = open === i;
            return (
              <section key={i} className={cx("rounded-2xl border bg-white transition-colors duration-200", Object.keys(errs).length ? "border-danger/40" : "border-line")}>
                <header className="flex items-center gap-3 px-5 py-3.5">
                  <button type="button" className="flex flex-1 items-center gap-3 text-left" aria-expanded={expanded} onClick={() => setOpen(expanded ? -1 : i)}>
                    <span className="num flex size-7 items-center justify-center rounded-full bg-royal/10 text-sm font-bold text-royal">{i + 1}</span>
                    <span>
                      <span className="block font-semibold">{m.fullName || (head ? "Family head" : `Person ${i + 1}`)}</span>
                      <span className="block text-xs text-muted">{head ? "Family head" : "Person in the family"}{m.dateOfBirth ? `, ${ageFrom(m.dateOfBirth)} years` : ""}{Object.keys(errs).length ? `. ${Object.keys(errs).length} field(s) need attention` : ""}</span>
                    </span>
                    <ChevronDown className={cx("ml-auto size-4 text-muted transition-transform duration-200 ease-[var(--ease-out)]", expanded && "rotate-180")} />
                  </button>
                  {members.length > 1 && !head && (
                    <Button size="sm" variant="text" icon={<Trash2 className="size-4" />} onClick={() => {
                      setMembers((ms) => ms.filter((_, j) => j !== i));
                      setErrors({});
                    }}>Remove</Button>
                  )}
                </header>
                <Collapse open={expanded}>
                  <div className="border-t border-line p-5">
                    <MemberForm head={head} value={m} errors={errs} onChange={(p) => setMembers((ms) => ms.map((x, j) => (j === i ? { ...x, ...p } : x)))} />
                  </div>
                </Collapse>
              </section>
            );
          })}
          <div className="flex flex-wrap justify-between gap-2">
            <Button icon={<UserPlus className="size-4" />} onClick={() => {
              const h = members[0];
              // Pre-fill the family's places from the first member to save typing.
              setMembers((ms) => [...ms, {
                isHead: false,
                nativeDistrictId: h?.nativeDistrictId, nativeTalukId: h?.nativeTalukId, nativeGramPanchayatId: h?.nativeGramPanchayatId, nativeVillageName: h?.nativeVillageName,
                presentDistrictId: h?.presentDistrictId, presentTalukId: h?.presentTalukId, presentGramPanchayatId: h?.presentGramPanchayatId, presentVillageName: h?.presentVillageName,
                casteId: h?.casteId, postalAddress: h?.postalAddress,
              }]);
              setOpen(members.length);
            }}>Add another person</Button>
            <div className="flex gap-2">
              <Button onClick={() => setStep(0)}>Back</Button>
              <Button variant="primary" onClick={() => {
                if (validateAll()) {
                  setTopErr(null);
                  setStep(2);
                } else setTopErr("Some person details need attention. They are marked in the form.");
              }}>Review registration</Button>
            </div>
          </div>
        </div>
      )}

      {step === 2 && (
        <Card title="Review and submit">
          <Input label="Draft title (optional)" value={title} onChange={(e) => setTitle(e.target.value)} help="Shown in the drafts list if you save before submitting." className="max-w-md" />
          <div className="mt-5">
            <DataTable
              label="People to register"
              rowKey={(m) => String(members.indexOf(m))}
              rows={members}
              maxHeight="none"
              columns={[
                { key: "n", header: "#", cell: (m) => members.indexOf(m) + 1 },
                { key: "name", header: "Name", cell: (m) => <span className="font-semibold">{m.fullName}</span> },
                { key: "rel", header: "Relationship", cell: (m) => (isNew && members.indexOf(m) === 0 ? "Family head" : opts?.RELATIONSHIP.find((r) => r.id === m.relationshipId)?.label ?? "—") },
                { key: "gender", header: "Gender", cell: (m) => opts?.GENDER.find((r) => r.id === m.genderId)?.label ?? "—" },
                { key: "age", header: "Age", align: "right", cell: (m) => ageFrom(m.dateOfBirth) ?? "—" },
                { key: "mobile", header: "Mobile", cell: (m) => m.mobile || "—" },
              ]}
            />
          </div>
          <div className="mt-5 rounded-xl border border-line p-4">
            {canDirect ? (
              <Checkbox label={<span><strong>Approve directly.</strong> Person IDs are issued now and approval history records it. Untick to send to Approvals.</span>} checked={direct} onChange={(e) => setDirect(e.target.checked)} />
            ) : (
              <p className="text-sm text-muted">This registration goes to Approvals. Person IDs are issued when it is approved.</p>
            )}
          </div>
          <div className="mt-5 flex justify-end gap-2">
            <Button onClick={() => setStep(1)}>Back</Button>
            <Button variant="primary" loading={busy === "submit"} onClick={submit}>{canDirect && direct ? "Register and approve" : "Submit for approval"}</Button>
          </div>
        </Card>
      )}
    </>
  );
}

function FamilyPicker({ selected, onSelect }: { selected: FamilyHit | null; onSelect: (f: FamilyHit) => void }) {
  const [q, setQ] = useState("");
  const dq = useDebounced(q);
  const { data, error, loading, reload } = useApi<Paged<FamilyHit>>(dq.length >= 2 ? "/registrations/families/search" : null, { q: dq, pageSize: 20 });
  return (
    <div className="flex flex-col gap-3">
      <Input label="Find family" type="search" placeholder="Family ID, head name, person name, mobile or Person ID" value={q} onChange={(e) => setQ(e.target.value)} help="Type at least 2 characters" />
      {error ? <ErrorState error={error} onRetry={reload} /> : dq.length >= 2 && (
        <DataTable
          label="Matching families"
          rowKey={(f) => f.id}
          rows={data?.items}
          loading={loading}
          maxHeight="320px"
          onRowClick={onSelect}
          columns={[
            { key: "sel", header: "", cell: (f) => <input type="radio" name="family" aria-label={`Select family of ${f.headName}`} className="accent-navy" checked={selected?.id === f.id} onChange={() => onSelect(f)} /> },
            { key: "code", header: "Family ID", cell: (f) => <IdBadge value={f.familyCode} /> },
            { key: "head", header: "Head", cell: (f) => <span className="font-semibold">{f.headName}</span> },
            { key: "count", header: "People", align: "right", cell: (f) => f.memberCount },
            { key: "place", header: "Location", cell: (f) => [f.village?.name, f.taluk?.name, f.district?.name].filter(Boolean).join(", ") || "—" },
            { key: "status", header: "Status", cell: (f) => <StatusBadge status={f.status} /> },
          ]}
        />
      )}
      {selected && <p className="text-sm">Selected: <strong>{selected.headName}</strong> {selected.familyCode && <IdBadge value={selected.familyCode} />}</p>}
    </div>
  );
}

function Done({ result, onAnother }: { result: Result; onAnother: () => void }) {
  return (
    <>
      <PageHeader title="Registration saved" crumbs={[{ label: "Registrations", href: "/registrations" }, { label: "Saved" }]} />
      <Card>
        <div className="mb-5 flex items-start gap-3">
          <CheckCircle2 className="mt-0.5 size-6 text-success" />
          <div>
            <p className="font-semibold">{result.directlyApproved ? "Registration approved. Person IDs issued." : "Registration submitted. It is waiting in Approvals."}</p>
            <p className="text-sm text-muted">Serial numbers are assigned automatically. {result.family.familyCode ? <>Family ID <IdBadge value={result.family.familyCode} /></> : "The Family ID is issued when the first person is approved."}</p>
          </div>
        </div>
        <DataTable
          label="Registered people"
          rowKey={(m) => m.id}
          rows={result.members}
          maxHeight="none"
          columns={[
            { key: "serialNo", header: "Sl no.", align: "right", cell: (m) => <span data-testid="serial-no" className="num font-semibold">{m.serialNo}</span> },
            { key: "applicationNo", header: "Application", cell: (m) => <span className="num">{m.applicationNo}</span> },
            { key: "name", header: "Name", cell: (m) => <span className="font-semibold">{m.fullName}</span> },
            { key: "code", header: "Person ID", cell: (m) => <IdBadge value={m.memberCode} placeholder="Issued on approval" /> },
            { key: "status", header: "Status", cell: (m) => <StatusBadge status={m.status} /> },
          ]}
        />
        <div className="mt-5 flex flex-wrap justify-end gap-2">
          <Link href="/registrations" className="inline-flex h-10 items-center rounded-[10px] border border-navy/25 px-4 text-sm font-semibold text-navy">Registration history</Link>
          <Button variant="primary" icon={<Plus className="size-4" />} onClick={onAnother}>Start another registration</Button>
        </div>
      </Card>
    </>
  );
}
