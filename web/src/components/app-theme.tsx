"use client";
import { useRef, useState } from "react";
import { Bell, Check, ClipboardList, Copy, Home, Lock, Pencil, Plus, RotateCcw, Smartphone, Trash2, TriangleAlert, User, Users } from "lucide-react";
import { ConfirmDialog, Modal, useToast } from "./overlay";
import { Button, Card, Checkbox, EmptyState, ErrorState, IconButton, Input, Skeleton, cx } from "./ui";
import { ApiError, api, errMsg } from "@/lib/api";
import { useAuth } from "@/lib/auth";
import { fmtDateTime } from "@/lib/format";
import { useApi } from "@/lib/hooks";

export type AppTheme = { id: string; name: string; primary: string; deep: string; background: string; surface: string; accent: string | null; builtIn: boolean; sortOrder: number };
type ThemeState = { current: Omit<AppTheme, "builtIn" | "sortOrder"> & { version: string }; themes: AppTheme[]; defaultId: string; updatedAt: string | null };
type Colours = Pick<AppTheme, "primary" | "deep" | "background" | "surface" | "accent">;

const BLURB: Record<string, string> = {
  "classic-maroon": "The original maroon, gold and cream. The default.",
  "royal-blue": "Confident and familiar blue.",
  "emerald-luxe": "Calm, rich greens with a premium feel.",
  "indigo-lavender": "Soft and modern with a gentle violet tint.",
  "teal-champagne": "Fresh teal on a light, airy base.",
};

/* ---------- Colour helpers ---------- */
const HEX = /^#[0-9A-F]{6}$/;
function rgb(hex: string) {
  const n = parseInt(hex.slice(1), 16);
  return [(n >> 16) & 255, (n >> 8) & 255, n & 255];
}
function luminance(hex: string) {
  const [r, g, b] = rgb(hex).map((v) => {
    const c = v / 255;
    return c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4;
  });
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}
function contrast(a: string, b: string) {
  const [x, y] = [luminance(a), luminance(b)].sort((p, q) => q - p);
  return (x + 0.05) / (y + 0.05);
}

/** CSS variables for a theme, consumed by the previews (they transition smoothly when changed). */
function vars(t: Colours): React.CSSProperties {
  // Without its own highlight colour, a theme uses a light tint of its primary (as the app does).
  const accent = t.accent ?? `color-mix(in srgb, ${t.primary} 45%, white)`;
  const tintBase = t.accent ?? t.primary;
  return {
    "--t-primary": t.primary, "--t-deep": t.deep, "--t-bg": t.background, "--t-surface": t.surface, "--t-accent": accent,
    "--t-tint": `color-mix(in srgb, ${tintBase} 14%, ${t.surface})`,
  } as React.CSSProperties;
}
const TX = "transition-[background-color,color,border-color,box-shadow] duration-300 ease-[var(--ease-out)]";

function Swatches({ t, size = "size-4" }: { t: Colours; size?: string }) {
  const list = [t.primary, t.deep, t.background, ...(t.accent ? [t.accent] : [])];
  return (
    <span className="flex gap-1" aria-hidden>
      {list.map((c, i) => <span key={i} className={cx(size, "rounded-full border border-black/10")} style={{ background: c }} />)}
    </span>
  );
}

/* ---------- Miniature preview inside each card ---------- */
function MiniPreview({ t }: { t: Colours }) {
  return (
    <div style={vars(t)} className="overflow-hidden rounded-xl border border-line" aria-hidden>
      <div className="flex h-[118px] flex-col bg-[var(--t-bg)]">
        <div className="flex items-center gap-1.5 bg-[var(--t-deep)] px-2.5 py-2">
          <span className="size-3.5 rounded-sm bg-white/85" />
          <span className="h-1.5 w-14 rounded-full bg-[var(--t-accent)]" />
        </div>
        <div className="flex flex-1 flex-col gap-1.5 p-2">
          <div className="flex flex-col gap-1 rounded-lg bg-[var(--t-surface)] p-1.5 shadow-[0_1px_3px_rgba(16,27,58,0.08)]">
            <span className="h-1.5 w-16 rounded-full bg-[var(--t-deep)]/70" />
            <span className="mt-0.5 inline-flex h-3.5 w-14 items-center justify-center rounded-md bg-[var(--t-primary)]">
              <span className="h-1 w-7 rounded-full bg-white/90" />
            </span>
          </div>
          <span className="h-4 rounded-md bg-[var(--t-tint)]" />
        </div>
        <div className="flex h-5 items-center justify-around bg-[var(--t-primary)]">
          <span className="h-2.5 w-5 rounded-full bg-[var(--t-accent)]" />
          <span className="size-1.5 rounded-full bg-white/70" />
          <span className="size-1.5 rounded-full bg-white/70" />
          <span className="size-1.5 rounded-full bg-white/70" />
        </div>
      </div>
    </div>
  );
}

function ThemeCard({
  t, selected, published, onSelect, tabIndex, cardRef, actions,
}: { t: AppTheme; selected: boolean; published: boolean; onSelect: () => void; tabIndex: number; cardRef: (el: HTMLButtonElement | null) => void; actions?: React.ReactNode }) {
  return (
    <div
      className={cx(
        "group relative flex w-full flex-col rounded-2xl border bg-white",
        "transition-[transform,box-shadow,border-color] duration-200 ease-[var(--ease-out)]",
        "hover:-translate-y-0.5 hover:shadow-[0_12px_28px_-14px_rgba(16,27,58,0.28)] motion-reduce:hover:translate-y-0",
        selected ? "border-transparent ring-2 ring-[var(--ring)] ring-offset-2" : "border-line hover:border-[#C5D0E2]",
      )}
      style={{ "--ring": t.primary } as React.CSSProperties}
    >
      <button ref={cardRef} type="button" role="radio" aria-checked={selected} tabIndex={tabIndex} onClick={onSelect} data-testid={`theme-${t.id}`} className="flex flex-col gap-3 rounded-2xl p-3 text-left">
        <MiniPreview t={t} />
        <div className="flex items-start gap-2 px-0.5">
          <div className="min-w-0 flex-1">
            <p className="flex flex-wrap items-center gap-x-2 gap-y-1 font-display text-[15px] font-bold">
              <span className="truncate">{t.name}</span>
              {published && <span className="rounded-full bg-success/10 px-2 py-px text-[11px] font-semibold text-success">Live</span>}
            </p>
            <p className="mt-0.5 text-xs text-muted">{BLURB[t.id] ?? (t.builtIn ? "Built-in theme." : "Your theme.")}</p>
            <div className="mt-2"><Swatches t={t} /></div>
          </div>
          <span
            aria-hidden
            className={cx(
              "flex size-6 shrink-0 items-center justify-center rounded-full border-2 transition-[background-color,border-color,transform] duration-200",
              selected ? "scale-100 border-transparent text-white" : "scale-90 border-line text-transparent",
            )}
            style={selected ? { background: t.primary } : undefined}
          >
            <Check className="size-3.5" strokeWidth={3} />
          </span>
        </div>
      </button>
      {actions && <div className="flex items-center gap-0.5 border-t border-line px-2 py-1">{actions}</div>}
    </div>
  );
}

/* ---------- Large live preview: a phone showing the member app's home screen ---------- */
function LivePreview({ t, name, compact }: { t: Colours; name: string; compact?: boolean }) {
  const nav = [{ icon: Home, label: "Home" }, { icon: Users, label: "Services" }, { icon: ClipboardList, label: "Registrations" }, { icon: User, label: "Profile" }];
  return (
    <figure aria-label={`Preview of the member app in ${name}`} style={vars(t)} className={cx("mx-auto", compact ? "w-[240px]" : "w-[272px]")}>
      <div className="rounded-[34px] bg-[#0d1222] p-2.5 shadow-[0_24px_48px_-20px_rgba(16,27,58,0.45)]">
        <div className={cx("flex flex-col overflow-hidden rounded-[26px] bg-[var(--t-bg)]", compact ? "h-[460px]" : "h-[520px]", TX)}>
          <div className={cx("flex items-center justify-between bg-[var(--t-deep)] px-4 pt-4 pb-5 text-white", TX)}>
            <div>
              <p className="text-[10px] text-white/70">Welcome back</p>
              <p className="font-display text-[15px] font-bold">Community Portal</p>
            </div>
            <span className="flex size-8 items-center justify-center rounded-full bg-white/12"><Bell className="size-4" /></span>
          </div>
          <div className="-mt-3 flex flex-1 flex-col gap-3 overflow-hidden px-3">
            <div className={cx("rounded-2xl bg-[var(--t-surface)] p-3.5 shadow-[0_4px_14px_-6px_rgba(16,27,58,0.18)]", TX)}>
              <span className={cx("inline-block rounded-full bg-[var(--t-tint)] px-2 py-0.5 text-[10px] font-semibold text-[var(--t-deep)]", TX)}>Announcement</span>
              <p className="mt-1.5 text-[13px] font-bold text-[var(--t-deep)]">Annual general meeting</p>
              <p className="mt-0.5 text-[11px] leading-4 text-muted">All people are invited to the community hall on Sunday.</p>
              <span className={cx("mt-3 flex h-8 items-center justify-center rounded-lg bg-[var(--t-primary)] text-[12px] font-semibold text-white", TX)}>Register now</span>
            </div>
            <div className="grid grid-cols-2 gap-2">
              {["My registration", "Services"].map((x, i) => (
                <div key={x} className={cx("rounded-xl bg-[var(--t-surface)] p-2.5 shadow-[0_2px_8px_-4px_rgba(16,27,58,0.16)]", TX)}>
                  <span className={cx("mb-1.5 flex size-6 items-center justify-center rounded-lg bg-[var(--t-tint)] text-[var(--t-primary)]", TX)}>
                    {i ? <Users className="size-3.5" /> : <ClipboardList className="size-3.5" />}
                  </span>
                  <p className="text-[11px] font-semibold text-[var(--t-deep)]">{x}</p>
                </div>
              ))}
            </div>
            <div className={cx("rounded-xl border border-[color-mix(in_srgb,var(--t-deep)_14%,white)] bg-[var(--t-surface)] px-3 py-2 text-[11px] text-muted", TX)}>Search services…</div>
            <div className="flex items-center gap-2">
              <span className="rounded-full bg-success/12 px-2 py-0.5 text-[10px] font-semibold text-success">Approved</span>
              <span className="rounded-full bg-warning/12 px-2 py-0.5 text-[10px] font-semibold text-warning">Pending</span>
            </div>
          </div>
          {/* Bottom navigation as in the app: primary bar, highlight-coloured indicator. */}
          <div className={cx("grid grid-cols-4 bg-[var(--t-primary)] px-1 pt-2 pb-3", TX)}>
            {nav.map(({ icon: Icon, label }, i) => (
              <span key={label} className="flex flex-col items-center gap-0.5">
                <span className={cx("flex h-6 w-10 items-center justify-center rounded-full", TX, i === 0 ? "bg-[var(--t-accent)] text-[var(--t-deep)]" : "text-white")}>
                  <Icon className="size-3.5" />
                </span>
                <span className={cx("text-[9px] text-white", i === 0 ? "font-extrabold" : "font-semibold")}>{label}</span>
              </span>
            ))}
          </div>
        </div>
      </div>
      <figcaption className="mt-3 text-center text-xs text-muted">Preview: {name}</figcaption>
    </figure>
  );
}

/* ---------- Create / edit ---------- */
type Draft = { name: string } & Colours;

function ColourField({ label, help, value, onChange, error }: { label: string; help: string; value: string; onChange: (v: string) => void; error?: string }) {
  const [text, setText] = useState(value);
  const [last, setLast] = useState(value);
  if (value !== last) {
    setLast(value);
    setText(value);
  }
  return (
    <div className="flex flex-col gap-1.5">
      <span className="text-[13px] font-semibold">{label}</span>
      <div className="flex items-center gap-2">
        <label className="press relative size-10 shrink-0 cursor-pointer overflow-hidden rounded-[10px] border border-line shadow-[inset_0_0_0_2px_white]" style={{ background: value }}>
          <span className="sr-only">Pick the {label.toLowerCase()} colour</span>
          <input type="color" value={value.toLowerCase()} onChange={(e) => onChange(e.target.value.toUpperCase())} className="absolute inset-0 cursor-pointer opacity-0" />
        </label>
        <input
          aria-label={`${label} hex code`}
          value={text}
          spellCheck={false}
          maxLength={7}
          onChange={(e) => {
            const v = e.target.value.toUpperCase();
            setText(v);
            const h = v.startsWith("#") ? v : `#${v}`;
            if (HEX.test(h)) onChange(h);
          }}
          className={cx("h-10 w-28 rounded-[10px] border bg-white px-3 font-mono text-sm uppercase outline-none transition-[border-color,box-shadow] duration-200 focus:border-royal focus:ring-4 focus:ring-royal/15", error ? "border-danger" : "border-line")}
        />
      </div>
      <p className={cx("text-xs", error ? "font-medium text-danger" : "text-muted")}>{error ?? help}</p>
    </div>
  );
}

function ThemeEditor({ initial, editingId, onClose, onSaved }: { initial: Draft; editingId: string | null; onClose: () => void; onSaved: (s: ThemeState, name: string) => void }) {
  const [d, setD] = useState<Draft>(initial);
  const [useAccent, setUseAccent] = useState(!!initial.accent);
  const [busy, setBusy] = useState(false);
  const [fields, setFields] = useState<Record<string, string>>({});
  const set = (p: Partial<Draft>) => setD((x) => ({ ...x, ...p }));
  const colours: Colours = { ...d, accent: useAccent ? d.accent ?? "#F1AF35" : null };

  const warnings: string[] = [];
  if (contrast("#FFFFFF", d.primary) < 3) warnings.push("White text on the primary colour may be hard to read. Pick a darker primary.");
  if (contrast("#FFFFFF", d.deep) < 4.5) warnings.push("The deep colour is light; header text may be hard to read.");
  if (contrast(d.deep, d.background) < 4.5) warnings.push("Headings may be hard to read on this background.");

  const save = async () => {
    const name = d.name.trim();
    if (name.length < 2) return setFields({ name: "Use at least 2 characters." });
    setBusy(true);
    setFields({});
    try {
      const body = { name, primary: d.primary, deep: d.deep, background: d.background, surface: d.surface, accent: colours.accent ?? "" };
      const s = editingId
        ? await api<ThemeState>(`/settings/app-themes/${editingId}`, { method: "PATCH", body })
        : await api<ThemeState>("/settings/app-themes", { method: "POST", body });
      onSaved(s, name);
    } catch (e) {
      const f = e instanceof ApiError ? (e.details as { fields?: Record<string, string> } | undefined)?.fields : undefined;
      if (f) setFields(f);
      else setFields({ form: errMsg(e) });
    } finally {
      setBusy(false);
    }
  };

  return (
    <Modal
      open
      onClose={onClose}
      title={editingId ? `Edit ${initial.name}` : "New theme"}
      width="max-w-4xl"
      footer={<><Button onClick={onClose} disabled={busy}>Cancel</Button><Button variant="primary" loading={busy} onClick={save}>{editingId ? "Save changes" : "Create theme"}</Button></>}
    >
      <div className="grid gap-6 md:grid-cols-[minmax(0,1fr)_260px]">
        <div className="flex flex-col gap-4">
          <Input label="Theme name" required data-autofocus value={d.name} maxLength={40} onChange={(e) => set({ name: e.target.value })} error={fields.name} help="Shown only to administrators." />
          <div className="grid gap-4 sm:grid-cols-2">
            <ColourField label="Primary" help="Buttons, bottom bar, selected items." value={d.primary} onChange={(v) => set({ primary: v })} error={fields.primary} />
            <ColourField label="Deep" help="Headers and headings." value={d.deep} onChange={(v) => set({ deep: v })} error={fields.deep} />
            <ColourField label="Background" help="Behind every screen." value={d.background} onChange={(v) => set({ background: v })} error={fields.background} />
            <ColourField label="Surface" help="Cards, sheets and inputs." value={d.surface} onChange={(v) => set({ surface: v })} error={fields.surface} />
          </div>
          <div className="rounded-xl border border-line p-3">
            <Checkbox label={<span className="font-semibold">Use a highlight colour</span>} checked={useAccent} onChange={(e) => setUseAccent(e.target.checked)} />
            <p className="mt-1 ml-6 text-xs text-muted">Like the gold in Classic Maroon: navigation indicator, header lines and soft panel tints. Off: a light shade of the primary is used.</p>
            <div className={cx("expand-region mt-0", useAccent && "mt-3")} data-open={useAccent} inert={!useAccent || undefined}>
              <div className="ml-6">
                <ColourField label="Highlight" help="Accents on the deep and primary colours." value={d.accent ?? "#F1AF35"} onChange={(v) => set({ accent: v })} error={fields.accent} />
              </div>
            </div>
          </div>
          {warnings.length > 0 && (
            <div role="status" className="anim-fade flex gap-2 rounded-xl bg-warning/10 px-3 py-2.5 text-[13px] text-warning">
              <TriangleAlert className="mt-0.5 size-4 shrink-0" />
              <ul className="flex flex-col gap-0.5">{warnings.map((w) => <li key={w}>{w}</li>)}</ul>
            </div>
          )}
          {fields.form && <p role="alert" className="rounded-lg bg-danger/10 px-3 py-2 text-sm text-danger">{fields.form}</p>}
        </div>
        <div className="hidden md:block"><LivePreview t={colours} name={d.name.trim() || "New theme"} compact /></div>
      </div>
    </Modal>
  );
}

/* ---------- Section ---------- */
export function MemberAppTheme() {
  const { can } = useAuth();
  const toast = useToast();
  const { data, error, reload, setData } = useApi<ThemeState>("/settings/app-theme");
  const [draft, setDraft] = useState<string | null>(null);
  const [confirm, setConfirm] = useState<null | "apply" | "reset">(null);
  const [editor, setEditor] = useState<{ initial: Draft; id: string | null } | null>(null);
  const [del, setDel] = useState<AppTheme | null>(null);
  const [justSaved, setJustSaved] = useState(false);
  const cards = useRef<(HTMLButtonElement | null)[]>([]);
  const canUpdate = can("settings.update");
  const canCreate = can("settings.create");
  const canDelete = can("settings.delete");

  if (error && !data) return <Card><ErrorState error={error} onRetry={reload} title="The member app theme could not be loaded" /></Card>;
  if (!data) {
    return (
      <div className="grid gap-5 xl:grid-cols-[1fr_320px]">
        <div className="grid gap-4 sm:grid-cols-2">{[0, 1, 2, 3].map((i) => <Skeleton key={i} className="h-[250px] w-full rounded-2xl" />)}</div>
        <Skeleton className="h-[560px] w-full rounded-3xl" />
      </div>
    );
  }

  const all = data.themes;
  const live = data.current;
  const selectedId = all.some((t) => t.id === draft) ? draft! : live.id;
  const selected = all.find((t) => t.id === selectedId) ?? all[0];
  const dirty = selectedId !== live.id;
  const defaultTheme = all.find((t) => t.id === data.defaultId) ?? all[0];
  const target = confirm === "reset" ? defaultTheme : selected;
  const builtIn = all.filter((t) => t.builtIn);
  const custom = all.filter((t) => !t.builtIn);

  const publish = async () => {
    try {
      const next = await api<ThemeState>("/settings/app-theme", { method: "PUT", body: { themeId: target.id } });
      setData(next);
      setDraft(null);
      setJustSaved(true);
      setTimeout(() => setJustSaved(false), 4000);
      toast(`${target.name} is now the member app theme`);
    } catch (e) {
      toast(errMsg(e), "error");
      throw e; // keeps the dialog open with the error shown
    }
  };

  const onKey = (e: React.KeyboardEvent) => {
    const i = all.findIndex((p) => p.id === selectedId);
    const d = e.key === "ArrowRight" || e.key === "ArrowDown" ? 1 : e.key === "ArrowLeft" || e.key === "ArrowUp" ? -1 : 0;
    if (!d) return;
    e.preventDefault();
    const n = (i + d + all.length) % all.length;
    setDraft(all[n].id);
    cards.current[n]?.focus();
  };

  const duplicate = (t: AppTheme) => {
    let name = `${t.name} copy`;
    for (let n = 2; all.some((x) => x.name.toLowerCase() === name.toLowerCase()); n++) name = `${t.name} copy ${n}`;
    setEditor({ id: null, initial: { name: name.slice(0, 40), primary: t.primary, deep: t.deep, background: t.background, surface: t.surface, accent: t.accent } });
  };

  const card = (t: AppTheme) => {
    const i = all.indexOf(t);
    const isLive = t.id === live.id;
    const actions = (
      <>
        {canCreate && <IconButton label={`Duplicate ${t.name}`} className="size-8" onClick={() => duplicate(t)}><Copy className="size-4" /></IconButton>}
        {!t.builtIn && canUpdate && (
          <IconButton label={`Edit ${t.name}`} className="size-8" onClick={() => setEditor({ id: t.id, initial: { name: t.name, primary: t.primary, deep: t.deep, background: t.background, surface: t.surface, accent: t.accent } })}>
            <Pencil className="size-4" />
          </IconButton>
        )}
        {!t.builtIn && canDelete && (
          <IconButton label={isLive ? "Live themes cannot be deleted" : `Delete ${t.name}`} className="size-8 hover:bg-danger/5 hover:text-danger disabled:opacity-40" disabled={isLive} onClick={() => setDel(t)}>
            <Trash2 className="size-4" />
          </IconButton>
        )}
        {t.builtIn && <span className="ml-auto inline-flex items-center gap-1 pr-1 text-[11px] text-muted"><Lock className="size-3" /> Built-in</span>}
      </>
    );
    return (
      <div key={t.id} style={{ "--i": i } as React.CSSProperties} className="flex">
        <ThemeCard
          t={t}
          selected={t.id === selectedId}
          published={isLive}
          tabIndex={t.id === selectedId ? 0 : -1}
          onSelect={() => setDraft(t.id)}
          cardRef={(el) => { cards.current[i] = el; }}
          actions={canCreate || (!t.builtIn && (canUpdate || canDelete)) || t.builtIn ? actions : undefined}
        />
      </div>
    );
  };

  return (
    <div className="grid items-start gap-5 xl:grid-cols-[minmax(0,1fr)_320px]">
      <div className="flex flex-col gap-4">
        <Card>
          <div className="flex flex-wrap items-start gap-4">
            <span className="flex size-10 shrink-0 items-center justify-center rounded-xl bg-royal/10 text-royal"><Smartphone className="size-5" /></span>
            <div className="min-w-0 flex-1">
              <h2 className="font-display text-[16px] font-bold">Member app colours</h2>
              <p className="mt-0.5 text-sm text-muted">
                Choose the colour theme every person sees in the member app, or create your own. Click a theme to preview it; nothing changes for people until you apply it.
                This does not change the admin panel&apos;s own appearance.
              </p>
              <p className="mt-2 text-[13px]">
                Live now: <strong>{live.name}</strong>
                {data.updatedAt ? <span className="text-muted"> · applied {fmtDateTime(data.updatedAt)}</span> : <span className="text-muted"> · default</span>}
              </p>
            </div>
          </div>
        </Card>

        <div role="radiogroup" aria-label="Member app theme" onKeyDown={onKey} className="flex flex-col gap-5">
          <section className="flex flex-col gap-3">
            <h3 className="eyebrow">Built-in themes</h3>
            <div className="anim-stagger grid gap-4 sm:grid-cols-2 2xl:grid-cols-3">{builtIn.map(card)}</div>
          </section>
          <section className="flex flex-col gap-3">
            <div className="flex items-center justify-between gap-3">
              <h3 className="eyebrow">Your themes</h3>
              {canCreate && <Button size="sm" variant="tonal" icon={<Plus className="size-4" />} onClick={() => setEditor({ id: null, initial: { name: "", primary: selected.primary, deep: selected.deep, background: selected.background, surface: selected.surface, accent: selected.accent } })}>New theme</Button>}
            </div>
            {custom.length ? (
              <div className="anim-stagger grid gap-4 sm:grid-cols-2 2xl:grid-cols-3">{custom.map(card)}</div>
            ) : (
              <Card bodyClass="p-0">
                <EmptyState title="No custom themes yet" body={canCreate ? "Create a theme from scratch, or duplicate a built-in one and adjust its colours." : "Administrators with the Settings create permission can add themes."} />
              </Card>
            )}
          </section>
        </div>

        <div className="sticky bottom-3 z-10 flex flex-wrap items-center gap-3 rounded-2xl border border-line bg-white/95 px-4 py-3 shadow-[var(--shadow-raised)] backdrop-blur" aria-live="polite">
          <p className="min-w-0 flex-1 text-sm">
            {justSaved ? (
              <span className="anim-fade inline-flex items-center gap-1.5 font-semibold text-success"><Check className="size-4" /> Applied. People see it the next time the app opens or refreshes.</span>
            ) : dirty ? (
              <span className="anim-fade">Previewing <strong>{selected.name}</strong>. Not applied yet.</span>
            ) : (
              <span className="text-muted">{selected.name} is live.</span>
            )}
          </p>
          {dirty && <Button size="sm" variant="text" onClick={() => setDraft(null)}>Discard preview</Button>}
          {canUpdate ? (
            <>
              <Button size="sm" icon={<RotateCcw className="size-4" />} disabled={live.id === data.defaultId && !dirty} onClick={() => (live.id === data.defaultId ? setDraft(null) : setConfirm("reset"))}>
                Reset to default
              </Button>
              <Button size="sm" variant="primary" disabled={!dirty} onClick={() => setConfirm("apply")}>Apply to member app</Button>
            </>
          ) : (
            <span className="text-xs text-muted">You can preview themes. Applying one needs the Settings update permission.</span>
          )}
        </div>
      </div>

      <div className="xl:sticky xl:top-20">
        <LivePreview t={selected} name={selected.name} />
      </div>

      <ConfirmDialog
        open={!!confirm}
        onClose={() => setConfirm(null)}
        title={confirm === "reset" ? `Reset the member app to ${defaultTheme.name}?` : `Apply ${target.name} to the member app?`}
        confirmLabel={confirm === "reset" ? `Reset to ${defaultTheme.name}` : "Apply theme"}
        onConfirm={publish}
        body={
          <div className="flex flex-col gap-3">
            <p>This changes the colours for <strong>every person</strong> using the member app. It takes effect the next time the app opens or refreshes. Records, permissions and sign-in are not affected.</p>
            <div className="flex items-center gap-3 rounded-xl border border-line bg-bg px-3 py-2.5">
              <Swatches t={target} size="size-5" />
              <span className="font-semibold">{target.name}</span>
            </div>
          </div>
        }
      />

      <ConfirmDialog
        open={!!del}
        onClose={() => setDel(null)}
        danger
        title={`Delete the ${del?.name ?? ""} theme?`}
        body="This removes the theme from the list. The member app is not affected because only the live theme reaches it."
        confirmLabel="Delete theme"
        onConfirm={async () => {
          try {
            const next = await api<ThemeState>(`/settings/app-themes/${del!.id}`, { method: "DELETE" });
            setData(next);
            if (draft === del!.id) setDraft(null);
            toast(`Deleted ${del!.name}`);
          } catch (e) {
            toast(errMsg(e), "error");
            throw e;
          }
        }}
      />

      {editor && (
        <ThemeEditor
          initial={editor.initial}
          editingId={editor.id}
          onClose={() => setEditor(null)}
          onSaved={(s, name) => {
            setData(s);
            const t = s.themes.find((x) => x.name === name);
            if (t) setDraft(t.id);
            setEditor(null);
            toast(editor.id ? `Saved ${name}` : `Created ${name}. Preview it here, then apply it when ready.`);
          }}
        />
      )}
    </div>
  );
}
