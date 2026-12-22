"use client";
import { useEffect, useState } from "react";
import { LifeBuoy } from "lucide-react";
import { Drawer, useToast } from "@/components/overlay";
import { PageHeader, RequirePerm } from "@/components/shell";
import { Button, Card, DL, EmptyState, ErrorState, Input, Select, Skeleton, StatusBadge, Tabs, Textarea } from "@/components/ui";
import { ApiError, api, errMsg } from "@/lib/api";
import { useAuth } from "@/lib/auth";
import { fmtDateTime } from "@/lib/format";
import { useApi, useDebounced } from "@/lib/hooks";

/**
 * Help & Support: requests people send from the member app (Profile → Help & Support).
 * Officers change the status and write a reply, which the person sees in the app.
 */

type Status = "OPEN" | "IN_PROGRESS" | "RESOLVED" | "CLOSED";
type Ticket = {
  id: string; ticketNo: string; category: string; subject: string; message: string; status: Status;
  adminReply: string | null; repliedAt: string | null; createdAt: string; updatedAt: string;
  account: { id: string; name: string; mobile: string; email: string | null };
};
type Filter = Status | "ALL";

const STATUS: Record<Status, { label: string; tone: "warning" | "info" | "success" | "neutral" }> = {
  OPEN: { label: "Open", tone: "warning" },
  IN_PROGRESS: { label: "In progress", tone: "info" },
  RESOLVED: { label: "Resolved", tone: "success" },
  CLOSED: { label: "Closed", tone: "neutral" },
};

const CATEGORY: Record<string, string> = {
  GENERAL: "General question", REGISTRATION: "Registration", ACCOUNT: "Account / sign-in", DATA_CORRECTION: "Correct my details",
  TECHNICAL: "App problem", PRIVACY: "Privacy", OTHER: "Other / services",
};
const category = (c: string) => CATEGORY[c] ?? c.replace(/_/g, " ").toLowerCase().replace(/^\w/, (x) => x.toUpperCase());

export default function SupportPage() {
  return (
    <RequirePerm code="settings.read">
      <SupportScreen />
    </RequirePerm>
  );
}

function SupportScreen() {
  const [filter, setFilter] = useState<Filter>("OPEN");
  const [q, setQ] = useState("");
  const [page, setPage] = useState(1);
  const query = useDebounced(q.trim());
  useEffect(() => setPage(1), [filter, query]);
  const status = filter === "ALL" ? undefined : filter;
  const { data, error, reload } = useApi<{ items: Ticket[]; total: number; page: number; pageSize: number }>("/support", { status, q: query || undefined, page, pageSize: 25 });
  const [openId, setOpenId] = useState<string | null>(null);
  const selected = data?.items.find((t) => t.id === openId) ?? null;
  const pages = data ? Math.max(1, Math.ceil(data.total / data.pageSize)) : 1;

  return (
    <>
      <PageHeader
        title="Help & Support"
        subtitle="Requests sent from the mobile app. Reply here and the person sees your answer under Help & Support in the app."
        crumbs={[{ label: "Help & Support" }]}
      />
      <div className="mb-4 flex flex-wrap items-end justify-between gap-3">
        <Tabs label="Status" value={filter} onChange={setFilter} tabs={[
          { value: "OPEN", label: "Open" },
          { value: "IN_PROGRESS", label: "In progress" },
          { value: "RESOLVED", label: "Resolved" },
          { value: "CLOSED", label: "Closed" },
          { value: "ALL", label: "All" },
        ]} />
        <div className="w-full sm:w-72">
          <Input label="Search" type="search" placeholder="Ticket, name, mobile or text" value={q} onChange={(e) => setQ(e.target.value)} />
        </div>
      </div>
      <Card bodyClass="p-0">
        {error && !data ? (
          <ErrorState error={error} onRetry={reload} />
        ) : !data ? (
          <div className="p-5"><Skeleton className="h-64 w-full" /></div>
        ) : data.items.length === 0 ? (
          <EmptyState icon={<LifeBuoy className="size-6" aria-hidden />} title={query ? "No matching requests" : "No requests here"} body="Requests people send from Profile → Help & Support in the app appear here." />
        ) : (
          <ul className="divide-y divide-line">
            {data.items.map((t) => (
              <li key={t.id}>
                <button type="button" onClick={() => setOpenId(t.id)} className="flex w-full items-start gap-4 px-5 py-4 text-left transition-colors duration-150 hover:bg-bg focus-visible:bg-bg focus-visible:outline-none">
                  <div className="min-w-0 flex-1">
                    <div className="flex flex-wrap items-center gap-2">
                      <span className="font-mono text-xs text-muted">{t.ticketNo}</span>
                      <p className="font-semibold">{t.subject}</p>
                      <StatusBadge tone={STATUS[t.status].tone} label={STATUS[t.status].label} />
                    </div>
                    <p className="mt-1 line-clamp-2 text-sm text-muted">{t.message}</p>
                    <p className="mt-1.5 text-xs text-muted">
                      {t.account.name} · +91 {t.account.mobile} · {category(t.category)} · {fmtDateTime(t.createdAt)}{t.adminReply ? " · Replied" : ""}
                    </p>
                  </div>
                </button>
              </li>
            ))}
          </ul>
        )}
      </Card>
      {data && pages > 1 && (
        <div className="mt-4 flex items-center justify-end gap-3 text-sm">
          <span className="text-muted">Page {data.page} of {pages}</span>
          <Button size="sm" disabled={page <= 1} onClick={() => setPage(page - 1)}>Previous</Button>
          <Button size="sm" disabled={page >= pages} onClick={() => setPage(page + 1)}>Next</Button>
        </div>
      )}
      <TicketDrawer ticket={selected} onClose={() => setOpenId(null)} onSaved={reload} />
    </>
  );
}

function TicketDrawer({ ticket, onClose, onSaved }: { ticket: Ticket | null; onClose: () => void; onSaved: () => void }) {
  const { can } = useAuth();
  const toast = useToast();
  const [status, setStatus] = useState<Status>("OPEN");
  const [reply, setReply] = useState("");
  const [fields, setFields] = useState<Record<string, string>>({});
  const [busy, setBusy] = useState(false);
  const canUpdate = can("settings.update");

  useEffect(() => {
    if (!ticket) return;
    setStatus(ticket.status);
    setReply(ticket.adminReply ?? "");
    setFields({});
  }, [ticket]);

  const save = async () => {
    if (!ticket) return;
    setBusy(true);
    setFields({});
    try {
      await api(`/support/${ticket.id}`, { method: "PATCH", body: { status, adminReply: reply } });
      toast(`${ticket.ticketNo} saved`);
      onSaved();
      onClose();
    } catch (e) {
      if (e instanceof ApiError) setFields(e.fields);
      toast(errMsg(e), "error");
    } finally {
      setBusy(false);
    }
  };

  return (
    <Drawer open={!!ticket} onClose={onClose} title={ticket ? `${ticket.ticketNo} · ${ticket.subject}` : "Support request"}
      footer={canUpdate && <><Button onClick={onClose}>Cancel</Button><Button variant="primary" loading={busy} onClick={save}>Save</Button></>}>
      {ticket && (
        <div className="flex flex-col gap-5">
          <DL cols={1} items={[
            ["Person", `${ticket.account.name} · +91 ${ticket.account.mobile}${ticket.account.email ? ` · ${ticket.account.email}` : ""}`],
            ["Topic", category(ticket.category)],
            ["Sent", fmtDateTime(ticket.createdAt)],
          ]} />
          <div>
            <p className="mb-1.5 text-[13px] font-semibold">Message</p>
            <p className="whitespace-pre-wrap rounded-xl border border-line bg-bg p-3 text-sm">{ticket.message}</p>
          </div>
          {canUpdate ? (
            <>
              <Select label="Status" value={status} error={fields.status} onChange={(e) => setStatus(e.target.value as Status)}
                options={(Object.keys(STATUS) as Status[]).map((s) => ({ value: s, label: STATUS[s].label }))} />
              <Textarea label="Reply to the person" rows={6} maxLength={4000} value={reply} error={fields.adminReply} onChange={(e) => setReply(e.target.value)}
                help={ticket.repliedAt ? `Last replied ${fmtDateTime(ticket.repliedAt)}. The person sees this in the app.` : "The person sees this under Help & Support in the app."} />
            </>
          ) : (
            <DL cols={1} items={[["Status", STATUS[ticket.status].label], ["Reply", ticket.adminReply ?? "No reply yet."]]} />
          )}
        </div>
      )}
    </Drawer>
  );
}
