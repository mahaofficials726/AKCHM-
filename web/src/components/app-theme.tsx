"use client";
import { useRef, useState } from "react";
import { Bell, Check, ClipboardList, Home, RotateCcw, Smartphone, User, Users } from "lucide-react";
import { ConfirmDialog, useToast } from "./overlay";
import { Button, Card, ErrorState, Skeleton, cx } from "./ui";
import { api, errMsg } from "@/lib/api";
import { useAuth } from "@/lib/auth";
import { fmtDateTime } from "@/lib/format";
import { useApi } from "@/lib/hooks";

export type AppThemePreset = { id: string; name: string; primary: string; deep: string; background: string; surface: string };
type ThemeState = { current: AppThemePreset & { version: string }; presets: AppThemePreset[]; defaultId: string; updatedAt: string | null };

const BLURB: Record<string, string> = {
  "royal-blue": "Confident and familiar. The default.",
  "emerald-luxe": "Calm, rich greens with a premium feel.",
  "indigo-lavender": "Soft and modern with a gentle violet tint.",
  "teal-champagne": "Fresh teal on a light, airy base.",
};

/** CSS variables for a preset, consumed by the previews below (they transition smoothly when changed). */
function vars(t: AppThemePreset): React.CSSProperties {
  return { "--t-primary": t.primary, "--t-deep": t.deep, "--t-bg": t.background, "--t-surface": t.surface } as React.CSSProperties;
}
const TX = "transition-[background-color,color,border-color,box-shadow] duration-300 ease-[var(--ease-out)]";

/* ---------- Miniature preview inside each card ---------- */
function MiniPreview({ t }: { t: AppThemePreset }) {
  return (
    <div style={vars(t)} className="overflow-hidden rounded-xl border border-line" aria-hidden>
      <div className="flex h-[132px]">
        {/* Mini navigation rail */}
        <div className="flex w-9 flex-col items-center gap-2 bg-[var(--t-deep)] py-2.5">
          <span className="size-4 rounded-md bg-white/90" />
          <span className="h-1.5 w-4 rounded-full bg-[var(--t-primary)]" />
          <span className="h-1.5 w-4 rounded-full bg-white/30" />
          <span className="h-1.5 w-4 rounded-full bg-white/30" />
        </div>
        <div className="flex flex-1 flex-col gap-2 bg-[var(--t-bg)] p-2.5">
          <div className="flex items-center justify-between">
            <span className="h-2 w-14 rounded-full bg-[var(--t-deep)]/80" />
            <span className="size-3.5 rounded-full bg-[color-mix(in_srgb,var(--t-primary)_18%,white)]" />
          </div>
          <div className="flex flex-col gap-1.5 rounded-lg bg-[var(--t-surface)] p-2 shadow-[0_1px_3px_rgba(16,27,58,0.08)]">
            <span className="h-1.5 w-16 rounded-full bg-[var(--t-deep)]/70" />
            <span className="h-1.5 w-24 rounded-full bg-[#d9dfe9]" />
            <span className="mt-0.5 inline-flex h-4 w-14 items-center justify-center rounded-md bg-[var(--t-primary)]">
              <span className="h-1 w-7 rounded-full bg-white/90" />
            </span>
          </div>
          <div className="flex gap-1.5">
            <span className="h-5 flex-1 rounded-md bg-[var(--t-surface)] shadow-[0_1px_2px_rgba(16,27,58,0.06)]" />
            <span className="h-5 flex-1 rounded-md bg-[color-mix(in_srgb,var(--t-primary)_14%,white)]" />
          </div>
        </div>
      </div>
    </div>
  );
}

function ThemeCard({ t, selected, published, onSelect, tabIndex, cardRef }: { t: AppThemePreset; selected: boolean; published: boolean; onSelect: () => void; tabIndex: number; cardRef: (el: HTMLButtonElement | null) => void }) {
  return (
    <button
      ref={cardRef}
      type="button"
      role="radio"
      aria-checked={selected}
      tabIndex={tabIndex}
      onClick={onSelect}
      data-testid={`theme-${t.id}`}
      className={cx(
        "group relative flex w-full flex-col gap-3 rounded-2xl border bg-white p-3 text-left",
        "transition-[transform,box-shadow,border-color] duration-200 ease-[var(--ease-out)]",
        "hover:-translate-y-0.5 hover:shadow-[0_12px_28px_-14px_rgba(16,27,58,0.28)] active:translate-y-0 motion-reduce:hover:translate-y-0",
        selected ? "border-transparent ring-2 ring-[var(--ring)] ring-offset-2" : "border-line hover:border-[#C5D0E2]",
      )}
      style={{ "--ring": t.primary } as React.CSSProperties}
    >
      <MiniPreview t={t} />
      <div className="flex items-start gap-2 px-0.5">
        <div className="min-w-0 flex-1">
          <p className="flex items-center gap-2 font-display text-[15px] font-bold">
            {t.name}
            {published && <span className="rounded-full bg-success/10 px-2 py-px text-[11px] font-semibold text-success">Live</span>}
          </p>
          <p className="mt-0.5 text-xs text-muted">{BLURB[t.id]}</p>
          <div className="mt-2 flex gap-1" aria-hidden>
            {[t.primary, t.deep, t.background].map((c) => (
              <span key={c} className="size-4 rounded-full border border-black/10" style={{ background: c }} />
            ))}
          </div>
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
  );
}

/* ---------- Large live preview: a phone showing the member app's home screen ---------- */
function LivePreview({ t }: { t: AppThemePreset }) {
  const nav = [{ icon: Home, label: "Home" }, { icon: Users, label: "Services" }, { icon: ClipboardList, label: "Registrations" }, { icon: User, label: "Profile" }];
  return (
    <figure aria-label={`Preview of the member app in ${t.name}`} style={vars(t)} className="mx-auto w-[272px]">
      <div className="rounded-[34px] bg-[#0d1222] p-2.5 shadow-[0_24px_48px_-20px_rgba(16,27,58,0.45)]">
        <div className={cx("flex h-[520px] flex-col overflow-hidden rounded-[26px] bg-[var(--t-bg)]", TX)}>
          <div className={cx("flex items-center justify-between bg-[var(--t-deep)] px-4 pt-4 pb-5 text-white", TX)}>
            <div>
              <p className="text-[10px] text-white/70">Welcome back</p>
              <p className="font-display text-[15px] font-bold">Community Portal</p>
            </div>
            <span className="flex size-8 items-center justify-center rounded-full bg-white/12"><Bell className="size-4" /></span>
          </div>
          <div className="-mt-3 flex flex-1 flex-col gap-3 overflow-hidden px-3">
            <div className={cx("rounded-2xl bg-[var(--t-surface)] p-3.5 shadow-[0_4px_14px_-6px_rgba(16,27,58,0.18)]", TX)}>
              <span className={cx("inline-block rounded-full bg-[color-mix(in_srgb,var(--t-primary)_14%,white)] px-2 py-0.5 text-[10px] font-semibold text-[var(--t-primary)]", TX)}>Announcement</span>
              <p className="mt-1.5 text-[13px] font-bold text-[var(--t-deep)]">Annual general meeting</p>
              <p className="mt-0.5 text-[11px] leading-4 text-muted">All people are invited to the community hall on Sunday.</p>
              <span className={cx("mt-3 flex h-8 items-center justify-center rounded-lg bg-[var(--t-primary)] text-[12px] font-semibold text-white", TX)}>Register now</span>
            </div>
            <div className="grid grid-cols-2 gap-2">
              {["My registration", "Services"].map((x, i) => (
                <div key={x} className={cx("rounded-xl bg-[var(--t-surface)] p-2.5 shadow-[0_2px_8px_-4px_rgba(16,27,58,0.16)]", TX)}>
                  <span className={cx("mb-1.5 flex size-6 items-center justify-center rounded-lg", TX, i ? "bg-[color-mix(in_srgb,var(--t-deep)_10%,white)] text-[var(--t-deep)]" : "bg-[color-mix(in_srgb,var(--t-primary)_14%,white)] text-[var(--t-primary)]")}>
                    {i ? <Users className="size-3.5" /> : <ClipboardList className="size-3.5" />}
                  </span>
                  <p className="text-[11px] font-semibold text-[var(--t-deep)]">{x}</p>
                </div>
              ))}
            </div>
            <div className={cx("rounded-xl border border-[color-mix(in_srgb,var(--t-deep)_12%,white)] bg-[var(--t-surface)] px-3 py-2 text-[11px] text-muted", TX)}>
              Search services…
            </div>
            <div className="flex items-center gap-2">
              <span className="rounded-full bg-success/12 px-2 py-0.5 text-[10px] font-semibold text-success">Approved</span>
              <span className="rounded-full bg-warning/12 px-2 py-0.5 text-[10px] font-semibold text-warning">Pending</span>
            </div>
          </div>
          <div className={cx("grid grid-cols-4 bg-[var(--t-surface)] px-1 pt-2 pb-3 shadow-[0_-1px_0_rgba(16,27,58,0.06)]", TX)}>
            {nav.map(({ icon: Icon, label }, i) => (
              <span key={label} className="flex flex-col items-center gap-0.5">
                <span className={cx("flex h-6 w-10 items-center justify-center rounded-full", TX, i === 0 ? "bg-[color-mix(in_srgb,var(--t-primary)_16%,white)] text-[var(--t-primary)]" : "text-muted")}>
                  <Icon className="size-3.5" />
                </span>
                <span className={cx("text-[9px] font-semibold", i === 0 ? "text-[var(--t-deep)]" : "text-muted")}>{label}</span>
              </span>
            ))}
          </div>
        </div>
      </div>
      <figcaption className="mt-3 text-center text-xs text-muted">Preview — {t.name}</figcaption>
    </figure>
  );
}

/* ---------- Section ---------- */
export function MemberAppTheme() {
  const { can } = useAuth();
  const toast = useToast();
  const { data, error, reload, setData } = useApi<ThemeState>("/settings/app-theme");
  const [draft, setDraft] = useState<string | null>(null);
  const [confirm, setConfirm] = useState<null | "apply" | "reset">(null);
  const [justSaved, setJustSaved] = useState(false);
  const cards = useRef<(HTMLButtonElement | null)[]>([]);
  const canUpdate = can("settings.update");

  if (error && !data) return <Card><ErrorState error={error} onRetry={reload} title="The member app theme could not be loaded" /></Card>;
  if (!data) {
    return (
      <div className="grid gap-5 xl:grid-cols-[1fr_320px]">
        <div className="grid gap-4 sm:grid-cols-2">{[0, 1, 2, 3].map((i) => <Skeleton key={i} className="h-[230px] w-full rounded-2xl" />)}</div>
        <Skeleton className="h-[560px] w-full rounded-3xl" />
      </div>
    );
  }

  const live = data.current;
  const selectedId = draft ?? live.id;
  const selected = data.presets.find((p) => p.id === selectedId) ?? data.presets[0];
  const dirty = selectedId !== live.id;
  const target = confirm === "reset" ? data.presets.find((p) => p.id === data.defaultId)! : selected;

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
    const i = data.presets.findIndex((p) => p.id === selectedId);
    const d = e.key === "ArrowRight" || e.key === "ArrowDown" ? 1 : e.key === "ArrowLeft" || e.key === "ArrowUp" ? -1 : 0;
    if (!d) return;
    e.preventDefault();
    const n = (i + d + data.presets.length) % data.presets.length;
    setDraft(data.presets[n].id);
    cards.current[n]?.focus();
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
                Choose the colour theme every person sees in the member app. Click a theme to preview it; nothing changes for people until you apply it.
                This does not change the admin panel&apos;s own appearance.
              </p>
              <p className="mt-2 text-[13px]">
                Live now: <strong>{live.name}</strong>
                {data.updatedAt ? <span className="text-muted"> · applied {fmtDateTime(data.updatedAt)}</span> : <span className="text-muted"> · default</span>}
              </p>
            </div>
          </div>
        </Card>

        <div role="radiogroup" aria-label="Member app theme" onKeyDown={onKey} className="anim-stagger grid gap-4 sm:grid-cols-2">
          {data.presets.map((t, i) => (
            <div key={t.id} style={{ "--i": i } as React.CSSProperties} className="flex">
              <ThemeCard
                t={t}
                selected={t.id === selectedId}
                published={t.id === live.id}
                tabIndex={t.id === selectedId ? 0 : -1}
                onSelect={() => setDraft(t.id)}
                cardRef={(el) => { cards.current[i] = el; }}
              />
            </div>
          ))}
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
        <LivePreview t={selected} />
      </div>

      <ConfirmDialog
        open={!!confirm}
        onClose={() => setConfirm(null)}
        title={confirm === "reset" ? "Reset the member app to Royal Blue?" : `Apply ${target.name} to the member app?`}
        confirmLabel={confirm === "reset" ? "Reset to Royal Blue" : "Apply theme"}
        onConfirm={publish}
        body={
          <div className="flex flex-col gap-3">
            <p>This changes the colours for <strong>every person</strong> using the member app. It takes effect the next time the app opens or refreshes. Records, permissions and sign-in are not affected.</p>
            <div className="flex items-center gap-3 rounded-xl border border-line bg-bg px-3 py-2.5" style={vars(target)}>
              <span className="flex gap-1">{[target.primary, target.deep, target.background].map((c) => <span key={c} className="size-5 rounded-full border border-black/10" style={{ background: c }} />)}</span>
              <span className="font-semibold">{target.name}</span>
            </div>
          </div>
        }
      />
    </div>
  );
}
