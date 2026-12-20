"use client";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { useState } from "react";
import { Lock, Plus } from "lucide-react";
import { DataTable } from "@/components/data-table";
import { FilterBar, useListState } from "@/components/filters";
import { ConfirmDialog, Drawer, Modal, useToast } from "@/components/overlay";
import { PageHeader, RequirePerm } from "@/components/shell";
import { Button, Input, Select, StatusBadge, Tabs, Textarea } from "@/components/ui";
import { ApiError, api, errMsg } from "@/lib/api";
import { useAuth } from "@/lib/auth";
import { fmtDateTime } from "@/lib/format";
import { useApi, useDebounced } from "@/lib/hooks";
import type { Paged, Role } from "@/lib/types";

type Admin = { id: string; name: string; email: string; phone: string | null; status: "ACTIVE" | "DISABLED"; role: { id: string; key: string; name: string }; isSuperAdmin: boolean; lastLoginAt: string | null; createdAt: string };

type Tab = "roles" | "admins";

export default function RolesPage() {
  return (
    <RequirePerm code="roles.read">
      <Roles />
    </RequirePerm>
  );
}

function Roles() {
  const [tab, setTabState] = useState<Tab>(() => (typeof window !== "undefined" ? (new URLSearchParams(window.location.search).get("tab") === "admins" ? "admins" : "roles") : "roles"));
  const setTab = (t: Tab) => {
    setTabState(t);
    window.history.replaceState(null, "", `?tab=${t}`);
  };
  return (
    <>
      <PageHeader title="Roles & Permissions" subtitle="Roles decide what each administrator can see and do. The server enforces every permission." crumbs={[{ label: "Roles & Permissions" }]} />
      <div className="mb-4"><Tabs label="Roles and permissions sections" value={tab} onChange={setTab} tabs={[{ value: "roles", label: "Roles" }, { value: "admins", label: "Administrators" }]} /></div>
      {tab === "roles" && <RoleList />}
      {tab === "admins" && <Admins />}
    </>
  );
}

function RoleList() {
  const router = useRouter();
  const { can } = useAuth();
  const toast = useToast();
  const { data, error, loading, reload } = useApi<Paged<Role>>("/roles", { pageSize: 200 });
  const [creating, setCreating] = useState(false);
  const [name, setName] = useState("");
  const [desc, setDesc] = useState("");
  const [fields, setFields] = useState<Record<string, string>>({});
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState<string | null>(null);
  return (
    <>
      <div className="mb-3 flex justify-end">
        {can("roles.create") && <Button variant="primary" icon={<Plus className="size-4" />} onClick={() => setCreating(true)}>Create role</Button>}
      </div>
      <DataTable
        label="Roles"
        rowKey={(r) => r.id}
        rows={data?.items}
        loading={loading}
        error={error}
        onRetry={reload}
        maxHeight="none"
        onRowClick={(r) => router.push(`/roles/${r.id}`)}
        columns={[
          { key: "name", header: "Role", cell: (r) => <span className="flex items-center gap-2 font-semibold"><Link href={`/roles/${r.id}`} onClick={(e) => e.stopPropagation()} className="hover:underline">{r.name}</Link>{r.isProtected && <Lock className="size-3.5 text-muted" aria-label="Protected" />}</span> },
          { key: "desc", header: "Description", cell: (r) => <span className="line-clamp-1 max-w-md whitespace-normal text-muted">{r.description ?? "—"}</span> },
          { key: "perms", header: "Permissions", align: "right", cell: (r) => r.permissions.length },
          { key: "admins", header: "Administrators", align: "right", cell: (r) => r.adminCount },
          { key: "type", header: "Type", cell: (r) => (r.isSystem ? "Built-in" : "Custom") },
          { key: "updatedAt", header: "Last changed", cell: (r) => fmtDateTime(r.updatedAt) },
        ]}
      />
      <Modal
        open={creating}
        onClose={() => setCreating(false)}
        title="Create role"
        footer={<><Button onClick={() => setCreating(false)}>Cancel</Button><Button variant="primary" loading={busy} disabled={name.trim().length < 2} onClick={async () => {
          setBusy(true);
          setErr(null);
          setFields({});
          try {
            const r = await api<Role>("/roles", { body: { name: name.trim(), description: desc.trim() || undefined, permissions: [] } });
            toast("Role created. Set its permissions next.");
            router.push(`/roles/${r.id}`);
          } catch (e) {
            if (e instanceof ApiError) setFields(e.fields);
            setErr(errMsg(e));
          } finally {
            setBusy(false);
          }
        }}>Create role</Button></>}
      >
        <div className="flex flex-col gap-4">
          <Input label="Role name" required value={name} onChange={(e) => setName(e.target.value)} error={fields.name} data-autofocus />
          <Textarea label="Description" value={desc} onChange={(e) => setDesc(e.target.value)} error={fields.description} />
          {err && <p role="alert" className="text-sm text-danger">{err}</p>}
        </div>
      </Modal>
    </>
  );
}

function Admins() {
  const { can, user } = useAuth();
  const toast = useToast();
  const ls = useListState();
  const q = useDebounced(ls.q);
  const { data, error, loading, reload } = useApi<Paged<Admin>>("/admins", { ...ls.filters, q, page: ls.page, pageSize: ls.pageSize });
  const roles = useApi<Paged<Role>>("/roles", { pageSize: 200 });
  const [edit, setEdit] = useState<Admin | "new" | null>(null);
  const [toggle, setToggle] = useState<Admin | null>(null);
  const [reset, setReset] = useState<Admin | null>(null);
  const roleOpts = (roles.data?.items ?? []).filter((r) => user?.isSuperAdmin || r.key !== "SUPER_ADMIN").map((r) => ({ value: r.id, label: r.name }));

  return (
    <>
      <div className="mb-4">
        <FilterBar q={ls.q} onQ={ls.setQ} placeholder="Search name or email" filters={ls.filters} onFilters={ls.setFilters}
          actions={
            <>
              <div className="w-48"><Select aria-label="Role" placeholder="All roles" value={ls.filters.roleId ?? ""} onChange={(e) => ls.setFilters({ ...ls.filters, roleId: e.target.value })} options={(roles.data?.items ?? []).map((r) => ({ value: r.id, label: r.name }))} /></div>
              <div className="w-40"><Select aria-label="Status" placeholder="Any status" value={ls.filters.status ?? ""} onChange={(e) => ls.setFilters({ ...ls.filters, status: e.target.value })} options={[{ value: "ACTIVE", label: "Active" }, { value: "DISABLED", label: "Disabled" }]} /></div>
              {can("roles.create") && <Button variant="primary" icon={<Plus className="size-4" />} onClick={() => setEdit("new")}>Add administrator</Button>}
            </>
          }
        />
      </div>
      <DataTable
        label="Administrators"
        rowKey={(a) => a.id}
        rows={data?.items}
        total={data?.total}
        page={ls.page}
        pageSize={ls.pageSize}
        onPage={ls.setPage}
        onPageSize={ls.setPageSize}
        loading={loading}
        error={error}
        onRetry={reload}
        columns={[
          { key: "name", header: "Name", cell: (a) => <span className="font-semibold">{a.name}{a.id === user?.id && <span className="ml-1 text-xs font-normal text-muted">(you)</span>}</span> },
          { key: "email", header: "Email", cell: (a) => a.email },
          { key: "phone", header: "Phone", cell: (a) => a.phone ?? "—" },
          { key: "role", header: "Role", cell: (a) => a.role.name },
          { key: "status", header: "Status", cell: (a) => <StatusBadge status={a.status} /> },
          { key: "lastLoginAt", header: "Last sign-in", cell: (a) => fmtDateTime(a.lastLoginAt) },
          { key: "actions", header: "", align: "right", cell: (a) => can("roles.update") && (
            <span className="flex justify-end gap-1">
              <Button size="sm" variant="text" onClick={() => setEdit(a)}>Edit</Button>
              <Button size="sm" variant="text" onClick={() => setReset(a)}>Reset password</Button>
              {a.id !== user?.id && <Button size="sm" variant="text" className={a.status === "ACTIVE" ? "text-danger" : ""} onClick={() => setToggle(a)}>{a.status === "ACTIVE" ? "Disable" : "Enable"}</Button>}
            </span>
          ) },
        ]}
      />
      {edit && <AdminDrawer admin={edit === "new" ? null : edit} roleOpts={roleOpts} onClose={() => setEdit(null)} onSaved={() => { setEdit(null); reload(); }} />}
      <ConfirmDialog
        open={!!toggle}
        onClose={() => setToggle(null)}
        danger={toggle?.status === "ACTIVE"}
        title={toggle?.status === "ACTIVE" ? `Disable ${toggle?.name}?` : `Enable ${toggle?.name}?`}
        body={toggle?.status === "ACTIVE" ? "They are signed out everywhere and cannot sign in until enabled again." : "They can sign in again with their current password."}
        confirmLabel={toggle?.status === "ACTIVE" ? "Disable administrator" : "Enable administrator"}
        onConfirm={async () => {
          await api(`/admins/${toggle!.id}/${toggle!.status === "ACTIVE" ? "disable" : "enable"}`, { body: {} });
          toast(toggle!.status === "ACTIVE" ? "Administrator disabled" : "Administrator enabled");
          reload();
        }}
      />
      {reset && <ResetPassword admin={reset} onClose={() => setReset(null)} />}
    </>
  );
}

function AdminDrawer({ admin, roleOpts, onClose, onSaved }: { admin: Admin | null; roleOpts: { value: string; label: string }[]; onClose: () => void; onSaved: () => void }) {
  const toast = useToast();
  const [v, setV] = useState({ name: admin?.name ?? "", email: admin?.email ?? "", phone: admin?.phone ?? "", password: "", roleId: admin?.role.id ?? "" });
  const [fields, setFields] = useState<Record<string, string>>({});
  const [err, setErr] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const save = async () => {
    setBusy(true);
    setErr(null);
    setFields({});
    try {
      if (!admin) {
        await api("/admins", { body: { name: v.name, email: v.email, phone: v.phone || undefined, password: v.password, roleId: v.roleId } });
        toast("Administrator added");
      } else {
        await api(`/admins/${admin.id}`, { method: "PATCH", body: { name: v.name, email: v.email, phone: v.phone || null } });
        if (v.roleId !== admin.role.id) await api(`/admins/${admin.id}/role`, { method: "PUT", body: { roleId: v.roleId } });
        toast("Administrator saved");
      }
      onSaved();
    } catch (e) {
      if (e instanceof ApiError) setFields(e.fields);
      setErr(errMsg(e));
    } finally {
      setBusy(false);
    }
  };
  return (
    <Drawer open onClose={onClose} title={admin ? `Edit ${admin.name}` : "Add administrator"} footer={<><Button onClick={onClose}>Cancel</Button><Button variant="primary" loading={busy} onClick={save}>{admin ? "Save changes" : "Add administrator"}</Button></>}>
      <div className="flex flex-col gap-4">
        <Input label="Name" required value={v.name} onChange={(e) => setV({ ...v, name: e.target.value })} error={fields.name} />
        <Input label="Email" type="email" required value={v.email} onChange={(e) => setV({ ...v, email: e.target.value })} error={fields.email} />
        <Input label="Phone" prefix="+91" inputMode="numeric" value={v.phone} onChange={(e) => setV({ ...v, phone: e.target.value.replace(/\D/g, "").slice(0, 10) })} error={fields.phone} />
        {!admin && <Input label="Initial password" type="password" autoComplete="new-password" required help="At least 8 characters with a letter and a digit. Share it securely." value={v.password} onChange={(e) => setV({ ...v, password: e.target.value })} error={fields.password} />}
        <Select label="Role" required placeholder="Select role" options={roleOpts} value={v.roleId} onChange={(e) => setV({ ...v, roleId: e.target.value })} error={fields.roleId} help="You can only assign roles whose permissions you hold yourself." />
        {err && <p role="alert" className="rounded-lg bg-danger/10 px-3 py-2 text-sm text-danger">{err}</p>}
      </div>
    </Drawer>
  );
}

function ResetPassword({ admin, onClose }: { admin: Admin; onClose: () => void }) {
  const toast = useToast();
  const [pw, setPw] = useState("");
  const [err, setErr] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  return (
    <Modal open onClose={onClose} title={`Reset password for ${admin.name}?`} footer={<><Button onClick={onClose}>Cancel</Button><Button variant="primary" loading={busy} disabled={pw.length < 8} onClick={async () => {
      setBusy(true);
      setErr(null);
      try {
        await api(`/admins/${admin.id}/reset-password`, { body: { password: pw } });
        toast("Password reset. Their sessions were signed out.");
        onClose();
      } catch (e) {
        setErr(errMsg(e));
      } finally {
        setBusy(false);
      }
    }}>Reset password</Button></>}>
      <Input label="New password" type="password" autoComplete="new-password" value={pw} onChange={(e) => setPw(e.target.value)} help="At least 8 characters with a letter and a digit." data-autofocus />
      {err && <p role="alert" className="mt-3 text-sm text-danger">{err}</p>}
    </Modal>
  );
}
