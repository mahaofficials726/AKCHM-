"use client";
import { forwardRef, useCallback, useEffect, useId, useLayoutEffect, useRef, useState } from "react";
import { AlertTriangle, Check, Copy, Eye, EyeOff, Inbox, Loader2, RotateCw } from "lucide-react";
import { errMsg } from "@/lib/api";
import { statusLabel } from "@/lib/format";

export function cx(...c: (string | false | null | undefined)[]) {
  return c.filter(Boolean).join(" ");
}

/* ---------- Button ---------- */
type BtnVariant = "primary" | "secondary" | "tonal" | "text" | "danger" | "danger-outline";
const BTN: Record<BtnVariant, string> = {
  primary: "bg-navy text-white hover:bg-navy-2 hover:shadow-[0_6px_16px_-8px_rgba(16,27,58,0.55)] disabled:bg-navy/50 disabled:shadow-none",
  secondary: "bg-white text-navy border border-navy/25 hover:border-navy hover:bg-bg",
  tonal: "bg-royal/10 text-royal hover:bg-royal/15",
  text: "text-royal hover:bg-royal/8",
  danger: "bg-danger text-white hover:bg-danger/90 hover:shadow-[0_6px_16px_-8px_rgba(210,63,63,0.55)] disabled:shadow-none",
  "danger-outline": "bg-white text-danger border border-danger/40 hover:bg-danger/5",
};
const SIZE = { lg: "h-[52px] px-5 text-[15px]", md: "h-10 px-4 text-sm", sm: "h-8 px-3 text-[13px]" };

export type ButtonProps = React.ButtonHTMLAttributes<HTMLButtonElement> & {
  variant?: BtnVariant;
  size?: keyof typeof SIZE;
  loading?: boolean;
  icon?: React.ReactNode;
  full?: boolean;
};
export const Button = forwardRef<HTMLButtonElement, ButtonProps>(function Button(
  { variant = "secondary", size = "md", loading, icon, full, className, children, disabled, type = "button", ...rest },
  ref,
) {
  return (
    <button
      ref={ref}
      type={type}
      disabled={disabled || loading}
      aria-busy={loading || undefined}
      className={cx(
        "press inline-flex items-center justify-center gap-2 rounded-[10px] font-semibold whitespace-nowrap disabled:cursor-not-allowed disabled:opacity-60",
        BTN[variant],
        SIZE[size],
        full && "w-full",
        className,
      )}
      {...rest}
    >
      {loading ? <Loader2 className="size-4 animate-spin" aria-hidden /> : icon}
      {children}
    </button>
  );
});

export function IconButton({ label, children, className, ...rest }: React.ButtonHTMLAttributes<HTMLButtonElement> & { label: string }) {
  return (
    <button type="button" aria-label={label} title={label} className={cx("press inline-flex size-9 items-center justify-center rounded-[10px] text-muted hover:bg-bg hover:text-ink", className)} {...rest}>
      {children}
    </button>
  );
}

/* ---------- Field wrapper ---------- */
export function Field({
  label, help, error, required, children, id, className,
}: { label?: string; help?: string; error?: string; required?: boolean; children: React.ReactNode; id?: string; className?: string }) {
  return (
    <div className={cx("flex flex-col gap-1.5", className)}>
      {label && (
        <label htmlFor={id} className="text-[13px] font-semibold text-ink">
          {label}
          {required && <span className="text-danger" aria-hidden> *</span>}
        </label>
      )}
      {children}
      {error ? (
        <p id={id ? `${id}-err` : undefined} className="text-xs font-medium text-danger" role="alert">{error}</p>
      ) : help ? (
        <p id={id ? `${id}-help` : undefined} className="text-xs text-muted">{help}</p>
      ) : null}
    </div>
  );
}

export const inputCls = (err?: boolean) =>
  cx(
    "h-10 w-full rounded-[10px] border bg-white px-3 text-sm text-ink placeholder:text-muted/80 outline-none",
    "transition-[border-color,box-shadow,background-color] duration-200 ease-[var(--ease-out)]",
    err ? "border-danger focus:ring-4 focus:ring-danger/15" : "border-line enabled:hover:border-[#C5D0E2] focus:border-royal focus:ring-4 focus:ring-royal/15",
    "disabled:bg-bg disabled:text-muted",
  );

type InputProps = React.InputHTMLAttributes<HTMLInputElement> & { label?: string; help?: string; error?: string; prefix?: string };
export const Input = forwardRef<HTMLInputElement, InputProps>(function Input({ label, help, error, prefix, id, className, required, type, ...rest }, ref) {
  const auto = useId();
  const fid = id ?? auto;
  const [show, setShow] = useState(false);
  const isPw = type === "password";
  const input = (
    <input
      ref={ref}
      id={fid}
      type={isPw && show ? "text" : type}
      required={required}
      aria-invalid={!!error || undefined}
      aria-describedby={error ? `${fid}-err` : help ? `${fid}-help` : undefined}
      className={cx(inputCls(!!error), isPw && "pr-10", className)}
      {...rest}
    />
  );
  return (
    <Field label={label} help={help} error={error} required={required} id={fid}>
      <div className="flex gap-2">
        {prefix && <span className="flex h-10 w-14 shrink-0 items-center justify-center rounded-[10px] border border-line bg-white text-sm text-muted">{prefix}</span>}
        <div className="relative w-full">
          {input}
          {isPw && (
            <button type="button" onClick={() => setShow((s) => !s)} aria-label={show ? "Hide password" : "Show password"} className="absolute top-1/2 right-2 -translate-y-1/2 rounded p-1 text-muted transition-colors duration-150 hover:text-ink">
              {show ? <EyeOff key="off" className="anim-fade size-4" /> : <Eye key="on" className="anim-fade size-4" />}
            </button>
          )}
        </div>
      </div>
    </Field>
  );
});

type SelectProps = React.SelectHTMLAttributes<HTMLSelectElement> & {
  label?: string; help?: string; error?: string; options: { value: string; label: string }[]; placeholder?: string;
};
export const Select = forwardRef<HTMLSelectElement, SelectProps>(function Select({ label, help, error, options, placeholder, id, className, required, ...rest }, ref) {
  const auto = useId();
  const fid = id ?? auto;
  return (
    <Field label={label} help={help} error={error} required={required} id={fid}>
      <select ref={ref} id={fid} required={required} aria-invalid={!!error || undefined} className={cx(inputCls(!!error), "pr-8", className)} {...rest}>
        {placeholder !== undefined && <option value="">{placeholder}</option>}
        {options.map((o) => (
          <option key={o.value} value={o.value}>{o.label}</option>
        ))}
      </select>
    </Field>
  );
});

type TextareaProps = React.TextareaHTMLAttributes<HTMLTextAreaElement> & { label?: string; help?: string; error?: string };
export const Textarea = forwardRef<HTMLTextAreaElement, TextareaProps>(function Textarea({ label, help, error, id, className, required, ...rest }, ref) {
  const auto = useId();
  const fid = id ?? auto;
  return (
    <Field label={label} help={help} error={error} required={required} id={fid}>
      <textarea ref={ref} id={fid} required={required} aria-invalid={!!error || undefined} className={cx(inputCls(!!error), "h-auto min-h-20 py-2", className)} {...rest} />
    </Field>
  );
});

export function Checkbox({ label, className, ...rest }: React.InputHTMLAttributes<HTMLInputElement> & { label?: React.ReactNode }) {
  return (
    <label className={cx("inline-flex cursor-pointer items-center gap-2 text-sm", rest.disabled && "cursor-not-allowed opacity-50", className)}>
      <input type="checkbox" className="size-4 rounded-[5px] accent-navy" {...rest} />
      {label}
    </label>
  );
}

export function Switch({ checked, onChange, label, disabled }: { checked: boolean; onChange: (v: boolean) => void; label: string; disabled?: boolean }) {
  return (
    <button
      type="button"
      role="switch"
      aria-checked={checked}
      aria-label={label}
      disabled={disabled}
      onClick={() => onChange(!checked)}
      className={cx("relative inline-flex h-6 w-11 shrink-0 items-center rounded-full transition-colors duration-200 ease-[var(--ease-out)] disabled:opacity-50", checked ? "bg-royal" : "bg-line hover:bg-[#D3DCEA]")}
    >
      <span className={cx("inline-block size-5 rounded-full bg-white shadow transition-transform duration-200 ease-[var(--ease-out)]", checked ? "translate-x-5" : "translate-x-0.5")} />
    </button>
  );
}

/** Yes / No / Any segmented control for boolean fields. */
export function YesNo({ label, value, onChange, allowAny = true }: { label: string; value: boolean | null | undefined; onChange: (v: boolean | null) => void; allowAny?: boolean }) {
  const opts: { v: boolean | null; t: string }[] = [...(allowAny ? [{ v: null, t: "Any" }] : []), { v: true, t: "Yes" }, { v: false, t: "No" }];
  return (
    <fieldset className="flex flex-col gap-1.5">
      <legend className="mb-1.5 text-[13px] font-semibold">{label}</legend>
      <div className="inline-flex h-10 rounded-[10px] border border-line bg-white p-0.5">
        {opts.map((o) => {
          const on = (value ?? null) === o.v;
          return (
            <button key={o.t} type="button" aria-pressed={on} onClick={() => onChange(o.v)} className={cx("flex-1 rounded-[8px] px-3 text-sm font-medium transition-colors duration-150", on ? "bg-navy text-white" : "text-muted hover:bg-bg hover:text-ink")}>
              {o.t}
            </button>
          );
        })}
      </div>
    </fieldset>
  );
}

/* ---------- Feedback ---------- */
export function Skeleton({ className }: { className?: string }) {
  return <div className={cx("skeleton h-4", className)} aria-hidden />;
}

export function Spinner({ label = "Loading" }: { label?: string }) {
  return (
    <div role="status" className="flex items-center gap-2 p-6 text-muted">
      <Loader2 className="size-5 animate-spin" aria-hidden /> <span>{label}…</span>
    </div>
  );
}

export function EmptyState({ title, body, action, icon }: { title: string; body?: string; action?: React.ReactNode; icon?: React.ReactNode }) {
  return (
    <div className="anim-fade flex flex-col items-center justify-center gap-2 px-6 py-12 text-center">
      <div className="mb-1 flex size-12 items-center justify-center rounded-full bg-royal/8 text-royal">{icon ?? <Inbox className="size-6" aria-hidden />}</div>
      <p className="font-display text-[15px] font-bold">{title}</p>
      {body && <p className="max-w-md text-sm text-muted">{body}</p>}
      {action && <div className="mt-2">{action}</div>}
    </div>
  );
}

export function ErrorState({ error, onRetry, title }: { error: unknown; onRetry?: () => void; title?: string }) {
  const status = (error as { status?: number })?.status;
  return (
    <div role="alert" className="anim-fade flex flex-col items-center justify-center gap-2 px-6 py-12 text-center">
      <div className="mb-1 flex size-12 items-center justify-center rounded-full bg-danger/10 text-danger"><AlertTriangle className="size-6" aria-hidden /></div>
      <p className="font-display text-[15px] font-bold">{title ?? (status === 403 ? "You do not have access to this" : "This could not be loaded")}</p>
      <p className="max-w-md text-sm text-muted">{errMsg(error)}</p>
      {onRetry && status !== 403 && (
        <Button size="sm" icon={<RotateCw className="size-4" />} onClick={onRetry} className="mt-2">Try again</Button>
      )}
    </div>
  );
}

const TONE: Record<string, string> = {
  APPROVED: "success", ACTIVE: "success", DIRECT_APPROVED: "success", ENABLED: "success",
  PENDING: "warning", CORRECTION_REQUESTED: "warning", RESUBMITTED: "info", SUBMITTED: "info",
  REJECTED: "danger", DISABLED: "danger", INACTIVE: "neutral", ARCHIVED: "neutral", DRAFT: "neutral",
};
const TONE_CLS: Record<string, string> = {
  success: "bg-success/10 text-success",
  warning: "bg-warning/10 text-warning",
  danger: "bg-danger/10 text-danger",
  info: "bg-info/10 text-info",
  neutral: "bg-neutral/10 text-neutral",
};
export function StatusBadge({ status, label, tone }: { status?: string | null; label?: string; tone?: keyof typeof TONE_CLS }) {
  const t = tone ?? TONE[status ?? ""] ?? "neutral";
  return (
    <span className={cx("inline-flex items-center gap-1.5 rounded-full px-2.5 py-0.5 text-xs font-semibold whitespace-nowrap", TONE_CLS[t])}>
      <span className="size-1.5 rounded-full bg-current" aria-hidden />
      {label ?? statusLabel(status)}
    </span>
  );
}

export function IdBadge({ value, placeholder = "Not issued" }: { value?: string | null; placeholder?: string }) {
  const [done, setDone] = useState(false);
  if (!value) return <span className="text-sm text-muted">{placeholder}</span>;
  return (
    <span className="inline-flex items-center gap-1 rounded-md border border-line bg-bg py-0.5 pr-1 pl-2 text-[13px] whitespace-nowrap">
      <span className="id-text">{value}</span>
      <button
        type="button"
        aria-label={`Copy ${value}`}
        title="Copy"
        className="rounded p-0.5 text-muted transition-colors duration-150 hover:text-ink"
        onClick={(e) => {
          e.stopPropagation();
          void navigator.clipboard?.writeText(value);
          setDone(true);
          setTimeout(() => setDone(false), 1200);
        }}
      >
        {done ? <Check key="done" className="anim-pop-left size-3.5 text-success" /> : <Copy key="copy" className="anim-fade size-3.5" />}
      </button>
    </span>
  );
}

export function Card({ title, action, children, className, bodyClass }: { title?: React.ReactNode; action?: React.ReactNode; children: React.ReactNode; className?: string; bodyClass?: string }) {
  return (
    <section className={cx("rounded-2xl border border-line bg-white", className)}>
      {(title || action) && (
        <header className="flex items-center justify-between gap-3 border-b border-line px-5 py-3.5">
          {title && <h2 className="font-display text-[16px] font-bold">{title}</h2>}
          {action}
        </header>
      )}
      <div className={cx("p-5", bodyClass)}>{children}</div>
    </section>
  );
}

/** Label/value grid for detail screens. */
export function DL({ items, cols = 2 }: { items: [string, React.ReactNode][]; cols?: 1 | 2 | 3 }) {
  return (
    <dl className={cx("grid gap-x-6 gap-y-4", cols === 1 ? "grid-cols-1" : cols === 2 ? "grid-cols-1 sm:grid-cols-2" : "grid-cols-1 sm:grid-cols-2 lg:grid-cols-3")}>
      {items.map(([k, v]) => (
        <div key={k} className="min-w-0">
          <dt className="text-xs font-medium text-muted">{k}</dt>
          <dd className="mt-0.5 text-sm break-words">{v === null || v === undefined || v === "" ? "—" : v}</dd>
        </div>
      ))}
    </dl>
  );
}

/* ---------- Tabs ---------- */
const useIsoLayoutEffect = typeof window === "undefined" ? useEffect : useLayoutEffect;

export function Tabs<T extends string>({ tabs, value, onChange, label }: { tabs: { value: T; label: string; count?: number }[]; value: T; onChange: (v: T) => void; label: string }) {
  const listRef = useRef<HTMLDivElement>(null);
  // Position of the sliding underline; `ready` stays false until the first measure so it does not sweep in from 0.
  const [bar, setBar] = useState<{ x: number; w: number; ready: boolean; animate: boolean }>({ x: 0, w: 0, ready: false, animate: false });
  const measure = useCallback(() => {
    const el = listRef.current?.querySelector<HTMLElement>('[aria-selected="true"]');
    if (!el) return;
    setBar((b) => ({ x: el.offsetLeft, w: el.offsetWidth, ready: true, animate: b.ready }));
  }, []);
  const key = tabs.map((t) => `${t.value}:${t.label}:${t.count ?? ""}`).join("|");
  useIsoLayoutEffect(measure, [measure, value, key]);
  useEffect(() => {
    const el = listRef.current;
    if (!el || typeof ResizeObserver === "undefined") return;
    const ro = new ResizeObserver(() => measure());
    ro.observe(el);
    return () => ro.disconnect();
  }, [measure]);
  return (
    <div ref={listRef} role="tablist" aria-label={label} className="relative flex gap-1 overflow-x-auto border-b border-line">
      {tabs.map((t) => {
        const on = t.value === value;
        return (
          <button
            key={t.value}
            role="tab"
            aria-selected={on}
            tabIndex={on ? 0 : -1}
            onClick={() => onChange(t.value)}
            onKeyDown={(e) => {
              const i = tabs.findIndex((x) => x.value === value);
              if (e.key === "ArrowRight") onChange(tabs[(i + 1) % tabs.length].value);
              if (e.key === "ArrowLeft") onChange(tabs[(i - 1 + tabs.length) % tabs.length].value);
            }}
            className={cx(
              "-mb-px flex items-center gap-2 rounded-t-lg border-b-2 px-3.5 py-2.5 text-sm font-semibold whitespace-nowrap transition-colors duration-200",
              on ? "text-royal" : "text-muted hover:bg-bg/70 hover:text-ink",
              // Until the underline has been measured, the active tab draws its own border.
              on && !bar.ready ? "border-royal" : "border-transparent",
            )}
          >
            {t.label}
            {t.count !== undefined && <span className={cx("num rounded-full px-1.5 text-xs transition-colors duration-200", on ? "bg-royal/10" : "bg-bg")}>{t.count}</span>}
          </button>
        );
      })}
      <span
        aria-hidden
        className={cx("pointer-events-none absolute bottom-0 left-0 h-0.5 rounded-full bg-royal", !bar.ready && "opacity-0", bar.animate && "transition-[transform,width] duration-[250ms] ease-[var(--ease-out)]")}
        style={{ width: bar.w, transform: `translateX(${bar.x}px)` }}
      />
    </div>
  );
}

/** Animated expand/collapse region. Content stays mounted, so it keeps its state while hidden. */
export function Collapse({ open, children, className, id }: { open: boolean; children: React.ReactNode; className?: string; id?: string }) {
  return (
    <div id={id} className={cx("expand-region", className)} data-open={open} aria-hidden={!open || undefined} inert={!open || undefined}>
      <div>{children}</div>
    </div>
  );
}
