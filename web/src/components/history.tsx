"use client";
import { fmtDateTime, statusLabel } from "@/lib/format";
import type { HistoryRow } from "@/lib/types";
import { EmptyState, StatusBadge } from "./ui";

const FIELD_LABELS: Record<string, string> = {
  fullName: "Name", fatherOrHusbandName: "Father / husband name", mobile: "Phone no.", aadhaar: "Aadhaar no.", genderId: "Gender", gender: "Gender",
  casteId: "Caste", caste: "Caste", dateOfBirth: "Date of birth", gotraBedagu: "Gotra / bedagu", educationId: "Qualification", education: "Qualification",
  educationOther: "Qualification (other)", occupationId: "Job", occupation: "Job", maritalStatusId: "Marital status", maritalStatus: "Marital status",
  dateOfMarriage: "Date of marriage", agricultureLand: "Agriculture land", ownSite: "Own site", ownBuilding: "Own building", rdNumber: "RD no.",
  postalAddress: "Postal address", remarks: "Remarks", relationshipId: "Relationship", photo: "Photo",
};
export const fieldLabel = (f?: string | null) => (f ? (FIELD_LABELS[f] ?? f.replace(/Id$/, "").replace(/([A-Z])/g, " $1").toLowerCase()) : "");

/** Timeline of approval decisions and record edits. */
export function HistoryList({ rows, emptyText = "No history recorded yet." }: { rows: HistoryRow[]; emptyText?: string }) {
  if (!rows.length) return <EmptyState title="No history yet" body={emptyText} />;
  return (
    <ol className="relative flex flex-col gap-0 border-l border-line pl-5">
      {rows.map((h) => {
        const who = h.reviewer?.name ?? h.actor?.name;
        const decision = ["APPROVED", "DIRECT_APPROVED", "REJECTED", "CORRECTION_REQUESTED", "SUBMITTED", "RESUBMITTED"].includes(h.action);
        return (
          <li key={h.id} className="relative pb-5 last:pb-0">
            <span className="absolute top-1.5 -left-[25px] size-2.5 rounded-full border-2 border-white bg-royal ring-1 ring-line" aria-hidden />
            <div className="flex flex-wrap items-center gap-2">
              {decision ? <StatusBadge status={h.action} /> : <span className="text-sm font-semibold">{statusLabel(h.action)}{h.field ? `: ${fieldLabel(h.field)}` : ""}</span>}
              <span className="text-xs text-muted">{fmtDateTime(h.createdAt)}{who ? ` by ${who}` : ""}</span>
            </div>
            {h.field && (h.oldValue !== undefined || h.newValue !== undefined) && (
              <p className="mt-1 text-sm"><span className="text-muted line-through">{h.oldValue || "empty"}</span> <span aria-hidden>to</span> <span className="font-medium">{h.newValue || "empty"}</span></p>
            )}
            {h.reason && <p className="mt-1 rounded-lg bg-bg px-3 py-2 text-sm">{h.reason}</p>}
          </li>
        );
      })}
    </ol>
  );
}
