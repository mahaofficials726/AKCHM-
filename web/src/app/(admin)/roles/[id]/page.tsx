"use client";
import { useParams, useRouter } from "next/navigation";
import { useEffect, useMemo, useState } from "react";
import { Info, Lock, Trash2 } from "lucide-react";
import { ConfirmDialog, useToast } from "@/components/overlay";
import { PageHeader, RequirePerm } from "@/components/shell";
import { Button, Card, ErrorState, Input, Skeleton, Textarea, cx } from "@/components/ui";
import { ApiError, api, errMsg } from "@/lib/api";
import { useAuth, type PermCode } from "@/lib/auth";
import { useApi } from "@/lib/hooks";
import type { Role } from "@/lib/types";

type Catalogue = { actions: (string | { key: string; label: string })[]; modules: { key: string; label: string; permissions: { code: string; action: string; label: string; meaningful: boolean }[] }[] };

const ACTION_LABEL: Record<string, string> = { create: "Create", read: "Read", update: "Update", delete: "Delete", approve: "Approve", reject: "Reject", export: "Export", archive: "Archive", directApproval: "Direct approval", viewSensitive: "View sensitive fields" };

export default function RoleEditorPage() {
  return (
    <RequirePerm code="roles.read">
      <RoleEditor />
    </RequirePerm>
  );
}

function RoleEditor() {
  const { id } = useParams<{ id: string }>();
  const router = useRouter();
  const toast = useToast();
  const { can } = useAuth();
  const role = useApi<Role>(`/roles/${id}`);
  const cat = useApi<Catalogue>("/permissions");
  const [sel, setSel] = useState<Set<string>>(new Set());
  const [meta, setMeta] = useState({ name: "", description: "" });
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState<string | null>(null);
  const [del, setDel] = useState(false);

  useEffect(() => {
    if (role.data) {
      setSel(new Set(role.data.permissions));
      setMeta({ name: role.data.name, description: role.data.description ?? "" });
    }
  }, [role.data]);

  const r = role.data;
  // doc 11 shows actions as strings; the server returns {key,label}. Accept both.
  const actions = (cat.data?.actions ?? []).map((a) => (typeof a === "string" ? { key: a, label: ACTION_LABEL[a] ?? a } : a));
  const readOnly = !r || r.isProtected || r.key === "SUPER_ADMIN" || !can("roles.update");
  const delegable = (code: string) => can(code as PermCode);
  const allCodes = useMemo(() => cat.data?.modules.flatMap((m) => m.permissions.map((p) => p.code)) ?? [], [cat.data]);
  const dirty = !!r && (sel.size !== r.permissions.length || r.permissions.some((p) => !sel.has(p)) || meta.name !== r.name || meta.description !== (r.description ?? ""));

  if (role.error || cat.error) return <Card><ErrorState error={role.error ?? cat.error} onRetry={() => { role.reload(); cat.reload(); }} /></Card>;
  if (!r || !cat.data) return <div className="flex flex-col gap-4"><Skeleton className="h-8 w-72" /><Skeleton className="h-[500px] w-full" /></div>;

  const toggleMany = (codes: string[], on: boolean) => {
    const n = new Set(sel);
    codes.filter(delegable).forEach((c) => (on ? n.add(c) : n.delete(c)));
    setSel(n);
  };
  const editable = allCodes.filter(delegable);
  const roleAllOn = editable.length > 0 && editable.every((c) => sel.has(c));

  async function save() {
    if (!r) return;
    setBusy(true);
    setErr(null);
    try {
      if (meta.name !== r.name || meta.description !== (r.description ?? "")) await api(`/roles/${r.id}`, { method: "PATCH", body: { name: meta.name, description: meta.description || null } });
      await api(`/roles/${r.id}/permissions`, { method: "PUT", body: { permissions: [...sel] } });
      toast("Role saved. Changes apply when affected administrators' sessions refresh (within 15 minutes) or at their next sign-in.");
      role.reload();
    } catch (e) {
      const nd = e instanceof ApiError ? (e.details?.notDelegable as string[] | undefined) : undefined;
      setErr(nd?.length ? `You cannot grant or remove permissions you do not hold: ${nd.join(", ")}.` : errMsg(e));
    } finally {
      setBusy(false);
    }
  }

  return (
    <>
      <PageHeader
        title={r.name}
        crumbs={[{ label: "Roles & Permissions", href: "/roles" }, { label: r.name }]}
        subtitle={<span className="flex items-center gap-2">{r.isProtected && <Lock className="size-4" />}{r.isProtected ? "Protected system role. It always holds every permission and cannot be edited or deleted." : `${sel.size} of ${allCodes.length} permissions. ${r.adminCount} administrator(s) have this role.`}</span>}
        actions={!readOnly && (
          <>
            {!r.isSystem && can("roles.delete") && <Button variant="danger-outline" icon={<Trash2 className="size-4" />} onClick={() => setDel(true)}>Delete role</Button>}
            <Button variant="primary" loading={busy} disabled={!dirty} onClick={save}>Save role</Button>
          </>
        )}
      />

      <div className="mb-4 flex items-start gap-2 rounded-xl border border-royal/20 bg-royal/5 px-4 py-3 text-sm">
        <Info className="mt-0.5 size-4 shrink-0 text-royal" />
        <p>Permission changes apply after the administrator&apos;s session refreshes (within 15 minutes) or at their next sign-in. Greyed-out boxes are permissions you do not hold, so you cannot grant or remove them.</p>
      </div>

      {!readOnly && (
        <Card className="mb-5">
          <div className="grid grid-cols-1 gap-4 md:grid-cols-2">
            <Input label="Role name" value={meta.name} onChange={(e) => setMeta({ ...meta, name: e.target.value })} />
            <Textarea label="Description" rows={2} value={meta.description} onChange={(e) => setMeta({ ...meta, description: e.target.value })} />
          </div>
        </Card>
      )}

      {err && <p role="alert" className="mb-4 rounded-lg bg-danger/10 px-4 py-3 text-sm text-danger">{err}</p>}

      <div className="overflow-hidden rounded-2xl border border-line bg-white">
        <div className="overflow-x-auto">
          <table className="w-full min-w-[1100px] border-separate border-spacing-0 text-sm">
            <caption className="sr-only">Permission matrix for {r.name}</caption>
            <thead>
              <tr>
                <th scope="col" className="eyebrow sticky left-0 z-10 border-b border-line bg-[#F8FAFD] px-4 py-3 text-left">
                  <label className="flex items-center gap-2 normal-case">
                    <input type="checkbox" className="size-4 accent-navy" aria-label="Select all permissions for this role" disabled={readOnly} checked={readOnly ? sel.size === allCodes.length : roleAllOn} onChange={(e) => toggleMany(allCodes, e.target.checked)} />
                    <span className="text-[11px] tracking-[0.8px] uppercase">Module</span>
                  </label>
                </th>
                {actions.map((a) => (
                  <th key={a.key} scope="col" className="eyebrow border-b border-line bg-[#F8FAFD] px-2 py-3 text-center">{a.label}</th>
                ))}
              </tr>
            </thead>
            <tbody>
              {cat.data.modules.map((m) => {
                const codes = m.permissions.map((p) => p.code);
                const mine = codes.filter(delegable);
                const rowOn = mine.length > 0 && mine.every((c) => sel.has(c));
                return (
                  <tr key={m.key} className="hover:bg-[#F8FAFD]">
                    <th scope="row" className="sticky left-0 z-10 border-b border-line bg-white px-4 py-2.5 text-left font-semibold">
                      <label className="flex items-center gap-2">
                        <input type="checkbox" className="size-4 accent-navy" aria-label={`Select all ${m.label} permissions`} disabled={readOnly || !mine.length} checked={readOnly ? codes.every((c) => sel.has(c)) : rowOn} onChange={(e) => toggleMany(codes, e.target.checked)} />
                        {m.label}
                      </label>
                    </th>
                    {actions.map(({ key: a, label: al }) => {
                      const p = m.permissions.find((x) => x.action === a);
                      if (!p) return <td key={a} className="border-b border-line" />;
                      const disabled = readOnly || !delegable(p.code);
                      return (
                        <td key={a} className={cx("border-b border-line px-2 py-2.5 text-center", !p.meaningful && "bg-bg/60")}>
                          <input
                            type="checkbox"
                            className="size-4 accent-navy disabled:opacity-40"
                            aria-label={`${m.label}: ${al}`}
                            title={!p.meaningful ? "Grantable, but no screen uses this permission yet" : !delegable(p.code) ? "You do not hold this permission, so you cannot change it" : undefined}
                            checked={sel.has(p.code)}
                            disabled={disabled}
                            onChange={(e) => toggleMany([p.code], e.target.checked)}
                          />
                        </td>
                      );
                    })}
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>
        <p className="border-t border-line px-4 py-2.5 text-xs text-muted">Shaded cells are grantable but not checked by any screen yet.</p>
      </div>

      <ConfirmDialog
        open={del}
        onClose={() => setDel(false)}
        danger
        title={`Delete role ${r.name}?`}
        body={r.adminCount ? `${r.adminCount} administrator(s) still have this role. Move them to another role first.` : "The role is removed permanently."}
        confirmLabel="Delete role"
        onConfirm={async () => {
          await api(`/roles/${r.id}`, { method: "DELETE" });
          toast("Role deleted");
          router.push("/roles");
        }}
      />
    </>
  );
}
