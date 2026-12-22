import { Body, Controller, Delete, Get, Headers, HttpCode, Param, Patch, Post, Put, Query, UseGuards } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { Throttle, ThrottlerGuard } from '@nestjs/throttler';
import { Prisma } from '@prisma/client';
import { randomInt } from 'node:crypto';
import { Public } from '../../common/auth';
import { config } from '../../common/config';
import { hashPassword, hmac, randomToken, sha256, verifyPassword } from '../../common/crypto';
import { aadhaarFields, aadhaarHash, isValidAadhaar, maskAadhaar, normalizeAadhaar } from '../../common/aadhaar';
import { ApiError, conflict, invalid, notFound, unauthorized } from '../../common/errors';
import { PrismaService } from '../../common/prisma.service';
import { PasswordRule } from '../auth/auth.controller';
import { publishedTheme } from '../../domain/app-theme';
import { contentLang, local } from '../../domain/content-language';

type ReqHeaders = Record<string, string | string[] | undefined>;
const str = (v: unknown) => typeof v === 'string' && v.trim() ? v.trim() : null;
const mobile = (v: unknown) => str(v)?.replace(/[\s-]/g, '').replace(/^\+?91(?=\d{10}$)/, '') ?? '';
const date = (v: unknown) => { const d = str(v); return d ? new Date(`${d}T00:00:00.000Z`) : null; };
const json = (v: unknown) => (v && typeof v === 'object' && !Array.isArray(v) ? v as Record<string, unknown> : {});
const MOBILE_RE = /^[6-9]\d{9}$/;
const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
const days = (d: number) => new Date(Date.now() + d * 86400000);
/** Per-IP limit for the unauthenticated account endpoints (15-minute window). */
const Limited = (limit: number) => Throttle({ default: { limit, ttl: 15 * 60 * 1000 } });
/**
 * Mobile OTP is enforced unless MEMBER_OTP_REQUIRED=false. There is no SMS
 * gateway yet, so a deployment without one must switch it off or nobody can
 * finish creating an account. Admin approval of registrations still applies.
 */
const otpRequired = () => process.env.MEMBER_OTP_REQUIRED !== 'false';
const password = (v: unknown) => {
  const p = typeof v === 'string' ? v : '';
  if (!PasswordRule.re.test(p)) throw new ApiError(422, 'VALIDATION_FAILED', PasswordRule.msg, { fields: { password: PasswordRule.msg } });
  return p;
};
/**
 * Aadhaar is mandatory for registrations from the app. Returns the 12 digits,
 * or a 422 on `member.aadhaar` (the app shows it on the Aadhaar field).
 * Messages match the app's own wording so they are translated there.
 */
function requiredAadhaar(v: unknown): string {
  const n = typeof v === 'string' ? normalizeAadhaar(v) : '';
  const fail = (msg: string) => new ApiError(422, 'VALIDATION_FAILED', msg, { fields: { 'member.aadhaar': msg } });
  if (!n) throw fail('Enter the Aadhaar number');
  if (!/^\d{12}$/.test(n)) throw fail('Enter the 12-digit Aadhaar number');
  if (!isValidAadhaar(n)) throw fail('This is not a valid Aadhaar number');
  return n;
}
type MemberAccountData = {
  id: string;
  displayName: string;
  profileAddress: string | null;
  mobile: string;
  email: string | null;
  mobileVerifiedAt: Date | null;
  createdAt: Date;
};

/**
 * Member (mobile app) API. Kept apart from the admin sign-in in
 * `modules/auth`: member tokens carry `kind: 'member'` and are checked against
 * MemberSession, so they can never be used on an admin route and vice versa.
 * Routes are @Public for the admin guard and authenticate members themselves.
 */
@Controller()
@Public()
@UseGuards(ThrottlerGuard)
export class MemberAppController {
  constructor(private prisma: PrismaService, private jwt: JwtService) {}

  private async account(headers: ReqHeaders) {
    const h = Array.isArray(headers.authorization) ? headers.authorization[0] : headers.authorization;
    if (!h?.startsWith('Bearer ')) throw unauthorized();
    let p: { sub?: string; sid?: string; kind?: string };
    try { p = await this.jwt.verifyAsync(h.slice(7), { secret: config.jwtSecret }); } catch { throw unauthorized('Your session has expired. Please sign in again.'); }
    if (!p.sub || !p.sid || p.kind !== 'member') throw unauthorized();
    const s = await this.prisma.memberSession.findUnique({ where: { id: p.sid }, include: { account: true } });
    if (!s || s.revokedAt || s.expiresAt < new Date() || s.accountId !== p.sub || s.account.status !== 'ACTIVE') throw unauthorized();
    return s.account;
  }

  private async tokens(accountId: string, sid: string, refreshToken: string) {
    const accessToken = await this.jwt.signAsync({ sid, kind: 'member' }, { subject: accountId, expiresIn: config.accessTtlSeconds, secret: config.jwtSecret });
    const a = await this.prisma.memberAccount.findUniqueOrThrow({ where: { id: accountId } });
    return { accessToken, refreshToken, expiresIn: config.accessTtlSeconds, account: this.accountDto(a) };
  }

  private async session(accountId: string) {
    const refresh = randomToken(48);
    const s = await this.prisma.memberSession.create({ data: { accountId, refreshHash: sha256(refresh), expiresAt: days(config.refreshTtlDays) } });
    return this.tokens(accountId, s.id, refresh);
  }

  private accountDto(a: MemberAccountData) {
    return { id: a.id, displayName: a.displayName, profileAddress: a.profileAddress, mobile: a.mobile, mobileDisplay: `+91 ${a.mobile}`, email: a.email, mobileVerified: !!a.mobileVerifiedAt, createdAt: a.createdAt };
  }

  private async profileDto(a: MemberAccountData) {
    const [registrations, drafts, approvedMember, existingMember] = await Promise.all([
      this.prisma.appRegistration.findMany({
        where: { accountId: a.id },
        include: {
          member: {
            select: {
              fullName: true,
              memberCode: true,
              mobile: true,
              postalAddress: true,
              status: true,
            },
          },
        },
        orderBy: { submittedAt: 'desc' },
      }),
      this.prisma.appDraft.count({ where: { accountId: a.id } }),
      this.prisma.member.findFirst({
        where: { mobile: a.mobile, status: 'APPROVED' },
        orderBy: { approvedAt: 'desc' },
        select: {
          fullName: true,
          memberCode: true,
          mobile: true,
          postalAddress: true,
          status: true,
        },
      }),
      this.prisma.member.findFirst({
        where: { mobile: a.mobile, archivedAt: null },
        orderBy: { updatedAt: 'desc' },
        select: {
          fullName: true,
          memberCode: true,
          mobile: true,
          postalAddress: true,
          status: true,
        },
      }),
    ]);
    const selfRegistration = registrations.find((registration) => registration.member.mobile === a.mobile);
    const appRegistrationApproved = selfRegistration != null &&
      appStatus(selfRegistration.member.status, selfRegistration.status) === 'APPROVED';
    const isRegistered = appRegistrationApproved || approvedMember != null;
    const selfMember = approvedMember ?? selfRegistration?.member ?? existingMember;
    const registrationStatus = isRegistered
      ? 'REGISTERED'
      : registrations.length > 0 || drafts > 0 || existingMember != null
      ? 'REGISTRATION_INCOMPLETE'
      : 'NOT_REGISTERED';
    return {
      account: this.accountDto(a),
      self: selfMember ? {
        fullName: selfMember.fullName,
        memberCode: isRegistered ? selfMember.memberCode : null,
        postalAddress: selfMember.postalAddress,
      } : null,
      registrationStatus,
      families: [],
      registrations: { total: registrations.length },
    };
  }

  private async otp(purpose: 'ACCOUNT_VERIFY' | 'PASSWORD_RESET', target: string, accountId?: string) {
    const old = await this.prisma.appOtp.findFirst({ where: { target, purpose, createdAt: { gt: new Date(Date.now() - 30_000) } } });
    if (old) throw new ApiError(429, 'OTP_COOLDOWN', 'Please wait 30 seconds before requesting another code.');
    const code = `${randomInt(100000, 1000000)}`;
    await this.prisma.appOtp.updateMany({ where: { target, purpose, consumedAt: null }, data: { consumedAt: new Date() } });
    const ch = await this.prisma.appOtp.create({ data: { target, purpose, accountId, codeHash: hmac(config.aadhaarPepper, `${target}:${code}`), expiresAt: new Date(Date.now() + 600_000) } });
    // There is no SMS/email gateway configured in this project. The code is
    // echoed only outside production and only when OTP_DEV_ECHO=true.
    return { challengeId: ch.id, expiresInSeconds: 600, ...(!config.isProd && process.env.OTP_DEV_ECHO === 'true' ? { devCode: code } : {}) };
  }

  private async consume(target: string, purpose: 'ACCOUNT_VERIFY' | 'PASSWORD_RESET', code: string) {
    const ch = await this.prisma.appOtp.findFirst({ where: { target, purpose, consumedAt: null }, orderBy: { createdAt: 'desc' } });
    if (!ch || ch.expiresAt < new Date() || ch.attempts >= 5) throw new ApiError(400, 'INVALID_OTP', 'This code has expired or is no longer valid.');
    if (hmac(config.aadhaarPepper, `${target}:${code.trim()}`) !== ch.codeHash) {
      await this.prisma.appOtp.update({ where: { id: ch.id }, data: { attempts: { increment: 1 } } });
      throw new ApiError(400, 'INVALID_OTP', 'The code you entered is incorrect.');
    }
    await this.prisma.appOtp.update({ where: { id: ch.id }, data: { consumedAt: new Date() } });
  }

  @Post('member/auth/register') @Limited(10)
  async register(@Body() b: Record<string, unknown>) {
    const name = str(b.displayName)?.slice(0, 120); const phone = mobile(b.mobile); const email = str(b.email)?.toLowerCase() ?? null;
    if (!name) throw new ApiError(422, 'VALIDATION_FAILED', 'Enter your name.', { fields: { displayName: 'Enter your name.' } });
    if (!MOBILE_RE.test(phone)) throw new ApiError(422, 'VALIDATION_FAILED', 'Enter a valid 10-digit mobile number.', { fields: { mobile: 'Enter a valid 10-digit mobile number.' } });
    if (email && !EMAIL_RE.test(email)) throw new ApiError(422, 'VALIDATION_FAILED', 'Enter a valid email.', { fields: { email: 'Enter a valid email.' } });
    const pw = password(b.password);
    if (await this.prisma.memberAccount.findUnique({ where: { mobile: phone } })) throw new ApiError(409, 'CONFLICT', 'An account already exists for this mobile number.');
    if (email && await this.prisma.memberAccount.findUnique({ where: { email } })) throw new ApiError(409, 'CONFLICT', 'An account already exists for this email.');
    const required = otpRequired();
    const a = await this.prisma.memberAccount.create({ data: { displayName: name, mobile: phone, email, passwordHash: await hashPassword(pw), mobileVerifiedAt: required ? null : new Date() } });
    if (!required) return { requiresVerification: false, mobile: phone, session: await this.session(a.id) };
    return { requiresVerification: true, mobile: phone, otp: await this.otp('ACCOUNT_VERIFY', phone, a.id) };
  }

  @Post('member/auth/verify-account') @HttpCode(200) @Limited(20)
  async verify(@Body() b: Record<string, unknown>) {
    const phone = mobile(b.mobile); await this.consume(phone, 'ACCOUNT_VERIFY', str(b.code) ?? '');
    const a = await this.prisma.memberAccount.update({ where: { mobile: phone }, data: { mobileVerifiedAt: new Date() } });
    return this.session(a.id);
  }

  @Post('member/auth/login') @HttpCode(200) @Limited(20)
  async login(@Body() b: Record<string, unknown>) {
    const ident = str(b.identifier) ?? ''; const phone = mobile(ident);
    let a = ident ? await this.prisma.memberAccount.findFirst({ where: ident.includes('@') ? { email: ident.toLowerCase() } : { mobile: phone } }) : null;
    if (!a || !(await verifyPassword(typeof b.password === 'string' ? b.password : '', a.passwordHash))) throw new ApiError(401, 'INVALID_CREDENTIALS', 'The mobile number or password is incorrect.');
    if (a.status !== 'ACTIVE') throw new ApiError(403, 'ACCOUNT_DISABLED', 'This account is disabled.');
    if (!a.mobileVerifiedAt) {
      if (otpRequired()) throw new ApiError(403, 'ACCOUNT_NOT_VERIFIED', 'Verify your mobile number to continue.', { mobile: a.mobile, otp: await this.otp('ACCOUNT_VERIFY', a.mobile, a.id) });
      a = await this.prisma.memberAccount.update({ where: { id: a.id }, data: { mobileVerifiedAt: new Date() } });
    }
    return this.session(a.id);
  }

  @Post('member/auth/resend-otp') @HttpCode(200) @Limited(10)
  async resend(@Body() b: Record<string, unknown>) {
    const phone = mobile(b.mobile); const a = await this.prisma.memberAccount.findUnique({ where: { mobile: phone } });
    // Same answer whether or not the number has an account.
    if (!a || a.mobileVerifiedAt) return { sent: true };
    return { sent: true, otp: await this.otp('ACCOUNT_VERIFY', phone, a.id) };
  }

  @Post('member/auth/forgot-password') @HttpCode(200) @Limited(10)
  async forgot(@Body() b: Record<string, unknown>) {
    const email = str(b.email)?.toLowerCase() ?? ''; const a = email ? await this.prisma.memberAccount.findUnique({ where: { email } }) : null;
    return a ? { sent: true, otp: await this.otp('PASSWORD_RESET', email, a.id) } : { sent: true };
  }

  @Post('member/auth/reset-password') @HttpCode(200) @Limited(20)
  async reset(@Body() b: Record<string, unknown>) {
    const email = str(b.email)?.toLowerCase() ?? ''; const pw = password(b.newPassword);
    await this.consume(email, 'PASSWORD_RESET', str(b.code) ?? '');
    const a = await this.prisma.memberAccount.findUnique({ where: { email } }); if (!a) throw notFound('Account');
    await this.prisma.memberAccount.update({ where: { id: a.id }, data: { passwordHash: await hashPassword(pw) } });
    await this.prisma.memberSession.updateMany({ where: { accountId: a.id, revokedAt: null }, data: { revokedAt: new Date() } });
    return { ok: true };
  }

  @Post('member/auth/refresh') @HttpCode(200)
  async refresh(@Body() b: Record<string, unknown>) {
    const refreshToken = str(b.refreshToken) ?? '';
    const s = await this.prisma.memberSession.findUnique({ where: { refreshHash: sha256(refreshToken) } });
    if (!s || s.revokedAt || s.expiresAt < new Date()) throw unauthorized('Your session has ended. Please sign in again.');
    const next = randomToken(48);
    // Rotation: the presented token's hash is replaced, so it can never be used again.
    const upd = await this.prisma.memberSession.updateMany({ where: { id: s.id, refreshHash: s.refreshHash, revokedAt: null }, data: { refreshHash: sha256(next), lastUsedAt: new Date(), expiresAt: days(config.refreshTtlDays) } });
    if (upd.count !== 1) throw unauthorized('Your session has ended. Please sign in again.');
    return this.tokens(s.accountId, s.id, next);
  }

  @Post('member/auth/logout') @HttpCode(200)
  async logout(@Headers() h: ReqHeaders, @Body() b: Record<string, unknown>) {
    const token = str(b?.refreshToken);
    if (token) await this.prisma.memberSession.updateMany({ where: { refreshHash: sha256(token) }, data: { revokedAt: new Date() } });
    else { try { const a = await this.account(h); await this.prisma.memberSession.updateMany({ where: { accountId: a.id, revokedAt: null }, data: { revokedAt: new Date() } }); } catch { /* local logout still succeeds */ } }
    return { ok: true };
  }

  @Get('me') async me(@Headers() h: ReqHeaders) { return this.profileDto(await this.account(h)); }
  @Patch('me') async updateProfile(@Headers() h: ReqHeaders, @Body() b: Record<string, unknown>) {
    const a = await this.account(h);
    const displayName = typeof b.displayName === 'string' ? b.displayName.trim() : a.displayName;
    const profileAddress = typeof b.address === 'string' ? b.address.trim() : a.profileAddress ?? '';
    const email = typeof b.email === 'string' ? b.email.trim().toLowerCase() : a.email ?? '';
    const fields: Record<string, string> = {};
    if (!displayName) fields.displayName = 'Enter your name.';
    else if (displayName.length > 120) fields.displayName = 'Use at most 120 characters.';
    if (profileAddress.length > 500) fields.address = 'Use at most 500 characters.';
    if (email && !EMAIL_RE.test(email)) fields.email = 'Enter a valid email.';
    if (email && email !== a.email && await this.prisma.memberAccount.findUnique({ where: { email } })) {
      fields.email = 'An account already exists for this email.';
    }
    if (Object.keys(fields).length) throw invalid(fields);
    await this.prisma.memberAccount.update({
      where: { id: a.id },
      data: { displayName, profileAddress, email: email || null },
    });
    return this.profileDto(await this.prisma.memberAccount.findUniqueOrThrow({ where: { id: a.id } }));
  }
  @Get('me/notification-preferences') async prefs(@Headers() h: ReqHeaders) { await this.account(h); return { push: true, email: true, sms: true, announcements: true }; }
  @Patch('me/notification-preferences') async setPrefs(@Headers() h: ReqHeaders) { await this.account(h); return { push: true, email: true, sms: true, announcements: true }; }
  @Post('me/change-password') @HttpCode(200) async changePassword(@Headers() h: ReqHeaders, @Body() b: Record<string, unknown>) { const a = await this.account(h); if (!(await verifyPassword(typeof b.currentPassword === 'string' ? b.currentPassword : '', a.passwordHash))) throw new ApiError(400, 'INVALID_PASSWORD', 'Your current password is incorrect.'); await this.prisma.memberAccount.update({ where: { id: a.id }, data: { passwordHash: await hashPassword(password(b.newPassword)) } }); return { ok: true }; }
  @Get('me/support') async support(@Headers() h: ReqHeaders) {
    const a = await this.account(h);
    const rows = await this.prisma.supportTicket.findMany({ where: { accountId: a.id }, orderBy: { createdAt: 'desc' }, take: 50 });
    return { items: rows.map((t) => ({ id: t.id, ticketNo: t.ticketNo, category: t.category, subject: t.subject, message: t.message, status: t.status, adminReply: t.adminReply, repliedAt: t.repliedAt, createdAt: t.createdAt })) };
  }
  @Post('me/support') @Limited(20) async addSupport(@Headers() h: ReqHeaders, @Body() b: Record<string, unknown>) {
    const a = await this.account(h);
    const category = (str(b.category) ?? 'GENERAL').toUpperCase().replace(/[^A-Z_]/g, '').slice(0, 40) || 'GENERAL';
    const subject = str(b.subject) ?? ''; const message = str(b.message) ?? '';
    const fields: Record<string, string> = {};
    if (subject.length < 4) fields.subject = 'Add a short subject (4+ characters)';
    else if (subject.length > 120) fields.subject = 'Use at most 120 characters.';
    if (message.length < 10) fields.message = 'Describe the issue (10+ characters)';
    else if (message.length > 4000) fields.message = 'Use at most 4000 characters.';
    if (Object.keys(fields).length) throw invalid(fields);
    const [{ n }] = await this.prisma.$queryRaw<{ n: bigint }[]>`SELECT nextval('"SupportTicket_no_seq"') AS n`;
    const ticketNo = `SUP-${n.toString().padStart(6, '0')}`;
    const t = await this.prisma.supportTicket.create({ data: { ticketNo, accountId: a.id, category, subject, message } });
    return { id: t.id, ticketNo: t.ticketNo, status: t.status };
  }

  @Get('public/bootstrap') async bootstrap() { const org = await this.org(); return { branding: { logoUrl: org.logoUrl }, theme: org.theme, organization: org, footer: org, policies: [], signInPolicies: [], auth: { otpEnabled: true, googleEnabled: false, registrationOpen: true }, versions: { branding: 1, organization: 1, home: 1, footer: 1 }, contentVersion: 'server' }; }
  private async org() { const s = await this.prisma.organizationSettings.findUnique({ where: { id: 'default' } }); return { logoUrl: s?.logoPath ? `/api/v1/files/public/${s.logoPath}` : null, footerText: s?.footerText ?? null, postalAddress: s?.postalAddress ?? null, socialLinks: [], theme: await publishedTheme(this.prisma) }; }
  // public/home, public/announcements and public/services are served by ContentController.
  // `?lang=kn` returns the Kannada title and text where the office has entered them.
  @Get('public/policies') async policies(@Query('lang') langParam?: string) {
    const lang = contentLang(langParam);
    const rows = await this.prisma.appPage.findMany({ where: { published: true }, orderBy: [{ sortOrder: 'asc' }, { createdAt: 'asc' }] });
    return { items: rows.map((p) => ({ slug: p.slug, title: local(lang, p.kn, 'title', p.title), titleEn: p.title, linkUrl: p.linkUrl, sortOrder: p.sortOrder, updatedAt: p.updatedAt })) };
  }
  @Get('public/policies/:slug') async policy(@Param('slug') slug: string, @Query('lang') langParam?: string) {
    const lang = contentLang(langParam);
    const p = await this.prisma.appPage.findFirst({ where: { slug, published: true } });
    if (!p) throw notFound('Page');
    return { slug: p.slug, title: local(lang, p.kn, 'title', p.title), content: local(lang, p.kn, 'content', p.content), linkUrl: p.linkUrl, updatedAt: p.updatedAt };
  }
  @Get('public/registration-config') async registrationConfig() { const opts = await this.prisma.masterOption.findMany({ where: { isActive: true }, orderBy: [{ categoryKey: 'asc' }, { sortOrder: 'asc' }] }); const options: Record<string, unknown[]> = {}; for (const o of opts) (options[o.categoryKey] ??= []).push({ id: o.id, code: o.code, label: o.label }); return { fields: [], options, categories: Object.keys(options).map((key) => ({ key, label: key })), workflow: { otpEnabled: true, registrationOpen: true, minimumAgeYears: 0 } }; }
  @Get('public/locations/districts') async districts() { return { items: await this.prisma.district.findMany({ where: { isActive: true }, orderBy: [{ sortOrder: 'asc' }, { name: 'asc' }], select: { id: true, name: true, code: true } }) }; }
  @Get('public/locations/taluks') async taluks(@Query('districtId') districtId: string) { return { items: await this.prisma.taluk.findMany({ where: { districtId, isActive: true }, orderBy: [{ sortOrder: 'asc' }, { name: 'asc' }], select: { id: true, name: true, code: true } }) }; }
  @Get('public/locations/gram-panchayats') async gps(@Query('talukId') talukId: string) { return { items: await this.prisma.gramPanchayat.findMany({ where: { talukId, isActive: true }, orderBy: [{ sortOrder: 'asc' }, { name: 'asc' }], select: { id: true, name: true } }) }; }
  @Get('public/locations/villages') async villages(@Query('gramPanchayatId') gramPanchayatId: string) { return { items: await this.prisma.village.findMany({ where: { gramPanchayatId, isActive: true }, orderBy: [{ sortOrder: 'asc' }, { name: 'asc' }], select: { id: true, name: true, pincode: true } }) }; }

  @Post('registrations/family-lookup') async familyLookup(@Headers() h: ReqHeaders, @Body() b: Record<string, unknown>) { await this.account(h); const f = await this.prisma.family.findUnique({ where: { familyCode: str(b.familyCode) ?? '' }, include: { district: true, taluk: true, village: true, members: { where: { status: { not: 'REJECTED' } }, select: { fullName: true, isHead: true } } } }); if (!f) throw notFound('Family'); return { familyCode: f.familyCode, district: f.district.name, taluk: f.taluk.name, village: f.village?.name ?? null, headName: f.members.find((m) => m.isHead)?.fullName ?? null, memberCount: f.members.length }; }

  /**
   * A village typed in the app becomes a village id: the existing village of
   * that name (case ignored) in the gram panchayat, or a new one. With no
   * gram panchayat the name cannot be placed, so it is refused.
   */
  private async villageId(gramPanchayatId: string | null, name: string | null, field: string, fallbackId: string | null) {
    if (!name) return fallbackId;
    if (name.length > 120) throw invalid({ [field]: 'Use at most 120 characters.' });
    if (!gramPanchayatId || !(await this.prisma.gramPanchayat.findFirst({ where: { id: gramPanchayatId, isActive: true }, select: { id: true } })))
      throw invalid({ [field]: 'Select the gram panchayat first.' });
    const clean = name.replace(/\s+/g, ' ');
    const found = await this.prisma.village.findFirst({ where: { gramPanchayatId, name: { equals: clean, mode: 'insensitive' } }, select: { id: true, isActive: true } });
    if (found && !found.isActive) await this.prisma.village.update({ where: { id: found.id }, data: { isActive: true } });
    return found?.id ?? (await this.prisma.village.create({ data: { gramPanchayatId, name: clean }, select: { id: true } })).id;
  }

  @Post('member/registrations') async submit(@Headers() h: ReqHeaders, @Body() b: Record<string, unknown>) {
    const a = await this.account(h); const m = json(b.member); const fam = json(b.family);
    const aadhaar = requiredAadhaar(m.aadhaar);
    // Same rule as admin registrations: one live (non-rejected) record per Aadhaar.
    if (await this.prisma.member.findFirst({ where: { aadhaarHash: aadhaarHash(aadhaar), status: { not: 'REJECTED' } }, select: { id: true } }))
      throw conflict('A person with this Aadhaar number is already registered.', { fields: { 'member.aadhaar': 'This Aadhaar number is already registered' } });
    let familyId = str(b.familyCode) ? (await this.prisma.family.findUnique({ where: { familyCode: str(b.familyCode)! } }))?.id : null;
    if (familyId == null) { const districtId = str(fam.districtId); const talukId = str(fam.talukId); if (!districtId || !talukId) throw new ApiError(422, 'VALIDATION_FAILED', 'Choose the present district and taluk.'); const gp = str(fam.gramPanchayatId); const villageId = await this.villageId(gp, str(fam.villageName), 'family.villageName', str(fam.villageId)); const f = await this.prisma.family.create({ data: { districtId, talukId, gramPanchayatId: gp, villageId, familyCode: null, createdById: a.id } }); familyId = f.id; }
    const family = await this.prisma.family.findUniqueOrThrow({ where: { id: familyId } }); const appNo = `APP-${Date.now()}-${Math.floor(Math.random() * 1000)}`; const memberCode = `APP-${appNo.slice(-8)}`;
    const nativeVillageId = await this.villageId(str(m.nativeGramPanchayatId), str(m.nativeVillageName), 'member.nativeVillageName', str(m.nativeVillageId)); const nativeDistrictId = str(m.nativeDistrictId) ?? family.districtId; const nativeTalukId = str(m.nativeTalukId) ?? family.talukId; const member = await this.prisma.member.create({ data: { applicationNo: appNo, memberCode, familyId: family.id, memberNumber: family.nextMemberNumber, isHead: !str(b.familyCode), relationshipId: str(m.relationshipId), fullName: str(m.fullName) ?? a.displayName, fatherOrHusbandName: str(m.fatherOrGuardianName) ?? 'Not provided', mobile: mobile(m.mobile) || a.mobile, ...aadhaarFields(aadhaar), genderId: str(m.genderId) ?? (await this.prisma.masterOption.findFirst({ where: { categoryKey: 'GENDER', isActive: true } }))!.id, casteId: str(m.casteCategoryId), nativeDistrictId, nativeTalukId, nativeGramPanchayatId: str(m.nativeGramPanchayatId), nativeVillageId, presentDistrictId: family.districtId, presentTalukId: family.talukId, presentGramPanchayatId: family.gramPanchayatId, presentVillageId: family.villageId, dateOfBirth: date(m.dateOfBirth) ?? new Date('1900-01-01'), gotraBedagu: str(m.gotraBedagu), educationId: str(m.educationId), occupationId: str(m.occupationId), maritalStatusId: str(m.maritalStatusId), dateOfMarriage: date(m.dateOfMarriage), agricultureLand: m.agricultureLand === true, ownSite: m.ownSite === true, ownBuilding: m.ownBuilding === true, rdNumber: str(m.rdNumber), postalAddress: str(m.postalAddress), remarks: str(m.remarks), channel: 'APP', status: 'PENDING', createdById: a.id } });
    await this.prisma.family.update({ where: { id: family.id }, data: { nextMemberNumber: { increment: 1 } } }); const regNo = `REG-${new Date().getFullYear()}-${member.serialNo.toString().padStart(6, '0')}`; const r = await this.prisma.appRegistration.create({ data: { regNo, memberId: member.id, accountId: a.id } }); return { registrationId: r.id, regNo, memberCode: member.memberCode ?? appNo, familyCode: family.familyCode ?? family.id };
  }

  @Get('me/registrations') async mine(@Headers() h: ReqHeaders) { const a = await this.account(h); const rows = await this.prisma.appRegistration.findMany({ where: { accountId: a.id }, include: { member: true }, orderBy: { submittedAt: 'desc' } }); return { items: rows.map((r) => ({ id: r.id, regNo: r.regNo, status: appStatus(r.member.status, r.status), memberName: r.member.fullName, memberCode: r.member.memberCode, submittedAt: r.submittedAt, correctionReason: r.correctionReason, rejectionReason: r.rejectionReason })) }; }
  @Get('me/registrations/:id') async detail(@Headers() h: ReqHeaders, @Param('id') id: string) { const a = await this.account(h); const r = await this.prisma.appRegistration.findFirst({ where: { id, accountId: a.id }, include: { member: true } }); if (!r) throw notFound('Registration'); const { aadhaarHash: _hash, aadhaarEncrypted: _enc, aadhaarLast4, ...member } = r.member; void _hash; void _enc; return { ...r, status: appStatus(r.member.status, r.status), member: { ...member, aadhaar: maskAadhaar(aadhaarLast4) } }; }
  @Get('me/drafts') async drafts(@Headers() h: ReqHeaders) { const a = await this.account(h); return { items: await this.prisma.appDraft.findMany({ where: { accountId: a.id }, orderBy: { updatedAt: 'desc' } }) }; }
  @Post('me/drafts') async draft(@Headers() h: ReqHeaders, @Body() b: Record<string, unknown>) { const a = await this.account(h); return this.prisma.appDraft.create({ data: { accountId: a.id, mode: str(b.mode) ?? 'NEW_FAMILY', familyCode: str(b.familyCode), step: Number(b.step ?? 0), data: json(b.data) as Prisma.InputJsonValue } }); }
  @Put('me/drafts/:id') async updateDraft(@Headers() h: ReqHeaders, @Param('id') id: string, @Body() b: Record<string, unknown>) { const a = await this.account(h); return this.prisma.appDraft.update({ where: { id, accountId: a.id }, data: { mode: str(b.mode) ?? 'NEW_FAMILY', familyCode: str(b.familyCode), step: Number(b.step ?? 0), data: json(b.data) as Prisma.InputJsonValue } }); }
  @Delete('me/drafts/:id') async deleteDraft(@Headers() h: ReqHeaders, @Param('id') id: string) { const a = await this.account(h); await this.prisma.appDraft.delete({ where: { id, accountId: a.id } }); return { ok: true }; }
  @Put('me/registrations/:id') async resubmit(@Headers() h: ReqHeaders, @Param('id') id: string) { const a = await this.account(h); const r = await this.prisma.appRegistration.findFirst({ where: { id, accountId: a.id } }); if (!r) throw notFound('Registration'); await this.prisma.appRegistration.update({ where: { id }, data: { status: 'SUBMITTED', correctionReason: null } }); return { ok: true }; }
}

/** The app's view of a registration: the admin's decision on the Member row wins. */
function appStatus(member: string, stored: string) {
  if (member === 'APPROVED' || member === 'REJECTED' || member === 'CORRECTION_REQUESTED') return member;
  return stored === 'VERIFIED' ? 'VERIFIED' : 'SUBMITTED';
}
