"use client";
import { useState } from "react";
import { LogoTile, fileUrl, useOrganization } from "@/components/org";
import { Button, Input } from "@/components/ui";

function safeNext() {
  const n = new URLSearchParams(window.location.search).get("next");
  return n && n.startsWith("/") && !n.startsWith("//") && !n.startsWith("/login") ? n : "/dashboard";
}

export default function LoginPage() {
  const org = useOrganization();
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [fields, setFields] = useState<Record<string, string>>({});

  async function submit(e: React.FormEvent) {
    e.preventDefault();
    setBusy(true);
    setError(null);
    setFields({});
    try {
      const r = await fetch("/api/auth/login", { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify({ email: email.trim(), password }) });
      if (r.ok) {
        window.location.href = safeNext();
        return;
      }
      const j = await r.json().catch(() => ({}));
      const code = j?.error?.code;
      if (code === "INVALID_CREDENTIALS" || r.status === 401) setError("The email or password is incorrect. Check both and try again.");
      else if (code === "ACCOUNT_DISABLED") setError("This account is disabled. Ask an administrator to enable it.");
      else if (r.status === 429) setError("Too many sign-in attempts. Wait 15 minutes and try again.");
      else if (r.status === 422) setFields(j?.error?.details?.fields ?? {});
      else setError(j?.error?.message ?? "Sign-in failed. Try again.");
    } catch {
      setError("The admin server could not be reached. Check your connection and try again.");
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="flex min-h-screen flex-col bg-white lg:flex-row">
      <section className="relative hidden flex-1 flex-col justify-between overflow-hidden bg-navy p-12 text-white lg:flex" style={{ backgroundImage: "linear-gradient(160deg, #101B3A 55%, #1d3a8a 130%)" }}>
        <div className="flex items-center gap-3">
          <LogoTile org={org} size={44} />
          <span className="font-display text-lg font-extrabold">DMST</span>
        </div>
        <div className="max-w-md">
          <h2 className="font-display text-[32px] leading-10 font-extrabold">Membership registry administration</h2>
          <p className="mt-3 text-white/75">Review applications, issue person IDs and keep family records accurate.</p>
        </div>
        <div className="text-sm text-white/70">
          {org?.postalAddress && <p className="whitespace-pre-line">{org.postalAddress}</p>}
          {!!org?.socialLinks?.length && (
            <ul className="mt-3 flex flex-wrap gap-3">
              {org.socialLinks.map((s) => (
                <li key={s.url}><a href={s.url} target="_blank" rel="noreferrer" className="underline underline-offset-2 hover:text-white">{s.platform.charAt(0) + s.platform.slice(1).toLowerCase()}</a></li>
              ))}
            </ul>
          )}
        </div>
      </section>
      <main className="flex flex-1 flex-col items-center justify-center px-6 py-12">
        <form onSubmit={submit} className="w-full max-w-[400px]" noValidate>
          <div className="mb-8 flex flex-col items-start gap-5">
            {fileUrl(org?.logoUrl) ? <LogoTile org={org} size={72} className="border border-line" /> : <LogoTile org={org} size={72} className="rounded-[18px]" />}
            <div>
              <h1 className="font-display text-[26px] leading-[34px] font-extrabold">Welcome Back</h1>
              <p className="text-sm text-muted">Sign in to continue.</p>
            </div>
          </div>
          <div className="flex flex-col gap-4">
            <Input label="Email" type="email" autoComplete="username" required value={email} onChange={(e) => setEmail(e.target.value)} error={fields.email} className="h-[52px] rounded-xl px-4" />
            <Input label="Password" type="password" autoComplete="current-password" required value={password} onChange={(e) => setPassword(e.target.value)} error={fields.password} className="h-[52px] rounded-xl px-4" />
            {error && <p role="alert" className="rounded-xl bg-danger/10 px-4 py-3 text-sm text-danger">{error}</p>}
            <Button type="submit" variant="primary" size="lg" full loading={busy} disabled={!email || !password} className="mt-2 rounded-xl font-display text-base font-bold">
              Sign in
            </Button>
          </div>
        </form>
        {org?.footerText && <p data-testid="login-footer" className="mt-12 max-w-[400px] text-center text-xs text-muted">{org.footerText}</p>}
      </main>
    </div>
  );
}
