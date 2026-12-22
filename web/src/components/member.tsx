"use client";
import { useId, useState } from "react";
import { Eye, EyeOff, Upload } from "lucide-react";
import { api, errMsg } from "@/lib/api";
import { ageFrom, fmtDate, fmtDateTime, placeText, statusLabel, yesNo } from "@/lib/format";
import { useOptions } from "@/lib/hooks";
import type { Member, MemberInput, Opt, Options, Place } from "@/lib/types";
import { LocationPicker } from "./filters";
import { fileUrl } from "./org";
import { Checkbox, DL, Field, IdBadge, Input, Select, StatusBadge, Textarea, cx, inputCls } from "./ui";

/* ---------- Display: all 22 fields ---------- */
export function placeDL(prefix: string, p?: Place | null): [string, React.ReactNode][] {
  return [
    [`${prefix} district`, p?.district?.name],
    [`${prefix} taluk`, p?.taluk?.name],
    [`${prefix} gram panchayat`, p?.gramPanchayat?.name],
    [`${prefix} village`, p?.village?.name],
  ];
}

export function MemberFields({ m }: { m: Member }) {
  const sections: { title: string; items: [string, React.ReactNode][] }[] = [
    {
      title: "Identity",
      items: [
        ["1. Sl No.", <span key="s" className="num">{m.serialNo}</span>],
        ["10. Unique ID (Person ID)", m.memberCode ? <IdBadge value={m.memberCode} /> : <span className="text-muted">Issued on approval. Application {m.applicationNo}</span>],
        ["Family ID", m.family?.familyCode ? <IdBadge value={m.family.familyCode} /> : <span className="text-muted">Not issued</span>],
        ["Relationship to head", m.isHead ? "Self (family head)" : m.relationship?.label],
        ["2. Name", m.fullName],
        ["3. Father / husband name", m.fatherOrHusbandName],
        ["4. Phone no.", m.mobile ? `+91 ${m.mobile}` : null],
        ["5. Aadhaar no.", m.aadhaar ? <span key="a" className="num">{m.aadhaar.full ? m.aadhaar.full.replace(/(\d{4})(?=\d)/g, "$1 ") : m.aadhaar.masked}</span> : null],
        ["6. Gender", m.gender?.label],
        ["7. Caste", m.caste?.label],
        ["11. Date of birth / age", m.dateOfBirth ? `${fmtDate(m.dateOfBirth)} (${m.age ?? ageFrom(m.dateOfBirth)} years)` : null],
        ["12. Gotra / bedagu", m.gotraBedagu],
      ],
    },
    { title: "8. Native place", items: placeDL("Native", m.nativePlace) },
    { title: "9. Present residential place", items: placeDL("Present", m.presentPlace) },
    {
      title: "Education, work and marriage",
      items: [
        ["13. Qualification", m.education ? (m.education.code === "OTHER" && m.educationOther ? `Other: ${m.educationOther}` : m.education.label) : null],
        ["14. Job", m.occupation?.label],
        ["15. Marital status", m.maritalStatus?.label],
        ["16. Date of marriage", m.dateOfMarriage ? fmtDate(m.dateOfMarriage) : null],
      ],
    },
    {
      title: "Property and records",
      items: [
        ["17. Agriculture land", yesNo(m.agricultureLand)],
        ["18. Own site", yesNo(m.ownSite)],
        ["19. Own building", yesNo(m.ownBuilding)],
        ["20. RD no.", m.rdNumber],
        ["21. Postal address", m.postalAddress ? <span key="p" className="whitespace-pre-line">{m.postalAddress}</span> : null],
        ["22. Remarks", m.remarks ? <span key="r" className="whitespace-pre-line">{m.remarks}</span> : null],
      ],
    },
  ];
  return (
    <div className="flex flex-col divide-y divide-line">
      {sections.map((s) => (
        <section key={s.title} className="py-5 first:pt-0 last:pb-0">
          <h3 className="eyebrow mb-3">{s.title}</h3>
          <DL items={s.items} cols={s.items.length > 4 ? 3 : 2} />
        </section>
      ))}
    </div>
  );
}

export function RecordMeta({ m }: { m: Member }) {
  return (
    <DL
      cols={1}
      items={[
        ["Registration status", <StatusBadge key="s" status={m.status} />],
        ["Authorized status", m.status === "APPROVED" ? <StatusBadge key="a" status={m.authorizedStatus ?? "ACTIVE"} /> : "Applies after approval"],
        ...(m.archivedAt ? ([["Archived", fmtDateTime(m.archivedAt)]] as [string, React.ReactNode][]) : []),
        ["Application number", <span key="ap" className="num">{m.applicationNo}</span>],
        ["Channel", statusLabel(m.channel)],
        ["Submitted", fmtDateTime(m.submittedAt)],
        ["Approved", m.approvedAt ? `${fmtDateTime(m.approvedAt)}${m.approvedBy ? ` by ${m.approvedBy.name}` : ""}` : "—"],
        ["Registered by", m.createdBy?.name],
        ["Last updated", fmtDateTime(m.updatedAt)],
      ]}
    />
  );
}

export function MemberPhoto({ m, size = 72 }: { m: Pick<Member, "photoUrl" | "fullName">; size?: number }) {
  const src = fileUrl(m.photoUrl);
  const initials = m.fullName.split(/\s+/).map((s) => s[0]).slice(0, 2).join("").toUpperCase();
  return src ? (
    // eslint-disable-next-line @next/next/no-img-element
    <img src={src} alt={`Photo of ${m.fullName}`} className="rounded-2xl border border-line object-cover" style={{ width: size, height: size }} />
  ) : (
    <span className="flex items-center justify-center rounded-2xl bg-royal/10 font-display font-extrabold text-royal" style={{ width: size, height: size, fontSize: size / 3 }} aria-hidden>{initials}</span>
  );
}

/* ---------- Conversion ---------- */
export function memberToInput(m: Member): MemberInput {
  return {
    fullName: m.fullName,
    fatherOrHusbandName: m.fatherOrHusbandName,
    mobile: m.mobile ?? "",
    genderId: m.gender?.id ?? "",
    casteId: m.caste?.id ?? "",
    nativeDistrictId: m.nativePlace?.district?.id ?? "",
    nativeTalukId: m.nativePlace?.taluk?.id ?? "",
    nativeGramPanchayatId: m.nativePlace?.gramPanchayat?.id ?? "",
    nativeVillageName: m.nativePlace?.village?.name ?? "",
    presentDistrictId: m.presentPlace?.district?.id ?? "",
    presentTalukId: m.presentPlace?.taluk?.id ?? "",
    presentGramPanchayatId: m.presentPlace?.gramPanchayat?.id ?? "",
    presentVillageName: m.presentPlace?.village?.name ?? "",
    dateOfBirth: m.dateOfBirth ?? "",
    gotraBedagu: m.gotraBedagu ?? "",
    educationId: m.education?.id ?? "",
    educationOther: m.educationOther ?? "",
    occupationId: m.occupation?.id ?? "",
    maritalStatusId: m.maritalStatus?.id ?? "",
    dateOfMarriage: m.dateOfMarriage ?? "",
    agricultureLand: m.agricultureLand,
    ownSite: m.ownSite,
    ownBuilding: m.ownBuilding,
    rdNumber: m.rdNumber ?? "",
    postalAddress: m.postalAddress ?? "",
    remarks: m.remarks ?? "",
    relationshipId: m.relationship?.id ?? "",
    isHead: m.isHead,
  };
}

const OPTIONAL_IDS = ["nativeGramPanchayatId", "nativeVillageId", "presentGramPanchayatId", "presentVillageId", "educationId", "occupationId", "maritalStatusId", "relationshipId"] as const;

/** Cleans a form value for the API: empty strings become null/omitted, Aadhaar digits only. */
export function cleanInput(v: MemberInput, opts: Options | null, mode: "create" | "patch"): MemberInput {
  const out: Record<string, unknown> = {};
  for (const [k, val] of Object.entries(v)) {
    if (val === "" || val === undefined) {
      if (mode === "patch" && (OPTIONAL_IDS as readonly string[]).includes(k)) out[k] = null;
      else if (mode === "patch" && ["nativeVillageName", "presentVillageName", "gotraBedagu", "rdNumber", "postalAddress", "remarks", "educationOther", "mobile"].includes(k)) out[k] = null;
      continue;
    }
    out[k] = val;
  }
  if (typeof out.aadhaar === "string") out.aadhaar = (out.aadhaar as string).replace(/\D/g, "");
  const married = opts?.MARITAL_STATUS.find((o) => o.id === v.maritalStatusId)?.code === "MARRIED";
  if (!married) out.dateOfMarriage = null;
  const eduOther = opts?.EDUCATION.find((o) => o.id === v.educationId)?.code === "OTHER";
  if (!eduOther) delete out.educationOther;
  if (out.isHead) delete out.relationshipId;
  return out as MemberInput;
}

/* ---------- Client-side checks (server validation remains authoritative) ---------- */
const VERHOEFF_D = [[0,1,2,3,4,5,6,7,8,9],[1,2,3,4,0,6,7,8,9,5],[2,3,4,0,1,7,8,9,5,6],[3,4,0,1,2,8,9,5,6,7],[4,0,1,2,3,9,5,6,7,8],[5,9,8,7,6,0,4,3,2,1],[6,5,9,8,7,1,0,4,3,2],[7,6,5,9,8,2,1,0,4,3],[8,7,6,5,9,3,2,1,0,4],[9,8,7,6,5,4,3,2,1,0]];
const VERHOEFF_P = [[0,1,2,3,4,5,6,7,8,9],[1,5,7,6,2,8,3,0,9,4],[5,8,0,3,7,9,6,1,4,2],[8,9,1,6,0,4,3,5,2,7],[9,4,5,3,1,2,6,8,7,0],[4,2,8,6,5,7,3,9,0,1],[2,7,9,3,8,0,6,4,1,5],[7,0,4,6,9,1,3,2,5,8]];
export function verhoeff(num: string) {
  let c = 0;
  const d = num.split("").reverse().map(Number);
  for (let i = 0; i < d.length; i++) c = VERHOEFF_D[c][VERHOEFF_P[i % 8][d[i]]];
  return c === 0;
}

export function validateMember(v: MemberInput, opts: Options | null, { head, partial }: { head: boolean; partial?: boolean }): Record<string, string> {
  const e: Record<string, string> = {};
  const req = (k: keyof MemberInput, msg: string) => {
    if (!v[k]) e[k] = msg;
  };
  if (!partial) {
    if (!v.fullName || v.fullName.trim().length < 2) e.fullName = "Enter the full name (at least 2 letters).";
    if (!v.fatherOrHusbandName || v.fatherOrHusbandName.trim().length < 2) e.fatherOrHusbandName = "Enter the father's or husband's name.";
    req("genderId", "Select a gender.");
    req("casteId", "Select a caste.");
    req("dateOfBirth", "Enter the date of birth.");
    req("nativeDistrictId", "Select the native district.");
    req("nativeTalukId", "Select the native taluk.");
    req("presentDistrictId", "Select the present district.");
    req("presentTalukId", "Select the present taluk.");
    if (!head) req("relationshipId", "Select the relationship to the family head.");
    if (head && !v.mobile) e.mobile = "The family head needs a mobile number.";
  }
  if (v.mobile && !/^[6-9]\d{9}$/.test(v.mobile)) e.mobile = "Enter a 10-digit mobile number starting with 6, 7, 8 or 9.";
  const a = (v.aadhaar ?? "").replace(/\D/g, "");
  if (a && (a.length !== 12 || !verhoeff(a))) e.aadhaar = "This is not a valid 12-digit Aadhaar number. Check the digits.";
  if (v.dateOfBirth) {
    const age = ageFrom(v.dateOfBirth);
    if (age === null || v.dateOfBirth > new Date().toISOString().slice(0, 10)) e.dateOfBirth = "The date of birth cannot be in the future.";
    else if (age > 120) e.dateOfBirth = "Check the year: age cannot exceed 120.";
  }
  const married = opts?.MARITAL_STATUS.find((o) => o.id === v.maritalStatusId)?.code === "MARRIED";
  if (married && !v.dateOfMarriage) e.dateOfMarriage = "Enter the date of marriage for a married person.";
  const eduOther = opts?.EDUCATION.find((o) => o.id === v.educationId)?.code === "OTHER";
  if (eduOther && !v.educationOther?.trim()) e.educationOther = "Describe the qualification.";
  return e;
}

/* ---------- Form: all 22 fields ---------- */
const opt = (o?: Opt[]) => (o ?? []).map((x) => ({ value: x.id, label: x.label }));

export function AadhaarInput({ value, onChange, error, existingMasked }: { value: string; onChange: (v: string) => void; error?: string; existingMasked?: string | null }) {
  const id = useId();
  const [show, setShow] = useState(false);
  const digits = value.replace(/\D/g, "");
  const grouped = digits.replace(/(\d{4})(?=\d)/g, "$1 ");
  const masked = digits.length > 4 ? grouped.replace(/\d(?=[\d ]{5})/g, "X") : grouped;
  return (
    <Field label="5. Aadhaar no." id={id} error={error} help={existingMasked ? `On file: ${existingMasked}. Leave blank to keep it.` : "12 digits. Stored encrypted; only the last 4 digits are shown to most users."}>
      <div className="relative">
        <input
          id={id}
          inputMode="numeric"
          autoComplete="off"
          aria-invalid={!!error || undefined}
          className={cx(inputCls(!!error), "num pr-10 tracking-wide")}
          value={show ? grouped : masked}
          placeholder="XXXX XXXX XXXX"
          onChange={(e) => {
            // When masked, only accept appended/removed characters at the end.
            const raw = e.target.value;
            if (show) onChange(raw.replace(/\D/g, "").slice(0, 12));
            else {
              const newLen = raw.replace(/\s/g, "").length;
              if (newLen < digits.length) onChange(digits.slice(0, newLen));
              else onChange((digits + raw.replace(/[^\d]/g, "").slice(-(newLen - digits.length))).slice(0, 12));
            }
          }}
        />
        <button type="button" onClick={() => setShow((s) => !s)} aria-label={show ? "Hide Aadhaar number" : "Show Aadhaar number"} className="absolute top-1/2 right-2 -translate-y-1/2 rounded p-1 text-muted hover:text-ink">
          {show ? <EyeOff className="size-4" /> : <Eye className="size-4" />}
        </button>
      </div>
    </Field>
  );
}

export function MemberForm({
  value, onChange, errors = {}, head, showRelationship = true, existingAadhaar, sameAsNativeDefault,
}: {
  value: MemberInput; onChange: (patch: Partial<MemberInput>) => void; errors?: Record<string, string>; head: boolean;
  showRelationship?: boolean; existingAadhaar?: string | null; sameAsNativeDefault?: boolean;
}) {
  const o = useOptions();
  const [same, setSame] = useState(!!sameAsNativeDefault);
  const [uploading, setUploading] = useState(false);
  const [photoErr, setPhotoErr] = useState<string | null>(null);
  const [photoPreview, setPhotoPreview] = useState<string | null>(null);
  const married = o?.MARITAL_STATUS.find((x) => x.id === value.maritalStatusId)?.code === "MARRIED";
  const eduOther = o?.EDUCATION.find((x) => x.id === value.educationId)?.code === "OTHER";
  const age = ageFrom(value.dateOfBirth);
  const s = (k: keyof MemberInput) => (value[k] as string | undefined) ?? "";

  const copyNative = (v: MemberInput) => ({
    presentDistrictId: v.nativeDistrictId ?? "",
    presentTalukId: v.nativeTalukId ?? "",
    presentGramPanchayatId: v.nativeGramPanchayatId ?? "",
    presentVillageName: v.nativeVillageName ?? "",
  });

  return (
    <div className="flex flex-col gap-6">
      <section className="grid grid-cols-1 gap-4 md:grid-cols-2 xl:grid-cols-3">
        <h3 className="eyebrow md:col-span-2 xl:col-span-3">Personal details</h3>
        <Input label="2. Name" required value={s("fullName")} onChange={(e) => onChange({ fullName: e.target.value })} error={errors.fullName} autoComplete="off" />
        <Input label="3. Father / husband name" required value={s("fatherOrHusbandName")} onChange={(e) => onChange({ fatherOrHusbandName: e.target.value })} error={errors.fatherOrHusbandName} autoComplete="off" />
        <Input label="4. Phone no." prefix="+91" inputMode="numeric" required={head} help={head ? "Required for the family head" : "Optional"} value={s("mobile")} onChange={(e) => onChange({ mobile: e.target.value.replace(/\D/g, "").slice(0, 10) })} error={errors.mobile} />
        <AadhaarInput value={s("aadhaar")} onChange={(v) => onChange({ aadhaar: v })} error={errors.aadhaar} existingMasked={existingAadhaar} />
        <Select label="6. Gender" required placeholder="Select gender" options={opt(o?.GENDER)} value={s("genderId")} onChange={(e) => onChange({ genderId: e.target.value })} error={errors.genderId} />
        <Select label="7. Caste" required placeholder="Select caste" options={opt(o?.CASTE)} value={s("casteId")} onChange={(e) => onChange({ casteId: e.target.value })} error={errors.casteId} />
        <Input label="11. Date of birth" type="date" required max={new Date().toISOString().slice(0, 10)} value={s("dateOfBirth")} onChange={(e) => onChange({ dateOfBirth: e.target.value })} error={errors.dateOfBirth} help={age !== null ? `Age: ${age} years (calculated)` : "Age is calculated automatically"} />
        <Input label="12. Gotra / bedagu" value={s("gotraBedagu")} onChange={(e) => onChange({ gotraBedagu: e.target.value })} error={errors.gotraBedagu} />
        {showRelationship && !head && (
          <Select label="Relationship to family head" required placeholder="Select relationship" options={opt(o?.RELATIONSHIP.filter((r) => r.code !== "SELF"))} value={s("relationshipId")} onChange={(e) => onChange({ relationshipId: e.target.value })} error={errors.relationshipId} />
        )}
      </section>

      <section className="grid grid-cols-1 gap-5 lg:grid-cols-2">
        <div className="rounded-xl border border-line p-4">
          <LocationPicker legend="8. Native place" prefix="native" value={value as Record<string, string>} required={["District", "Taluk"]} errors={errors} villageText
            onChange={(p) => onChange(same ? { ...p, ...copyNative({ ...value, ...p }) } : p)} />
        </div>
        <div className="rounded-xl border border-line p-4">
          <div className="mb-2 flex flex-wrap items-center justify-between gap-2">
            <span className="text-[13px] font-semibold">9. Present residential place</span>
            <Checkbox label="Same as native place" checked={same} onChange={(e) => {
              setSame(e.target.checked);
              if (e.target.checked) onChange(copyNative(value));
            }} />
          </div>
          <LocationPicker legend="9. Present residential place" hideLegend prefix="present" value={value as Record<string, string>} required={["District", "Taluk"]} errors={errors} villageText disabled={same} onChange={(p) => onChange(p)} />
          {head && <p className="mt-2 text-xs text-muted">The family&apos;s location and Family ID use the head&apos;s present district and taluk.</p>}
        </div>
      </section>

      <section className="grid grid-cols-1 gap-4 md:grid-cols-2 xl:grid-cols-3">
        <h3 className="eyebrow md:col-span-2 xl:col-span-3">Education, work and marriage</h3>
        <Select label="13. Qualification" placeholder="Select qualification" options={opt(o?.EDUCATION)} value={s("educationId")} onChange={(e) => onChange({ educationId: e.target.value })} error={errors.educationId} />
        {eduOther && <Input label="Qualification (other)" required value={s("educationOther")} onChange={(e) => onChange({ educationOther: e.target.value })} error={errors.educationOther} />}
        <Select label="14. Job" placeholder="Select job" options={opt(o?.OCCUPATION)} value={s("occupationId")} onChange={(e) => onChange({ occupationId: e.target.value })} error={errors.occupationId} />
        <Select label="15. Marital status" placeholder="Select marital status" options={opt(o?.MARITAL_STATUS)} value={s("maritalStatusId")} onChange={(e) => {
          const isMarried = o?.MARITAL_STATUS.find((x) => x.id === e.target.value)?.code === "MARRIED";
          onChange({ maritalStatusId: e.target.value, ...(isMarried ? {} : { dateOfMarriage: "" }) });
        }} error={errors.maritalStatusId} />
        {married && <Input label="16. Date of marriage" type="date" required max={new Date().toISOString().slice(0, 10)} value={s("dateOfMarriage")} onChange={(e) => onChange({ dateOfMarriage: e.target.value })} error={errors.dateOfMarriage} />}
      </section>

      <section className="grid grid-cols-1 gap-4 md:grid-cols-2 xl:grid-cols-3">
        <h3 className="eyebrow md:col-span-2 xl:col-span-3">Property and records</h3>
        <div className="flex flex-wrap gap-x-6 gap-y-3 md:col-span-2 xl:col-span-3">
          <Checkbox label="17. Agriculture land" checked={!!value.agricultureLand} onChange={(e) => onChange({ agricultureLand: e.target.checked })} />
          <Checkbox label="18. Own site" checked={!!value.ownSite} onChange={(e) => onChange({ ownSite: e.target.checked })} />
          <Checkbox label="19. Own building" checked={!!value.ownBuilding} onChange={(e) => onChange({ ownBuilding: e.target.checked })} />
        </div>
        <Input label="20. RD no." value={s("rdNumber")} onChange={(e) => onChange({ rdNumber: e.target.value })} error={errors.rdNumber} />
        <Textarea label="21. Postal address" rows={3} value={s("postalAddress")} onChange={(e) => onChange({ postalAddress: e.target.value })} error={errors.postalAddress} className="md:col-span-1" />
        <Textarea label="22. Remarks" rows={3} value={s("remarks")} onChange={(e) => onChange({ remarks: e.target.value })} error={errors.remarks} />
      </section>

      <section className="flex flex-col gap-2">
        <h3 className="eyebrow">Photo (optional)</h3>
        <div className="flex items-center gap-3">
          {photoPreview && (
            // eslint-disable-next-line @next/next/no-img-element
            <img src={photoPreview} alt="Selected photo" className="size-16 rounded-xl border border-line object-cover" />
          )}
          <label className="inline-flex h-10 cursor-pointer items-center gap-2 rounded-[10px] border border-navy/25 px-4 text-sm font-semibold text-navy hover:border-navy focus-within:ring-2 focus-within:ring-royal">
            <Upload className="size-4" /> {uploading ? "Uploading…" : value.photo ? "Replace photo" : "Upload photo"}
            <input type="file" accept="image/jpeg,image/png,image/webp" className="sr-only" onChange={async (e) => {
              const f = e.target.files?.[0];
              if (!f) return;
              setPhotoErr(null);
              if (f.size > 2 * 1024 * 1024) return setPhotoErr("The photo is larger than 2 MB. Choose a smaller image.");
              setUploading(true);
              try {
                const fd = new FormData();
                fd.append("file", f);
                const r = await api<{ key: string; url: string }>("/uploads/photo", { form: fd });
                onChange({ photo: r.key });
                setPhotoPreview(URL.createObjectURL(f));
              } catch (er) {
                setPhotoErr(errMsg(er));
              } finally {
                setUploading(false);
              }
            }} />
          </label>
          <span className="text-xs text-muted">JPEG, PNG or WebP up to 2 MB</span>
        </div>
        {photoErr && <p role="alert" className="text-xs text-danger">{photoErr}</p>}
      </section>
    </div>
  );
}

/** Splits API field errors like `members.1.fullName` into per-member maps. */
export function splitMemberErrors(fields: Record<string, string>): { top: Record<string, string>; members: Record<number, Record<string, string>> } {
  const top: Record<string, string> = {};
  const members: Record<number, Record<string, string>> = {};
  for (const [k, v] of Object.entries(fields)) {
    const m = /^members\.(\d+)\.(.+)$/.exec(k);
    if (m) (members[Number(m[1])] ??= {})[m[2]] = v;
    else top[k] = v;
  }
  return { top, members };
}

export function placeShort(p?: Place | null) {
  return placeText(p);
}
