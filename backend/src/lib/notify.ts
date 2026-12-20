import { prisma } from "../db.js";
import { maskEmail, maskMobile } from "./mask.js";

// Delivery providers. "console" is the default: messages are recorded in the
// outbox (with secrets redacted) and written to the server log, never sent.
// Wire a real SMS/email/push gateway by implementing Provider and selecting it
// with the SMS_PROVIDER / EMAIL_PROVIDER / PUSH_PROVIDER environment variables.
interface Provider {
  name: string;
  send(to: string, subject: string | null, body: string): Promise<void>;
}

const consoleProvider = (channel: string): Provider => ({
  name: "console",
  async send(to, subject, body) {
    if (process.env.NODE_ENV !== "test") console.info(`[${channel}] → ${to}${subject ? ` | ${subject}` : ""} | ${body}`);
  },
});

const providers: Record<string, Provider> = {
  sms: consoleProvider("sms"),
  email: consoleProvider("email"),
  push: consoleProvider("push"),
};

export function render(template: string, vars: Record<string, string>): string {
  return template.replace(/\{\{\s*(\w+)\s*\}\}/g, (_, k) => vars[k] ?? "");
}

function redact(s: string, secrets: string[]) {
  return secrets.reduce((acc, sec) => (sec ? acc.split(sec).join("••••••") : acc), s);
}

async function deliver(channel: string, to: string, shownTo: string, subject: string | null, body: string, templateKey: string, secrets: string[]) {
  const p = providers[channel];
  let status = "SENT";
  let error: string | null = null;
  try {
    // The provider receives the real body; the log only ever receives the redacted one.
    await p.send(process.env.NODE_ENV === "production" ? to : shownTo, subject, process.env.NODE_ENV === "production" ? body : redact(body, secrets));
  } catch (e) {
    status = "FAILED";
    error = e instanceof Error ? e.message : String(e);
  }
  await prisma.outboundMessage.create({
    data: { channel, recipient: shownTo, templateKey, subject, body: redact(body, secrets), status, provider: p.name, error },
  });
}

export async function sendTemplate(
  key: string,
  to: { mobile?: string | null; email?: string | null; accountId?: string | null },
  vars: Record<string, string>,
  opts: { secrets?: string[]; category?: string } = {},
) {
  const t = await prisma.notificationTemplate.findUnique({ where: { key } });
  if (!t) return;
  const secrets = opts.secrets ?? [];
  const pref = to.accountId ? await prisma.notificationPreference.findUnique({ where: { accountId: to.accountId } }) : null;
  const allowed = (ch: "sms" | "email" | "push") => key === "OTP" || !pref || pref[ch];
  const org = await prisma.contentDocument.findUnique({ where: { key: "organization" } });
  const allVars = { orgName: ((org?.published as { name?: string } | null)?.name ?? ""), ...vars };

  if (t.smsEnabled && t.smsBody && to.mobile && allowed("sms"))
    await deliver("sms", to.mobile, maskMobile(to.mobile)!, null, render(t.smsBody, allVars), key, secrets);
  if (t.emailEnabled && t.emailBody && to.email && allowed("email"))
    await deliver("email", to.email, maskEmail(to.email)!, render(t.emailSubject ?? t.name, allVars), render(t.emailBody, allVars), key, secrets);
  if (t.pushEnabled && to.accountId && key !== "OTP") {
    const title = render(t.pushTitle ?? t.name, allVars);
    const body = render(t.pushBody ?? t.smsBody ?? "", allVars);
    await prisma.notification.create({
      data: { accountId: to.accountId, category: opts.category ?? key, title, body: redact(body, secrets) },
    });
    if (allowed("push")) await deliver("push", to.accountId, "account", title, body, key, secrets);
  }
}
