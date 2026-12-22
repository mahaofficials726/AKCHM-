"use client";
import { useEffect, useId, useRef, useState } from "react";
import { ChevronDown, Search, SlidersHorizontal, X } from "lucide-react";
import { fetchLocations, useOptions } from "@/lib/hooks";
import type { Opt, Ref } from "@/lib/types";
import { Drawer } from "./overlay";
import { Button, Field, Input, Select, YesNo, cx, inputCls } from "./ui";

export type Filters = Record<string, string>;

/* ---------- Location picker ---------- */
type Level = "District" | "Taluk" | "GramPanchayat" | "Village";
const LEVELS: Level[] = ["District", "Taluk", "GramPanchayat", "Village"];
const LABEL: Record<Level, string> = { District: "District", Taluk: "Taluk", GramPanchayat: "Gram panchayat", Village: "Village" };
const KIND = { District: "districts", Taluk: "taluks", GramPanchayat: "gram-panchayats", Village: "villages" } as const;

export function locKey(prefix: string, l: Level) {
  return prefix ? `${prefix}${l}Id` : `${l[0].toLowerCase()}${l.slice(1)}Id`;
}

/**
 * Cascading District → Taluk → Gram panchayat → Village.
 * `prefix` "" gives districtId…, "native" gives nativeDistrictId…, "present" gives presentDistrictId….
 */
export function LocationPicker({
  prefix = "", value, onChange, required = [], errors = {}, legend, depth = 4, disabled, hideLegend, villageText,
}: {
  /** Village is typed as free text into `${prefix}VillageName` instead of picked from a list. */
  villageText?: boolean;
  hideLegend?: boolean; prefix?: string; value: Record<string, string | undefined | null>; onChange: (patch: Record<string, string>) => void;
  required?: Level[]; errors?: Record<string, string>; legend?: string; depth?: 2 | 3 | 4; disabled?: boolean;
}) {
  const levels = LEVELS.slice(0, depth);
  const [lists, setLists] = useState<Record<Level, Ref[]>>({ District: [], Taluk: [], GramPanchayat: [], Village: [] });
  const [err, setErr] = useState<string | null>(null);
  const ids = levels.map((l) => value[locKey(prefix, l)] ?? "");

  useEffect(() => {
    let live = true;
    (async () => {
      try {
        const next: Record<Level, Ref[]> = { District: [], Taluk: [], GramPanchayat: [], Village: [] };
        next.District = await fetchLocations("districts");
        for (let i = 1; i < levels.length; i++) {
          if (!ids[i - 1] || (villageText && levels[i] === "Village")) break;
          next[levels[i]] = await fetchLocations(KIND[levels[i]], ids[i - 1]);
        }
        if (live) setLists(next);
      } catch (e) {
        if (live) setErr((e as Error).message);
      }
    })();
    return () => {
      live = false;
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [ids.join("|")]);

  const set = (i: number, v: string) => {
    const patch: Record<string, string> = { [locKey(prefix, levels[i])]: v };
    for (let j = i + 1; j < levels.length; j++) patch[locKey(prefix, levels[j])] = "";
    // A typed village name survives a change of gram panchayat, but not of district or taluk.
    if (villageText && i < 2) patch[`${prefix}VillageName`] = "";
    onChange(patch);
  };

  return (
    <fieldset className="min-w-0">
      {legend && <legend className={cx("mb-2 text-[13px] font-semibold", hideLegend && "sr-only")}>{legend}</legend>}
      <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
        {levels.map((l, i) => villageText && l === "Village" ? (
          <Input
            key={l}
            label={LABEL[l]}
            required={required.includes(l)}
            disabled={disabled || !ids[i - 1]}
            value={value[`${prefix}VillageName`] ?? ""}
            onChange={(e) => onChange({ [`${prefix}VillageName`]: e.target.value })}
            placeholder={!ids[i - 1] ? `Select ${LABEL[levels[i - 1]].toLowerCase()} first` : "Type the village name"}
            maxLength={120}
            autoComplete="off"
            error={errors[`${prefix}VillageName`] ?? errors[locKey(prefix, l)]}
          />
        ) : (
          <Select
            key={l}
            label={LABEL[l]}
            required={required.includes(l)}
            disabled={disabled || (i > 0 && !ids[i - 1])}
            value={ids[i]}
            onChange={(e) => set(i, e.target.value)}
            placeholder={i > 0 && !ids[i - 1] ? `Select ${LABEL[levels[i - 1]].toLowerCase()} first` : `Any ${LABEL[l].toLowerCase()}`}
            options={lists[l].map((o) => ({ value: o.id, label: o.name }))}
            error={errors[locKey(prefix, l)]}
          />
        ))}
      </div>
      {err && <p className="mt-1 text-xs text-danger">Locations could not be loaded: {err}</p>}
    </fieldset>
  );
}

/* ---------- Multi select ---------- */
export function MultiSelect({ label, options, value, onChange }: { label: string; options: { value: string; label: string }[]; value: string[]; onChange: (v: string[]) => void }) {
  const [open, setOpen] = useState(false);
  const ref = useRef<HTMLDivElement>(null);
  const id = useId();
  useEffect(() => {
    const h = (e: MouseEvent) => !ref.current?.contains(e.target as Node) && setOpen(false);
    document.addEventListener("mousedown", h);
    return () => document.removeEventListener("mousedown", h);
  }, []);
  const text = value.length === 0 ? "Any" : options.filter((o) => value.includes(o.value)).map((o) => o.label).join(", ");
  return (
    <Field label={label} id={id}>
      <div ref={ref} className="relative">
        <button id={id} type="button" aria-haspopup="listbox" aria-expanded={open} onClick={() => setOpen((o) => !o)} onKeyDown={(e) => e.key === "Escape" && setOpen(false)} className={cx(inputCls(), "flex items-center justify-between text-left")}>
          <span className={cx("truncate", !value.length && "text-muted")}>{text}</span>
          <ChevronDown className={cx("size-4 shrink-0 text-muted transition-transform duration-200", open && "rotate-180")} />
        </button>
        {open && (
          <div role="listbox" aria-multiselectable="true" className="anim-pop-left absolute z-30 mt-1 max-h-64 w-full overflow-auto rounded-xl border border-line bg-white p-1 shadow-[var(--shadow-raised)]">
            {options.map((o) => {
              const on = value.includes(o.value);
              return (
                <label key={o.value} role="option" aria-selected={on} className="flex cursor-pointer items-center gap-2 rounded-lg px-2 py-1.5 text-sm transition-colors duration-150 hover:bg-bg">
                  <input type="checkbox" className="size-4 accent-navy" checked={on} onChange={() => onChange(on ? value.filter((v) => v !== o.value) : [...value, o.value])} />
                  {o.label}
                </label>
              );
            })}
          </div>
        )}
      </div>
    </Field>
  );
}

/* ---------- Range controls ---------- */
export function RangeFilter({ label, from, to, onChange, type = "date" }: { label: string; from: string; to: string; onChange: (from: string, to: string) => void; type?: "date" | "number" }) {
  return (
    <fieldset>
      <legend className="mb-1.5 text-[13px] font-semibold">{label}</legend>
      <div className="flex items-center gap-2">
        <input aria-label={`${label} from`} type={type} min={type === "number" ? 0 : undefined} max={type === "number" ? 120 : undefined} placeholder="From" className={inputCls()} value={from} onChange={(e) => onChange(e.target.value, to)} />
        <span className="text-muted">to</span>
        <input aria-label={`${label} to`} type={type} min={type === "number" ? 0 : undefined} max={type === "number" ? 120 : undefined} placeholder="To" className={inputCls()} value={to} onChange={(e) => onChange(from, e.target.value)} />
      </div>
    </fieldset>
  );
}

export const AgeRange = (p: { from: string; to: string; onChange: (a: string, b: string) => void }) => <RangeFilter label="Age range" type="number" {...p} />;

/* ---------- Common member filters (doc 11 §4) ---------- */
export type FilterGroup = "identity" | "personal" | "location" | "property" | "registration" | "sensitive";

const optList = (o?: Opt[]) => (o ?? []).map((x) => ({ value: x.id, label: x.label }));

export function MemberFilterFields({
  f, set, groups = ["identity", "personal", "location", "property", "registration"], statusOptions, statusKey = "status",
}: {
  f: Filters; set: (patch: Filters) => void; groups?: FilterGroup[]; statusOptions?: { value: string; label: string }[]; statusKey?: string;
}) {
  const o = useOptions();
  const multi = (k: string) => (f[k] ? f[k].split(",") : []);
  const has = (g: FilterGroup) => groups.includes(g);
  const yn = (k: string) => (f[k] === "true" ? true : f[k] === "false" ? false : null);
  return (
    <div className="flex flex-col gap-6">
      {has("identity") && (
        <section className="grid grid-cols-1 gap-3 sm:grid-cols-2">
          <h3 className="eyebrow sm:col-span-2">Identity</h3>
          <Input label="Sl No." inputMode="numeric" value={f.serialNo ?? ""} onChange={(e) => set({ serialNo: e.target.value.replace(/\D/g, "") })} />
          <Input label="Person ID" value={f.memberCode ?? ""} onChange={(e) => set({ memberCode: e.target.value })} />
          <Input label="Family ID" value={f.familyCode ?? ""} onChange={(e) => set({ familyCode: e.target.value })} />
          <Input label="Application number" value={f.applicationNo ?? ""} onChange={(e) => set({ applicationNo: e.target.value })} />
          <Input label="Full name" value={f.fullName ?? ""} onChange={(e) => set({ fullName: e.target.value })} />
          <Input label="Father's / husband's name" value={f.fatherOrHusbandName ?? ""} onChange={(e) => set({ fatherOrHusbandName: e.target.value })} />
          <Input label="Mobile number" inputMode="numeric" value={f.mobile ?? ""} onChange={(e) => set({ mobile: e.target.value.replace(/\D/g, "").slice(0, 10) })} />
          {has("sensitive") && (
            <Input label="Aadhaar number" inputMode="numeric" help="Full 12 digits, exact match" value={f.aadhaar ?? ""} onChange={(e) => set({ aadhaar: e.target.value.replace(/\D/g, "").slice(0, 12) })} />
          )}
        </section>
      )}
      {has("personal") && (
        <section className="grid grid-cols-1 gap-3 sm:grid-cols-2">
          <h3 className="eyebrow sm:col-span-2">Personal</h3>
          <MultiSelect label="Gender" options={optList(o?.GENDER)} value={multi("genderId")} onChange={(v) => set({ genderId: v.join(",") })} />
          <MultiSelect label="Caste / category" options={optList(o?.CASTE)} value={multi("casteId")} onChange={(v) => set({ casteId: v.join(",") })} />
          <div className="sm:col-span-2"><AgeRange from={f.ageMin ?? ""} to={f.ageMax ?? ""} onChange={(a, b) => set({ ageMin: a, ageMax: b })} /></div>
          <div className="sm:col-span-2"><RangeFilter label="Date of birth" from={f.dobFrom ?? ""} to={f.dobTo ?? ""} onChange={(a, b) => set({ dobFrom: a, dobTo: b })} /></div>
          <Input label="Gotra / bedagu" value={f.gotraBedagu ?? ""} onChange={(e) => set({ gotraBedagu: e.target.value })} />
          <MultiSelect label="Qualification" options={optList(o?.EDUCATION)} value={multi("educationId")} onChange={(v) => set({ educationId: v.join(",") })} />
          <MultiSelect label="Job" options={optList(o?.OCCUPATION)} value={multi("occupationId")} onChange={(v) => set({ occupationId: v.join(",") })} />
          <MultiSelect label="Marital status" options={optList(o?.MARITAL_STATUS)} value={multi("maritalStatusId")} onChange={(v) => set({ maritalStatusId: v.join(",") })} />
          <MultiSelect label="Relationship" options={optList(o?.RELATIONSHIP)} value={multi("relationshipId")} onChange={(v) => set({ relationshipId: v.join(",") })} />
          <div className="sm:col-span-2"><RangeFilter label="Date of marriage" from={f.dateOfMarriageFrom ?? ""} to={f.dateOfMarriageTo ?? ""} onChange={(a, b) => set({ dateOfMarriageFrom: a, dateOfMarriageTo: b })} /></div>
        </section>
      )}
      {has("location") && (
        <section className="flex flex-col gap-4">
          <h3 className="eyebrow">Location</h3>
          <LocationPicker legend="Present residential place" prefix="" value={f} onChange={set} />
          <LocationPicker legend="Native place" prefix="native" value={f} onChange={set} />
        </section>
      )}
      {has("property") && (
        <section className="grid grid-cols-1 gap-3 sm:grid-cols-2">
          <h3 className="eyebrow sm:col-span-2">Property and records</h3>
          <YesNo label="Agriculture land" value={yn("agricultureLand")} onChange={(v) => set({ agricultureLand: v === null ? "" : String(v) })} />
          <YesNo label="Own site" value={yn("ownSite")} onChange={(v) => set({ ownSite: v === null ? "" : String(v) })} />
          <YesNo label="Own building" value={yn("ownBuilding")} onChange={(v) => set({ ownBuilding: v === null ? "" : String(v) })} />
          <Input label="RD number" value={f.rdNumber ?? ""} onChange={(e) => set({ rdNumber: e.target.value })} />
          <Input label="Postal address contains" value={f.postalAddress ?? ""} onChange={(e) => set({ postalAddress: e.target.value })} />
          <Input label="Remarks contain" value={f.remarks ?? ""} onChange={(e) => set({ remarks: e.target.value })} />
        </section>
      )}
      {has("registration") && (
        <section className="grid grid-cols-1 gap-3 sm:grid-cols-2">
          <h3 className="eyebrow sm:col-span-2">Registration</h3>
          {statusOptions && <MultiSelect label="Registration status" options={statusOptions} value={multi(statusKey)} onChange={(v) => set({ [statusKey]: v.join(",") })} />}
          <Select label="Channel" placeholder="Any" value={f.channel ?? ""} onChange={(e) => set({ channel: e.target.value })} options={[{ value: "ADMIN", label: "Admin" }, { value: "APP", label: "App" }]} />
          <div className="sm:col-span-2"><RangeFilter label="Submitted" from={f.submittedFrom ?? ""} to={f.submittedTo ?? ""} onChange={(a, b) => set({ submittedFrom: a, submittedTo: b })} /></div>
        </section>
      )}
    </div>
  );
}

/* ---------- Filter bar ---------- */
export function FilterBar({
  q, onQ, placeholder = "Search", filters, onFilters, panel, actions, chipLabels = {}, ignore = [], chipValue,
}: {
  q: string; onQ: (v: string) => void; placeholder?: string; filters: Filters; onFilters: (f: Filters) => void;
  panel?: (draft: Filters, setDraft: (patch: Filters) => void) => React.ReactNode; actions?: React.ReactNode;
  chipLabels?: Record<string, string>; ignore?: string[];
  /** Readable text for a filter value (e.g. an option id → its label); undefined falls back to the default. */
  chipValue?: (key: string, value: string) => string | undefined;
}) {
  const [open, setOpen] = useState(false);
  const [draft, setDraft] = useState<Filters>(filters);
  const active = Object.entries(filters).filter(([k, v]) => v && !ignore.includes(k));
  return (
    <div className="no-print flex flex-col gap-2">
      <div className="flex flex-wrap items-center gap-2">
        <div className="relative min-w-[220px] flex-1">
          <Search className="pointer-events-none absolute top-1/2 left-3 size-4 -translate-y-1/2 text-muted" aria-hidden />
          <input type="search" aria-label={placeholder} placeholder={placeholder} value={q} onChange={(e) => onQ(e.target.value)} className={cx(inputCls(), "pl-9")} />
        </div>
        {panel && (
          <Button
            icon={<SlidersHorizontal className="size-4" />}
            onClick={() => {
              setDraft(filters);
              setOpen(true);
            }}
          >
            Filters{active.length ? ` (${active.length})` : ""}
          </Button>
        )}
        {actions}
      </div>
      {active.length > 0 && (
        <div className="flex flex-wrap items-center gap-1.5">
          {active.map(([k, v]) => (
            <span key={k} className="anim-pop-left inline-flex items-center gap-1 rounded-full border border-line bg-white py-0.5 pr-1 pl-2.5 text-xs transition-colors duration-150 hover:border-royal/30">
              <span className="text-muted">{chipLabels[k] ?? humanKey(k)}:</span>
              <span className="max-w-48 truncate font-medium" title={chipValue?.(k, v)}>{chipValue?.(k, v) ?? (v.includes(",") ? `${v.split(",").length} selected` : v.length > 20 && /^c[a-z0-9]{20,}$/.test(v) ? "selected" : v)}</span>
              <button aria-label={`Remove ${chipLabels[k] ?? humanKey(k)} filter`} className="rounded-full p-0.5 text-muted transition-colors duration-150 hover:bg-bg hover:text-ink" onClick={() => onFilters({ ...filters, [k]: "" })}>
                <X className="size-3" />
              </button>
            </span>
          ))}
          <button className="px-2 text-xs font-semibold text-royal hover:underline" onClick={() => onFilters({})}>Clear all</button>
        </div>
      )}
      {panel && (
        <Drawer
          open={open}
          onClose={() => setOpen(false)}
          title="Filters"
          width="w-[min(560px,100vw)]"
          footer={
            <>
              <Button onClick={() => setDraft({})}>Clear filters</Button>
              <Button
                variant="primary"
                onClick={() => {
                  onFilters(Object.fromEntries(Object.entries(draft).filter(([, v]) => v)));
                  setOpen(false);
                }}
              >
                Apply filters
              </Button>
            </>
          }
        >
          {panel(draft, (p) => setDraft((d) => ({ ...d, ...p })))}
        </Drawer>
      )}
    </div>
  );
}

function humanKey(k: string) {
  const s = k.replace(/Id$/, "").replace(/([A-Z])/g, " $1").toLowerCase();
  return s.charAt(0).toUpperCase() + s.slice(1);
}

/** Keeps list state (q, filters, page, sort) in the URL so it survives reloads and back navigation. */
export function useListState(defaults: { sort?: string; dir?: "asc" | "desc"; pageSize?: number } = {}) {
  const [state, setState] = useState(() => {
    const p = typeof window !== "undefined" ? new URLSearchParams(window.location.search) : new URLSearchParams();
    const filters: Filters = {};
    p.forEach((v, k) => {
      if (!["q", "page", "pageSize", "sort", "dir", "tab"].includes(k)) filters[k] = v;
    });
    return {
      q: p.get("q") ?? "",
      page: Number(p.get("page") ?? 1),
      pageSize: Number(p.get("pageSize") ?? defaults.pageSize ?? 20),
      sort: p.get("sort") ?? defaults.sort ?? "",
      dir: (p.get("dir") as "asc" | "desc") ?? defaults.dir ?? "asc",
      filters,
    };
  });
  useEffect(() => {
    const p = new URLSearchParams();
    if (state.q) p.set("q", state.q);
    if (state.page > 1) p.set("page", String(state.page));
    if (state.pageSize !== (defaults.pageSize ?? 20)) p.set("pageSize", String(state.pageSize));
    if (state.sort && state.sort !== defaults.sort) p.set("sort", state.sort);
    if (state.dir !== (defaults.dir ?? "asc")) p.set("dir", state.dir);
    Object.entries(state.filters).forEach(([k, v]) => v && p.set(k, v));
    const tab = new URLSearchParams(window.location.search).get("tab");
    if (tab) p.set("tab", tab);
    const s = p.toString();
    window.history.replaceState(null, "", s ? `?${s}` : window.location.pathname);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [state]);
  return {
    ...state,
    setQ: (q: string) => setState((s) => ({ ...s, q, page: 1 })),
    setPage: (page: number) => setState((s) => ({ ...s, page })),
    setPageSize: (pageSize: number) => setState((s) => ({ ...s, pageSize, page: 1 })),
    setSort: (sort: string, dir: "asc" | "desc") => setState((s) => ({ ...s, sort, dir, page: 1 })),
    setFilters: (filters: Filters) => setState((s) => ({ ...s, filters, page: 1 })),
  };
}
