"use client";
import { createContext, useCallback, useContext, useEffect, useRef, useState } from "react";
import { createPortal } from "react-dom";
import { CheckCircle2, Info, X, XCircle } from "lucide-react";
import { Button, Textarea, cx } from "./ui";

/* ---------- Toasts ---------- */
type Toast = { id: number; kind: "success" | "error" | "info"; text: string };
const ToastCtx = createContext<(text: string, kind?: Toast["kind"]) => void>(() => undefined);

export function ToastProvider({ children }: { children: React.ReactNode }) {
  const [list, setList] = useState<Toast[]>([]);
  const push = useCallback((text: string, kind: Toast["kind"] = "success") => {
    const id = Date.now() + Math.random();
    setList((l) => [...l, { id, kind, text }]);
    setTimeout(() => setList((l) => l.filter((t) => t.id !== id)), kind === "error" ? 7000 : 4000);
  }, []);
  return (
    <ToastCtx.Provider value={push}>
      {children}
      <div aria-live="polite" className="no-print pointer-events-none fixed top-[72px] right-4 z-[100] flex w-[min(380px,calc(100vw-2rem))] flex-col gap-2">
        {list.map((t) => (
          <div key={t.id} role={t.kind === "error" ? "alert" : "status"} className="anim-toast pointer-events-auto flex items-start gap-3 rounded-xl bg-navy px-4 py-3 text-sm text-white shadow-[var(--shadow-raised)]">
            {t.kind === "success" ? <CheckCircle2 className="mt-0.5 size-4 shrink-0 text-[#3CCB8C]" /> : t.kind === "error" ? <XCircle className="mt-0.5 size-4 shrink-0 text-[#F06A6A]" /> : <Info className="mt-0.5 size-4 shrink-0 text-cyan" />}
            <span className="flex-1">{t.text}</span>
            <button aria-label="Dismiss" onClick={() => setList((l) => l.filter((x) => x.id !== t.id))} className="opacity-70 transition-opacity duration-150 hover:opacity-100">
              <X className="size-4" />
            </button>
          </div>
        ))}
      </div>
    </ToastCtx.Provider>
  );
}
export const useToast = () => useContext(ToastCtx);

/* ---------- Presence ---------- */
const EXIT_MS = 200;

/**
 * Keeps a closing layer mounted for its exit animation. While closing it renders the content it
 * last had while open, so a dialog whose body reads from now-cleared state does not collapse mid-fade.
 */
export function usePresence<T extends Record<string, unknown>>(open: boolean, content: T, ms = EXIT_MS): { mounted: boolean; state: "open" | "closed"; content: T } {
  const [held, setHeld] = useState<{ content: T; mounted: boolean }>({ content, mounted: open });
  // Render-phase sync (React's "adjust state on prop change" pattern): settles in one extra pass.
  if (open && (!held.mounted || !shallowEqual(held.content, content))) setHeld({ content, mounted: true });
  useEffect(() => {
    if (open) return;
    const t = setTimeout(() => setHeld((h) => ({ ...h, mounted: false })), prefersReducedMotion() ? 0 : ms);
    return () => clearTimeout(t);
  }, [open, ms]);
  return { mounted: open || held.mounted, state: open ? "open" : "closed", content: open ? content : held.content };
}

function shallowEqual(a: Record<string, unknown>, b: Record<string, unknown>) {
  const ka = Object.keys(a);
  return ka.length === Object.keys(b).length && ka.every((k) => Object.is(a[k], b[k]));
}

export function prefersReducedMotion() {
  return typeof window !== "undefined" && !!window.matchMedia?.("(prefers-reduced-motion: reduce)").matches;
}

/* ---------- Focus-trapped layer ---------- */
function useLayer(open: boolean, onClose: () => void) {
  const ref = useRef<HTMLDivElement>(null);
  const closeRef = useRef(onClose);
  useEffect(() => {
    closeRef.current = onClose;
  });
  useEffect(() => {
    if (!open) return;
    const prev = document.activeElement as HTMLElement | null;
    const el = ref.current;
    const focusables = () => Array.from(el?.querySelectorAll<HTMLElement>('button:not([disabled]),[href],input:not([disabled]),select:not([disabled]),textarea:not([disabled]),[tabindex]:not([tabindex="-1"])') ?? []);
    setTimeout(() => (el?.querySelector<HTMLElement>("[data-autofocus]") ?? focusables()[0])?.focus(), 10);
    const onKey = (e: KeyboardEvent) => {
      if (e.key === "Escape") closeRef.current();
      if (e.key === "Tab") {
        const f = focusables();
        if (!f.length) return;
        if (e.shiftKey && document.activeElement === f[0]) {
          e.preventDefault();
          f[f.length - 1].focus();
        } else if (!e.shiftKey && document.activeElement === f[f.length - 1]) {
          e.preventDefault();
          f[0].focus();
        }
      }
    };
    document.addEventListener("keydown", onKey);
    const ov = document.body.style.overflow;
    document.body.style.overflow = "hidden";
    return () => {
      document.removeEventListener("keydown", onKey);
      document.body.style.overflow = ov;
      prev?.focus?.();
    };
  }, [open]);
  return ref;
}

export function Modal({ open, onClose, title, children, footer, width = "max-w-lg" }: { open: boolean; onClose: () => void; title: string; children: React.ReactNode; footer?: React.ReactNode; width?: string }) {
  const ref = useLayer(open, onClose);
  const p = usePresence(open, { title, children, footer });
  if (!p.mounted || typeof document === "undefined") return null;
  const c = p.content;
  return createPortal(
    <div data-state={p.state} className="anim-backdrop fixed inset-0 z-[90] flex items-center justify-center bg-navy/40 p-4" onMouseDown={(e) => open && e.target === e.currentTarget && onClose()}>
      <div ref={ref} data-state={p.state} role="dialog" aria-modal="true" aria-label={c.title} className={cx("anim-dialog flex max-h-[90vh] w-full flex-col rounded-2xl bg-white shadow-[var(--shadow-raised)]", width)}>
        <div className="flex items-center justify-between border-b border-line px-5 py-4">
          <h2 className="font-display text-[17px] font-bold">{c.title}</h2>
          <button aria-label="Close" onClick={onClose} className="press rounded-lg p-1 text-muted hover:bg-bg hover:text-ink"><X className="size-5" /></button>
        </div>
        <div className="overflow-y-auto px-5 py-4">{c.children}</div>
        {c.footer && <div className="flex flex-wrap justify-end gap-2 border-t border-line px-5 py-3">{c.footer}</div>}
      </div>
    </div>,
    document.body,
  );
}

export function Drawer({ open, onClose, title, children, footer, side = "right", width = "w-[min(480px,100vw)]" }: { open: boolean; onClose: () => void; title: string; children: React.ReactNode; footer?: React.ReactNode; side?: "left" | "right"; width?: string }) {
  const ref = useLayer(open, onClose);
  const p = usePresence(open, { title, children, footer }, 240);
  if (!p.mounted || typeof document === "undefined") return null;
  const c = p.content;
  return createPortal(
    <div data-state={p.state} className="anim-backdrop fixed inset-0 z-[80] bg-navy/40" onMouseDown={(e) => open && e.target === e.currentTarget && onClose()}>
      <div ref={ref} data-state={p.state} role="dialog" aria-modal="true" aria-label={c.title} className={cx("absolute inset-y-0 flex max-h-dvh flex-col bg-white shadow-[var(--shadow-raised)]", side === "right" ? "anim-drawer-right right-0" : "anim-drawer-left left-0", width)}>
        <div className="flex items-center justify-between border-b border-line px-5 py-4">
          <h2 className="font-display text-[17px] font-bold">{c.title}</h2>
          <button aria-label="Close" onClick={onClose} className="press rounded-lg p-1 text-muted hover:bg-bg hover:text-ink"><X className="size-5" /></button>
        </div>
        <div className="min-h-0 flex-1 overflow-y-auto px-5 py-4">{c.children}</div>
        {c.footer && <div className="flex shrink-0 flex-wrap justify-end gap-2 border-t border-line bg-white px-5 py-3">{c.footer}</div>}
      </div>
    </div>,
    document.body,
  );
}

/**
 * Confirmation dialog. With `reason` set, a reason textarea is shown and (if `reasonRequired`)
 * must contain at least `minReason` characters before the confirm button enables.
 */
export function ConfirmDialog({
  open, onClose, title, body, confirmLabel, onConfirm, danger, reason, reasonRequired, minReason = 5, reasonLabel = "Reason",
}: {
  open: boolean; onClose: () => void; title: string; body?: React.ReactNode; confirmLabel: string;
  onConfirm: (reason: string) => Promise<void> | void; danger?: boolean; reason?: boolean; reasonRequired?: boolean; minReason?: number; reasonLabel?: string;
}) {
  const [text, setText] = useState("");
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState<string | null>(null);
  const invalid = reason && reasonRequired && text.trim().length < minReason;
  const close = () => {
    if (busy) return;
    setText("");
    setErr(null);
    onClose();
  };
  return (
    <Modal
      open={open}
      onClose={close}
      title={title}
      footer={
        <>
          <Button onClick={close} disabled={busy}>Cancel</Button>
          <Button
            variant={danger ? "danger" : "primary"}
            loading={busy}
            disabled={!!invalid}
            onClick={async () => {
              setBusy(true);
              setErr(null);
              try {
                await onConfirm(text.trim());
                setText("");
                onClose();
              } catch (e) {
                setErr((e as Error).message);
              } finally {
                setBusy(false);
              }
            }}
          >
            {confirmLabel}
          </Button>
        </>
      }
    >
      {body && <div className="mb-3 text-sm text-ink">{body}</div>}
      {reason && (
        <Textarea
          data-autofocus
          label={reasonLabel}
          required={reasonRequired}
          value={text}
          onChange={(e) => setText(e.target.value)}
          help={reasonRequired ? `At least ${minReason} characters. The applicant and reviewers see this.` : "Optional"}
        />
      )}
      {err && <p role="alert" className="mt-3 rounded-lg bg-danger/10 px-3 py-2 text-sm text-danger">{err}</p>}
    </Modal>
  );
}
