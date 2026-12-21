"use client";
import { useEffect, useRef, useState } from "react";
import { ChevronDown, Download } from "lucide-react";
import { download, errMsg } from "@/lib/api";
import { useToast } from "./overlay";
import { Button, Checkbox } from "./ui";

export type ExportItem = { label: string; run: () => Promise<unknown> };

/** Dropdown of export actions; each runs a server-side export and reports the result. */
export function ExportMenu({ items, label = "Export", sensitive, onSensitive }: { items: ExportItem[]; label?: string; sensitive?: boolean; onSensitive?: (v: boolean) => void }) {
  const [open, setOpen] = useState(false);
  const [busy, setBusy] = useState(false);
  const toast = useToast();
  const ref = useRef<HTMLDivElement>(null);
  useEffect(() => {
    const h = (e: MouseEvent) => !ref.current?.contains(e.target as Node) && setOpen(false);
    document.addEventListener("mousedown", h);
    return () => document.removeEventListener("mousedown", h);
  }, []);
  return (
    <div ref={ref} className="relative">
      <Button icon={<Download className="size-4" />} loading={busy} onClick={() => setOpen((o) => !o)} aria-haspopup="menu" aria-expanded={open}>
        {label} <ChevronDown className={`size-4 transition-transform duration-200 ${open ? "rotate-180" : ""}`} />
      </Button>
      {open && (
        <div role="menu" onKeyDown={(e) => e.key === "Escape" && setOpen(false)} className="anim-pop absolute right-0 z-40 mt-1 w-64 rounded-xl border border-line bg-white p-1.5 shadow-[var(--shadow-raised)]">
          {items.map((it) => (
            <button
              key={it.label}
              role="menuitem"
              className="block w-full rounded-lg px-3 py-2 text-left text-sm transition-colors duration-150 hover:bg-bg"
              onClick={async () => {
                setOpen(false);
                setBusy(true);
                try {
                  const name = await it.run();
                  toast(typeof name === "string" ? `Downloaded ${name}` : "Export ready");
                } catch (e) {
                  toast(errMsg(e), "error");
                } finally {
                  setBusy(false);
                }
              }}
            >
              {it.label}
            </button>
          ))}
          {onSensitive && (
            <div className="mt-1 border-t border-line px-3 pt-2 pb-1">
              <Checkbox label="Include full Aadhaar" checked={!!sensitive} onChange={(e) => onSensitive(e.target.checked)} />
            </div>
          )}
        </div>
      )}
    </div>
  );
}

export const exportFile = download;
