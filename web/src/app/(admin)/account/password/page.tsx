"use client";
import { useState } from "react";
import { useToast } from "@/components/overlay";
import { PageHeader } from "@/components/shell";
import { Button, Card, Input } from "@/components/ui";
import { ApiError, api, errMsg } from "@/lib/api";

export default function ChangePasswordPage() {
  const toast = useToast();
  const [cur, setCur] = useState("");
  const [next, setNext] = useState("");
  const [again, setAgain] = useState("");
  const [busy, setBusy] = useState(false);
  const [fields, setFields] = useState<Record<string, string>>({});
  const [err, setErr] = useState<string | null>(null);

  const localErr = next && !/^(?=.*[A-Za-z])(?=.*\d).{8,}$/.test(next) ? "Use at least 8 characters with a letter and a digit." : again && again !== next ? "The two new passwords do not match." : null;

  return (
    <>
      <PageHeader title="Change password" crumbs={[{ label: "Account" }, { label: "Change password" }]} />
      <Card className="max-w-lg">
        <form
          className="flex flex-col gap-4"
          onSubmit={async (e) => {
            e.preventDefault();
            if (localErr) return;
            setBusy(true);
            setErr(null);
            setFields({});
            try {
              await api("/auth/change-password", { body: { currentPassword: cur, newPassword: next } });
              toast("Password changed. Other sessions were signed out.");
              setCur("");
              setNext("");
              setAgain("");
            } catch (e) {
              if (e instanceof ApiError && e.status === 422) setFields(e.fields);
              else setErr(errMsg(e));
            } finally {
              setBusy(false);
            }
          }}
        >
          <Input label="Current password" type="password" autoComplete="current-password" required value={cur} onChange={(e) => setCur(e.target.value)} error={fields.currentPassword} />
          <Input label="New password" type="password" autoComplete="new-password" required value={next} onChange={(e) => setNext(e.target.value)} help="At least 8 characters with a letter and a digit." error={fields.newPassword} />
          <Input label="Repeat new password" type="password" autoComplete="new-password" required value={again} onChange={(e) => setAgain(e.target.value)} error={localErr ?? undefined} />
          {err && <p role="alert" className="rounded-lg bg-danger/10 px-3 py-2 text-sm text-danger">{err}</p>}
          <div><Button type="submit" variant="primary" loading={busy} disabled={!cur || !next || !again || !!localErr}>Change password</Button></div>
        </form>
      </Card>
    </>
  );
}
