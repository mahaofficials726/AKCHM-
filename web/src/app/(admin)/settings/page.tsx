"use client";
import { useEffect, useState } from "react";
import { ArrowDown, ArrowUp, ChevronRight, Plus, Trash2, Upload } from "lucide-react";
import { MemberAppTheme } from "@/components/app-theme";
import { DataTable } from "@/components/data-table";
import { fileUrl, loadOrganization } from "@/components/org";
import { ConfirmDialog, Modal, useToast } from "@/components/overlay";
import { PageHeader, RequirePerm } from "@/components/shell";
import { Button, Card, ErrorState, IconButton, Input, Select, Skeleton, StatusBadge, Switch, Tabs, Textarea, cx } from "@/components/ui";
import { ApiError, api, errMsg } from "@/lib/api";
import { useAuth } from "@/lib/auth";
import { clearLocationCache, useApi, useDebounced } from "@/lib/hooks";
import type { Paged } from "@/lib/types";

type Social = { id: string; platform: string; url: string; enabled: boolean; sortOrder: number };
type Settings = { logoUrl: string | null; footerText: string | null; postalAddress: string | null; socialLinks: Social[]; updatedAt: string };
const PLATFORMS = ["FACEBOOK", "INSTAGRAM", "YOUTUBE", "X", "WHATSAPP", "LINKEDIN", "TELEGRAM", "WEBSITE", "OTHER"];
const platformLabel = (p: string) => (p === "X" ? "X (Twitter)" : p === "WHATSAPP" ? "WhatsApp" : p === "LINKEDIN" ? "LinkedIn" : p === "YOUTUBE" ? "YouTube" : p.charAt(0) + p.slice(1).toLowerCase());

export default function SettingsPage() {
  return (
    <RequirePerm code="settings.read">
      <SettingsScreen />
    </RequirePerm>
  );
}

type SettingsTab = "org" | "theme" | "locations";

function SettingsScreen() {
  const [tab, setTabState] = useState<SettingsTab>(() => {
    const q = typeof window !== "undefined" ? new URLSearchParams(window.location.search).get("tab") : null;
    return q === "locations" || q === "theme" ? q : "org";
  });
  const setTab = (t: SettingsTab) => {
    setTabState(t);
    window.history.replaceState(null, "", `?tab=${t}`);
  };
  return (
    <>
      <PageHeader title="Settings" crumbs={[{ label: "Settings" }]} />
      <div className="mb-5"><Tabs label="Settings sections" value={tab} onChange={setTab} tabs={[{ value: "org", label: "Organization" }, { value: "theme", label: "Member app theme" }, { value: "locations", label: "Locations" }]} /></div>
      <div key={tab} className="anim-fade">{tab === "org" ? <Organization /> : tab === "theme" ? <MemberAppTheme /> : <Locations />}</div>
    </>
  );
}

/* ---------------- Organization ---------------- */
function Organization() {
  const { can } = useAuth();
  const toast = useToast();
  const { data, error, reload, setData } = useApi<Settings>("/settings");
  const [footer, setFooter] = useState("");
  const [address, setAddress] = useState("");
  const [busy, setBusy] = useState<string | null>(null);
  const [fields, setFields] = useState<Record<string, string>>({});
  const [preview, setPreview] = useState<string | null>(null);
  const [linkEdit, setLinkEdit] = useState<Social | "new" | null>(null);
  const [linkDel, setLinkDel] = useState<Social | null>(null);
  const [removeLogo, setRemoveLogo] = useState(false);
  const canUpdate = can("settings.update");

  useEffect(() => {
    if (data) {
      setFooter(data.footerText ?? "");
      setAddress(data.postalAddress ?? "");
    }
  }, [data]);

  if (error && !data) return <Card><ErrorState error={error} onRetry={reload} /></Card>;
  if (!data) return <Skeleton className="h-96 w-full" />;

  const links = [...data.socialLinks].sort((a, b) => a.sortOrder - b.sortOrder);
  const logo = preview ?? fileUrl(data.logoUrl);

  const move = async (i: number, d: -1 | 1) => {
    const ids = links.map((l) => l.id);
    [ids[i], ids[i + d]] = [ids[i + d], ids[i]];
    try {
      await api("/settings/social-links/order", { method: "PUT", body: { ids } });
      reload();
      void loadOrganization(true);
    } catch (e) {
      toast(errMsg(e), "error");
    }
  };

  return (
    <div className="grid grid-cols-1 gap-5 xl:grid-cols-2">
      <Card title="Organization logo">
        <div className="flex flex-wrap items-center gap-5">
          <div className="flex size-28 items-center justify-center overflow-hidden rounded-2xl border border-line bg-bg">
            {logo ? (
              // eslint-disable-next-line @next/next/no-img-element
              <img src={logo} alt="Current logo" className="size-full object-contain" />
            ) : <span className="px-2 text-center text-xs text-muted">No logo uploaded</span>}
          </div>
          {canUpdate && (
            <div className="flex flex-col items-start gap-2">
              <label className="inline-flex h-10 cursor-pointer items-center gap-2 rounded-[10px] bg-navy px-4 text-sm font-semibold text-white focus-within:ring-2 focus-within:ring-royal focus-within:ring-offset-2 hover:bg-navy-2">
                <Upload className="size-4" /> {busy === "logo" ? "Uploading…" : "Upload logo"}
                <input type="file" data-testid="logo-input" accept="image/png,image/jpeg,image/webp,image/svg+xml" className="sr-only" onChange={async (e) => {
                  const f = e.target.files?.[0];
                  e.target.value = "";
                  if (!f) return;
                  if (f.size > 2 * 1024 * 1024) return toast("The logo is larger than 2 MB. Choose a smaller file.", "error");
                  setPreview(URL.createObjectURL(f));
                  setBusy("logo");
                  try {
                    const fd = new FormData();
                    fd.append("file", f);
                    const s = await api<Settings>("/settings/logo", { form: fd });
                    setData(s);
                    setPreview(null);
                    void loadOrganization(true);
                    toast("Logo updated");
                  } catch (er) {
                    setPreview(null);
                    toast(errMsg(er), "error");
                  } finally {
                    setBusy(null);
                  }
                }} />
              </label>
              {data.logoUrl && <Button variant="text" onClick={() => setRemoveLogo(true)}>Remove logo</Button>}
              <p className="text-xs text-muted">PNG, JPEG, WebP or SVG up to 2 MB. Shown in the admin sidebar, sign-in page and the mobile app.</p>
            </div>
          )}
        </div>
      </Card>

      <Card title="Footer and postal address">
        <form className="flex flex-col gap-4" onSubmit={async (e) => {
          e.preventDefault();
          setBusy("text");
          setFields({});
          try {
            const s = await api<Settings>("/settings", { method: "PATCH", body: { footerText: footer, postalAddress: address } });
            if (s && typeof s === "object" && "footerText" in s) setData({ ...data, ...s });
            else reload();
            void loadOrganization(true);
            toast("Footer and address saved");
          } catch (er) {
            if (er instanceof ApiError) setFields(er.fields);
            toast(errMsg(er), "error");
          } finally {
            setBusy(null);
          }
        }}>
          <Textarea label="Footer text" rows={2} maxLength={500} value={footer} onChange={(e) => setFooter(e.target.value)} disabled={!canUpdate} error={fields.footerText} help={`${footer.length}/500`} />
          <Textarea label="Organization postal address" rows={4} maxLength={1000} value={address} onChange={(e) => setAddress(e.target.value)} disabled={!canUpdate} error={fields.postalAddress} />
          {canUpdate && <div><Button type="submit" variant="primary" loading={busy === "text"} disabled={footer === (data.footerText ?? "") && address === (data.postalAddress ?? "")}>Save footer and address</Button></div>}
        </form>
      </Card>

      <Card title="Social media links" className="xl:col-span-2" action={can("settings.create") && <Button size="sm" icon={<Plus className="size-4" />} onClick={() => setLinkEdit("new")}>Add link</Button>}>
        {links.length === 0 ? (
          <p className="py-6 text-center text-sm text-muted">No social links yet. Added links appear on the sign-in page and in the mobile app.</p>
        ) : (
          <ul className="divide-y divide-line">
            {links.map((l, i) => (
              <li key={l.id} className="flex flex-wrap items-center gap-3 py-2.5">
                {canUpdate && (
                  <span className="flex flex-col">
                    <IconButton label={`Move ${platformLabel(l.platform)} up`} className="size-6" disabled={i === 0} onClick={() => move(i, -1)}><ArrowUp className="size-3.5" /></IconButton>
                    <IconButton label={`Move ${platformLabel(l.platform)} down`} className="size-6" disabled={i === links.length - 1} onClick={() => move(i, 1)}><ArrowDown className="size-3.5" /></IconButton>
                  </span>
                )}
                <span className="w-32 font-semibold">{platformLabel(l.platform)}</span>
                <a href={l.url} target="_blank" rel="noreferrer" className="min-w-0 flex-1 truncate text-royal hover:underline">{l.url}</a>
                <StatusBadge status={l.enabled ? "ENABLED" : "DISABLED"} label={l.enabled ? "Shown" : "Hidden"} tone={l.enabled ? "success" : "neutral"} />
                {canUpdate && <Switch label={`Show ${platformLabel(l.platform)} link`} checked={l.enabled} onChange={async (v) => {
                  try {
                    await api(`/settings/social-links/${l.id}`, { method: "PATCH", body: { enabled: v } });
                    reload();
                    void loadOrganization(true);
                    toast(v ? "Link shown" : "Link hidden");
                  } catch (e) {
                    toast(errMsg(e), "error");
                  }
                }} />}
                {canUpdate && <Button size="sm" variant="text" onClick={() => setLinkEdit(l)}>Edit</Button>}
                {can("settings.delete") && <IconButton label={`Delete ${platformLabel(l.platform)} link`} onClick={() => setLinkDel(l)}><Trash2 className="size-4" /></IconButton>}
              </li>
            ))}
          </ul>
        )}
      </Card>

      {linkEdit && <LinkModal link={linkEdit === "new" ? null : linkEdit} onClose={() => setLinkEdit(null)} onSaved={() => { setLinkEdit(null); reload(); void loadOrganization(true); }} />}
      <ConfirmDialog open={!!linkDel} onClose={() => setLinkDel(null)} danger title={`Delete the ${linkDel ? platformLabel(linkDel.platform) : ""} link?`} body={linkDel?.url} confirmLabel="Delete link"
        onConfirm={async () => { await api(`/settings/social-links/${linkDel!.id}`, { method: "DELETE" }); toast("Link deleted"); reload(); void loadOrganization(true); }} />
      <ConfirmDialog open={removeLogo} onClose={() => setRemoveLogo(false)} danger title="Remove the organization logo?" body="The default DMST mark is shown until a new logo is uploaded." confirmLabel="Remove logo"
        onConfirm={async () => { await api("/settings/logo", { method: "DELETE" }); toast("Logo removed"); reload(); void loadOrganization(true); }} />
    </div>
  );
}

function LinkModal({ link, onClose, onSaved }: { link: Social | null; onClose: () => void; onSaved: () => void }) {
  const toast = useToast();
  const [v, setV] = useState({ platform: link?.platform ?? "FACEBOOK", url: link?.url ?? "https://", enabled: link?.enabled ?? true });
  const [fields, setFields] = useState<Record<string, string>>({});
  const [busy, setBusy] = useState(false);
  const urlErr = v.url && !/^https:\/\/[^\s]+\.[^\s]+/.test(v.url) ? "Enter a full https:// address." : undefined;
  return (
    <Modal open onClose={onClose} title={link ? "Edit social link" : "Add social link"} footer={<><Button onClick={onClose}>Cancel</Button><Button variant="primary" loading={busy} disabled={!!urlErr} onClick={async () => {
      setBusy(true);
      setFields({});
      try {
        if (link) await api(`/settings/social-links/${link.id}`, { method: "PATCH", body: v });
        else await api("/settings/social-links", { body: v });
        toast(link ? "Link saved" : "Link added");
        onSaved();
      } catch (e) {
        if (e instanceof ApiError) setFields(e.fields);
        toast(errMsg(e), "error");
      } finally {
        setBusy(false);
      }
    }}>{link ? "Save link" : "Add link"}</Button></>}>
      <div className="flex flex-col gap-4">
        <Select label="Platform" value={v.platform} onChange={(e) => setV({ ...v, platform: e.target.value })} options={PLATFORMS.map((p) => ({ value: p, label: platformLabel(p) }))} error={fields.platform} />
        <Input label="Profile URL" type="url" value={v.url} onChange={(e) => setV({ ...v, url: e.target.value })} error={fields.url ?? urlErr} />
        <label className="flex items-center gap-3 text-sm"><Switch label="Show this link" checked={v.enabled} onChange={(x) => setV({ ...v, enabled: x })} /> Show this link</label>
      </div>
    </Modal>
  );
}

/* ---------------- Locations ---------------- */
type Level = "districts" | "taluks" | "gram-panchayats" | "villages";
type Loc = { id: string; name: string; code?: string | null; pincode?: string | null; isActive: boolean; talukCount?: number; _count?: Record<string, number> };
const LEVELS: { key: Level; label: string; singular: string; parentKey?: string; hasCode?: boolean; hasPin?: boolean }[] = [
  { key: "districts", label: "Districts", singular: "district", hasCode: true },
  { key: "taluks", label: "Taluks", singular: "taluk", parentKey: "districtId", hasCode: true },
  { key: "gram-panchayats", label: "Gram panchayats", singular: "gram panchayat", parentKey: "talukId" },
  { key: "villages", label: "Villages", singular: "village", parentKey: "gramPanchayatId", hasPin: true },
];

function Locations() {
  const { can } = useAuth();
  const toast = useToast();
  const [path, setPath] = useState<Loc[]>([]);
  const depth = path.length;
  const level = LEVELS[depth];
  const parent = path[depth - 1];
  const [q, setQ] = useState("");
  const dq = useDebounced(q);
  const [inactive, setInactive] = useState(false);
  const [page, setPage] = useState(1);
  const { data, error, loading, reload } = useApi<Paged<Loc>>(`/settings/locations/${level.key}`, { q: dq, includeInactive: inactive ? "true" : undefined, page, pageSize: 50, ...(level.parentKey ? { [level.parentKey]: parent.id } : {}) });
  const [edit, setEdit] = useState<Loc | "new" | null>(null);
  const [del, setDel] = useState<Loc | null>(null);
  const [importOpen, setImportOpen] = useState(false);

  const go = (p: Loc[]) => {
    setPath(p);
    setQ("");
    setPage(1);
  };
  const changed = () => {
    clearLocationCache();
    reload();
  };

  return (
    <div className="flex flex-col gap-4">
      <nav aria-label="Location level" className="flex flex-wrap items-center gap-1 text-sm">
        <button className={cx("rounded px-1.5 py-0.5", depth === 0 ? "font-semibold" : "text-royal hover:underline")} onClick={() => go([])}>All districts</button>
        {path.map((p, i) => (
          <span key={p.id} className="flex items-center gap-1">
            <ChevronRight className="size-4 text-muted" />
            <button className={cx("rounded px-1.5 py-0.5", i === depth - 1 ? "font-semibold" : "text-royal hover:underline")} onClick={() => go(path.slice(0, i + 1))}>{p.name}</button>
          </span>
        ))}
      </nav>
      <div className="flex flex-wrap items-center gap-2">
        <div className="min-w-[220px] flex-1"><Input aria-label={`Search ${level.label.toLowerCase()}`} type="search" placeholder={`Search ${level.label.toLowerCase()}`} value={q} onChange={(e) => { setQ(e.target.value); setPage(1); }} /></div>
        <label className="flex items-center gap-2 text-sm"><input type="checkbox" className="size-4 accent-navy" checked={inactive} onChange={(e) => setInactive(e.target.checked)} /> Show inactive</label>
        {can("settings.create") && <Button icon={<Upload className="size-4" />} onClick={() => setImportOpen(true)}>Import CSV</Button>}
        {can("settings.create") && <Button variant="primary" icon={<Plus className="size-4" />} onClick={() => setEdit("new")}>Add {level.singular}</Button>}
      </div>
      <DataTable
        label={level.label}
        rowKey={(r) => r.id}
        rows={data?.items}
        total={data?.total}
        page={page}
        pageSize={50}
        onPage={setPage}
        loading={loading}
        error={error}
        onRetry={reload}
        onRowClick={depth < 3 ? (r) => go([...path, r]) : undefined}
        columns={[
          { key: "name", header: level.singular.charAt(0).toUpperCase() + level.singular.slice(1), cell: (r) => <span className="font-semibold">{r.name}</span> },
          ...(level.hasCode ? [{ key: "code", header: "Code", cell: (r: Loc) => <span className="id-text">{r.code ?? "—"}</span> }] : []),
          ...(level.hasPin ? [{ key: "pincode", header: "PIN code", cell: (r: Loc) => <span className="num">{r.pincode ?? "—"}</span> }] : []),
          ...(depth === 0 ? [{ key: "talukCount", header: "Taluks", align: "right" as const, cell: (r: Loc) => r.talukCount ?? "—" }] : []),
          { key: "status", header: "Status", cell: (r) => <StatusBadge status={r.isActive ? "ACTIVE" : "INACTIVE"} /> },
          { key: "actions", header: "", align: "right", cell: (r) => (
            <span className="flex justify-end gap-1" onClick={(e) => e.stopPropagation()}>
              {can("settings.update") && <Button size="sm" variant="text" onClick={() => setEdit(r)}>Edit</Button>}
              {can("settings.update") && <Button size="sm" variant="text" onClick={async () => {
                try {
                  await api(`/settings/locations/${level.key}/${r.id}`, { method: "PATCH", body: { isActive: !r.isActive } });
                  toast(r.isActive ? `${r.name} deactivated` : `${r.name} activated`);
                  changed();
                } catch (e) { toast(errMsg(e), "error"); }
              }}>{r.isActive ? "Deactivate" : "Activate"}</Button>}
              {can("settings.delete") && <IconButton label={`Delete ${r.name}`} onClick={() => setDel(r)}><Trash2 className="size-4" /></IconButton>}
              {depth < 3 && <ChevronRight className="size-4 text-muted" aria-hidden />}
            </span>
          ) },
        ]}
      />
      {edit && <LocationModal level={level} parentId={parent?.id} loc={edit === "new" ? null : edit} onClose={() => setEdit(null)} onSaved={() => { setEdit(null); changed(); }} />}
      <ConfirmDialog open={!!del} onClose={() => setDel(null)} danger title={`Delete ${del?.name}?`} body="Locations used by people or families cannot be deleted. Deactivate them instead so they no longer appear in forms." confirmLabel={`Delete ${level.singular}`}
        onConfirm={async () => { await api(`/settings/locations/${level.key}/${del!.id}`, { method: "DELETE" }); toast(`${del!.name} deleted`); changed(); }} />
      {importOpen && <ImportModal onClose={() => setImportOpen(false)} onDone={changed} />}
    </div>
  );
}

function LocationModal({ level, parentId, loc, onClose, onSaved }: { level: (typeof LEVELS)[number]; parentId?: string; loc: Loc | null; onClose: () => void; onSaved: () => void }) {
  const toast = useToast();
  const [v, setV] = useState({ name: loc?.name ?? "", code: loc?.code ?? "", pincode: loc?.pincode ?? "" });
  const [fields, setFields] = useState<Record<string, string>>({});
  const [busy, setBusy] = useState(false);
  const codeErr = level.hasCode && v.code && !/^[A-Z]{4}$/.test(v.code) ? "Use exactly 4 capital letters." : undefined;
  return (
    <Modal open onClose={onClose} title={loc ? `Edit ${loc.name}` : `Add ${level.singular}`} footer={<><Button onClick={onClose}>Cancel</Button><Button variant="primary" loading={busy} disabled={!v.name.trim() || !!codeErr || (level.hasCode && !v.code)} onClick={async () => {
      setBusy(true);
      setFields({});
      const body: Record<string, unknown> = { name: v.name.trim() };
      if (level.hasCode) body.code = v.code;
      if (level.hasPin) body.pincode = v.pincode || null;
      if (!loc && level.parentKey) body[level.parentKey] = parentId;
      try {
        if (loc) await api(`/settings/locations/${level.key}/${loc.id}`, { method: "PATCH", body });
        else await api(`/settings/locations/${level.key}`, { body });
        toast(loc ? "Location saved" : "Location added");
        onSaved();
      } catch (e) {
        if (e instanceof ApiError) setFields(e.fields);
        toast(errMsg(e), "error");
      } finally {
        setBusy(false);
      }
    }}>{loc ? "Save location" : `Add ${level.singular}`}</Button></>}>
      <div className="flex flex-col gap-4">
        <Input label="Name" required value={v.name} onChange={(e) => setV({ ...v, name: e.target.value })} error={fields.name} data-autofocus />
        {level.hasCode && <Input label="Code" required maxLength={4} help={loc?.code ? "Codes form Person and Family IDs. Changing a code does not change IDs already issued." : "4 letters, used in Person and Family IDs"} value={v.code} onChange={(e) => setV({ ...v, code: e.target.value.toUpperCase().replace(/[^A-Z]/g, "") })} error={fields.code ?? codeErr} />}
        {level.hasPin && <Input label="PIN code" inputMode="numeric" maxLength={6} value={v.pincode} onChange={(e) => setV({ ...v, pincode: e.target.value.replace(/\D/g, "") })} error={fields.pincode} />}
      </div>
    </Modal>
  );
}

function ImportModal({ onClose, onDone }: { onClose: () => void; onDone: () => void }) {
  const [file, setFile] = useState<File | null>(null);
  const [busy, setBusy] = useState(false);
  const [res, setRes] = useState<{ created: Record<string, number>; skipped: number; errors: { line: number; message: string }[] } | null>(null);
  const [err, setErr] = useState<string | null>(null);
  return (
    <Modal open onClose={onClose} title="Import locations from CSV" width="max-w-xl" footer={<><Button onClick={onClose}>{res ? "Close" : "Cancel"}</Button>{!res && <Button variant="primary" loading={busy} disabled={!file} onClick={async () => {
      setBusy(true);
      setErr(null);
      try {
        const fd = new FormData();
        fd.append("file", file!);
        setRes(await api("/settings/locations/import", { form: fd }));
        onDone();
      } catch (e) {
        setErr(errMsg(e));
      } finally {
        setBusy(false);
      }
    }}>Import locations</Button>}</>}>
      {!res ? (
        <div className="flex flex-col gap-3 text-sm">
          <p>The first row must be this header:</p>
          <code className="rounded-lg bg-bg px-3 py-2 text-xs">district,districtCode,taluk,talukCode,gramPanchayat,village,pincode</code>
          <p className="text-muted">Existing districts and taluks are matched by name; new ones need 4-letter codes. Rows that already exist are skipped.</p>
          <input type="file" accept=".csv,text/csv" aria-label="CSV file" onChange={(e) => setFile(e.target.files?.[0] ?? null)} className="text-sm file:mr-3 file:rounded-lg file:border file:border-line file:bg-white file:px-3 file:py-2 file:font-semibold" />
          {err && <p role="alert" className="text-danger">{err}</p>}
        </div>
      ) : (
        <div className="flex flex-col gap-3 text-sm">
          <p className="font-semibold">Import finished</p>
          <ul className="grid grid-cols-2 gap-2">
            {Object.entries(res.created).map(([k, n]) => <li key={k} className="rounded-lg bg-bg px-3 py-2"><span className="num font-bold">{n}</span> {k.replace(/([A-Z])/g, " $1").toLowerCase()} created</li>)}
            <li className="rounded-lg bg-bg px-3 py-2"><span className="num font-bold">{res.skipped}</span> rows skipped</li>
          </ul>
          {res.errors.length > 0 && (
            <div><p className="font-semibold text-danger">{res.errors.length} rows could not be imported</p>
              <ul className="mt-1 max-h-40 overflow-auto text-xs">{res.errors.map((e, i) => <li key={i}>Line {e.line}: {e.message}</li>)}</ul></div>
          )}
        </div>
      )}
    </Modal>
  );
}
