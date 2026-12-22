import { Injectable } from '@nestjs/common';
import { Member, Prisma } from '@prisma/client';
import { aadhaarFields, aadhaarHash, isValidAadhaar } from '../common/aadhaar';
import { AuditService } from '../common/audit.service';
import type { Actor } from '../common/auth';
import { ApiError, conflict, forbidden, invalid, notFound } from '../common/errors';
import { ageOn, parseYmd, ymd } from '../common/list';
import { PrismaService, type Tx } from '../common/prisma.service';
import { IdService } from './ids.service';
import { MEMBER_INPUT_KEYS, MemberInputDto } from './member-input.dto';
import { ReviewService } from './review.service';

export interface Submitter { actor: Actor; adminId?: string; canDirectApprove: boolean; channel?: 'ADMIN' | 'APP'; isTestData?: boolean }

export interface RegistrationRequest {
  familyId?: string | null;
  members: MemberInputDto[];
  directApproval?: boolean;
  draftId?: string;
}

type OptionMap = Map<string, { id: string; categoryKey: string; code: string; label: string; isActive: boolean }>;

const OPTION_FIELDS: Record<string, string> = {
  genderId: 'GENDER', casteId: 'CASTE', educationId: 'EDUCATION', occupationId: 'OCCUPATION', maritalStatusId: 'MARITAL_STATUS', relationshipId: 'RELATIONSHIP',
};

/** Full (merged) member values used for validation and persistence. */
type Full = Record<(typeof MEMBER_INPUT_KEYS)[number], unknown> & { isHead?: boolean };

/**
 * The one registration service. Admin controllers use it today; the future
 * Android app controller calls the same methods with channel APP. There is no
 * separate admin data structure.
 */
@Injectable()
export class RegistrationService {
  constructor(private prisma: PrismaService, private ids: IdService, private audit: AuditService, private review: ReviewService) {}

  async options(tx: Tx): Promise<OptionMap> {
    const all = await tx.masterOption.findMany();
    return new Map(all.map((o) => [o.id, o]));
  }

  // ───────────── validation ─────────────

  async validateMember(tx: Tx, m: Full, isHead: boolean, opts: OptionMap, prefix = ''): Promise<Record<string, string>> {
    const e: Record<string, string> = {};
    const req = (k: keyof Full, msg: string) => { if (m[k] === undefined || m[k] === null || m[k] === '') e[prefix + String(k)] = msg; };
    req('fullName', 'Enter the full name.');
    req('fatherOrHusbandName', "Enter the father's or husband's name.");
    req('genderId', 'Select a gender.');
    req('casteId', 'Select a caste.');
    req('dateOfBirth', 'Enter the date of birth.');
    req('nativeDistrictId', 'Select the native district.');
    req('nativeTalukId', 'Select the native taluk.');
    req('presentDistrictId', 'Select the present district.');
    req('presentTalukId', 'Select the present taluk.');
    if (isHead) req('mobile', 'A mobile number is required for the head of the family.');
    else req('relationshipId', 'Select the relationship to the head of the family.');

    for (const [k, cat] of Object.entries(OPTION_FIELDS)) {
      const id = m[k as keyof Full] as string | null | undefined;
      if (!id) continue;
      const o = opts.get(id);
      if (!o || o.categoryKey !== cat || !o.isActive) e[prefix + k] = 'Select a valid option.';
    }
    if (typeof m.dateOfBirth === 'string') {
      const dob = parseYmd(m.dateOfBirth);
      if (Number.isNaN(dob.getTime()) || dob > new Date()) e[prefix + 'dateOfBirth'] = 'Enter a valid date of birth (not in the future).';
      else if (ageOn(dob) > 120) e[prefix + 'dateOfBirth'] = 'Check the year of birth.';
    }
    if (m.aadhaar && !isValidAadhaar(String(m.aadhaar))) e[prefix + 'aadhaar'] = 'This is not a valid Aadhaar number.';
    const edu = m.educationId ? opts.get(String(m.educationId)) : null;
    if (edu?.code === 'OTHER' && !m.educationOther) e[prefix + 'educationOther'] = 'Describe the qualification.';
    const marital = m.maritalStatusId ? opts.get(String(m.maritalStatusId)) : null;
    if (marital?.code === 'MARRIED') {
      if (!m.dateOfMarriage) e[prefix + 'dateOfMarriage'] = 'Enter the date of marriage.';
      else if (parseYmd(String(m.dateOfMarriage)) > new Date()) e[prefix + 'dateOfMarriage'] = 'The date of marriage cannot be in the future.';
      else if (typeof m.dateOfBirth === 'string' && parseYmd(String(m.dateOfMarriage)) < parseYmd(m.dateOfBirth)) e[prefix + 'dateOfMarriage'] = 'The date of marriage is before the date of birth.';
    }
    for (const kind of ['native', 'present'] as const) Object.assign(e, await this.validatePlace(tx, m, kind, prefix));
    if (m.photo && !/^[a-zA-Z0-9_-]+\.(jpg|png|webp)$/.test(String(m.photo))) e[prefix + 'photo'] = 'Upload the photo first.';
    return e;
  }

  private async validatePlace(tx: Tx, m: Full, kind: 'native' | 'present', prefix: string) {
    const e: Record<string, string> = {};
    const d = m[`${kind}DistrictId`] as string | undefined, t = m[`${kind}TalukId`] as string | undefined;
    const g = m[`${kind}GramPanchayatId`] as string | null | undefined, v = m[`${kind}VillageId`] as string | null | undefined;
    if (d && !(await tx.district.findFirst({ where: { id: d, isActive: true } }))) e[`${prefix}${kind}DistrictId`] = 'Select a valid district.';
    if (t && !(await tx.taluk.findFirst({ where: { id: t, districtId: d ?? '', isActive: true } }))) e[`${prefix}${kind}TalukId`] = 'Select a taluk in the chosen district.';
    if (g && !(await tx.gramPanchayat.findFirst({ where: { id: g, talukId: t ?? '', isActive: true } }))) e[`${prefix}${kind}GramPanchayatId`] = 'Select a gram panchayat in the chosen taluk.';
    if (v) {
      if (!g) e[`${prefix}${kind}VillageId`] = 'Select the gram panchayat first.';
      else if (!(await tx.village.findFirst({ where: { id: v, gramPanchayatId: g, isActive: true } }))) e[`${prefix}${kind}VillageId`] = 'Select a village in the chosen gram panchayat.';
    }
    return e;
  }

  /** Aadhaar must be unique among non-rejected members. */
  async checkAadhaar(tx: Tx, raw: string, excludeId: string | null, field: string) {
    const hash = aadhaarHash(raw);
    await tx.$executeRaw`SELECT pg_advisory_xact_lock(hashtext(${hash}))`;
    const clash = await tx.member.findFirst({ where: { aadhaarHash: hash, status: { not: 'REJECTED' }, ...(excludeId ? { id: { not: excludeId } } : {}) }, select: { id: true } });
    if (clash) throw conflict('A person with this Aadhaar number is already registered.', { fields: { [field]: 'Already registered.' } });
  }

  /** Maps merged values onto Prisma columns. */
  data(m: Full, opts: OptionMap) {
    const married = m.maritalStatusId ? opts.get(String(m.maritalStatusId))?.code === 'MARRIED' : false;
    const edu = m.educationId ? opts.get(String(m.educationId)) : null;
    const s = (k: keyof Full) => (m[k] === undefined || m[k] === '' ? null : (m[k] as string | null));
    return {
      fullName: String(m.fullName),
      fatherOrHusbandName: String(m.fatherOrHusbandName),
      mobile: s('mobile'),
      genderId: String(m.genderId),
      casteId: s('casteId'),
      nativeDistrictId: String(m.nativeDistrictId), nativeTalukId: String(m.nativeTalukId),
      nativeGramPanchayatId: s('nativeGramPanchayatId'), nativeVillageId: s('nativeVillageId'),
      presentDistrictId: String(m.presentDistrictId), presentTalukId: String(m.presentTalukId),
      presentGramPanchayatId: s('presentGramPanchayatId'), presentVillageId: s('presentVillageId'),
      dateOfBirth: parseYmd(String(m.dateOfBirth)),
      gotraBedagu: s('gotraBedagu'),
      educationId: s('educationId'),
      educationOther: edu?.code === 'OTHER' ? s('educationOther') : null,
      occupationId: s('occupationId'),
      maritalStatusId: s('maritalStatusId'),
      dateOfMarriage: married && m.dateOfMarriage ? parseYmd(String(m.dateOfMarriage)) : null,
      agricultureLand: !!m.agricultureLand, ownSite: !!m.ownSite, ownBuilding: !!m.ownBuilding,
      rdNumber: s('rdNumber'), postalAddress: s('postalAddress'), remarks: s('remarks'),
      relationshipId: s('relationshipId'),
      photo: s('photo'),
    };
  }

  /** Current DB row → input-shaped values (for merging partial edits). */
  toFull(r: Member): Full {
    return {
      fullName: r.fullName, fatherOrHusbandName: r.fatherOrHusbandName, mobile: r.mobile, aadhaar: undefined,
      genderId: r.genderId, casteId: r.casteId,
      nativeDistrictId: r.nativeDistrictId, nativeTalukId: r.nativeTalukId, nativeGramPanchayatId: r.nativeGramPanchayatId, nativeVillageId: r.nativeVillageId,
      presentDistrictId: r.presentDistrictId, presentTalukId: r.presentTalukId, presentGramPanchayatId: r.presentGramPanchayatId, presentVillageId: r.presentVillageId,
      dateOfBirth: ymd(r.dateOfBirth), gotraBedagu: r.gotraBedagu, educationId: r.educationId, educationOther: r.educationOther,
      occupationId: r.occupationId, maritalStatusId: r.maritalStatusId, dateOfMarriage: ymd(r.dateOfMarriage),
      agricultureLand: r.agricultureLand, ownSite: r.ownSite, ownBuilding: r.ownBuilding,
      rdNumber: r.rdNumber, postalAddress: r.postalAddress, remarks: r.remarks, relationshipId: r.relationshipId, photo: r.photo, isHead: r.isHead,
    };
  }

  /**
   * A typed village name becomes a village id: an existing village of that name
   * (case ignored) in the chosen gram panchayat, or a new one. Runs inside the
   * registration transaction, so a failed registration creates nothing.
   */
  private async resolveVillageNames(tx: Tx, full: Full, input: MemberInputDto, prefix = '') {
    const e: Record<string, string> = {};
    for (const kind of ['native', 'present'] as const) {
      const name = input[`${kind}VillageName`];
      if (name === undefined) continue;
      const out = full as Record<string, unknown>;
      if (!name) { out[`${kind}VillageId`] = null; continue; }
      const g = full[`${kind}GramPanchayatId`] as string | null | undefined;
      if (!g || !(await tx.gramPanchayat.findFirst({ where: { id: g, isActive: true }, select: { id: true } }))) {
        e[`${prefix}${kind}VillageName`] = 'Select the gram panchayat first.';
        continue;
      }
      const found = await tx.village.findFirst({ where: { gramPanchayatId: g, name: { equals: name, mode: 'insensitive' } }, select: { id: true, isActive: true } });
      if (found && !found.isActive) await tx.village.update({ where: { id: found.id }, data: { isActive: true } });
      out[`${kind}VillageId`] = found?.id ?? (await tx.village.create({ data: { gramPanchayatId: g, name }, select: { id: true } })).id;
    }
    return e;
  }

  private merge(base: Partial<Full>, input: MemberInputDto): Full {
    const out = { ...base } as Full;
    for (const k of MEMBER_INPUT_KEYS) {
      const v = (input as Record<string, unknown>)[k];
      if (v !== undefined) (out as Record<string, unknown>)[k] = v;
    }
    return out;
  }

  // ───────────── create ─────────────

  async register(req: RegistrationRequest, by: Submitter) {
    if (!req.members?.length) throw invalid({ members: 'Add at least one person.' });
    if (req.members.length > 30) throw invalid({ members: 'At most 30 people per registration.' });
    const direct = req.directApproval ?? by.canDirectApprove;
    if (direct && !by.canDirectApprove) throw forbidden('You are not allowed to approve registrations directly.', { required: ['registrations.directApproval'] });

    const result = await this.prisma.$transaction(async (tx) => {
      const opts = await this.options(tx);
      const selfRel = [...opts.values()].find((o) => o.categoryKey === 'RELATIONSHIP' && o.code === 'SELF');
      let family: { id: string };
      let existingHead = false;
      if (req.familyId) {
        const f = await tx.family.findUnique({ where: { id: req.familyId }, include: { members: { where: { isHead: true, status: { not: 'REJECTED' } }, select: { id: true } } } });
        if (!f) throw notFound('Family');
        const count = await tx.member.count({ where: { familyId: f.id, status: { not: 'REJECTED' } } });
        if (count + req.members.length > 99) throw conflict('A family can have at most 99 people.');
        existingHead = f.members.length > 0;
        family = f;
      }
      const heads = req.members.map((m, i) => (m.isHead ? i : -1)).filter((i) => i >= 0);
      const errors: Record<string, string> = {};
      if (!req.familyId && heads.length !== 1) errors.members = 'Mark exactly one person as the head of the family.';
      if (req.familyId && existingHead && heads.length) errors[`members.${heads[0]}.isHead`] = 'This family already has a head.';
      if (req.familyId && !existingHead && heads.length > 1) errors.members = 'Only one person can be the head of the family.';

      const fulls: Full[] = [];
      const seenAadhaar = new Map<string, number>();
      for (const [i, input] of req.members.entries()) {
        const isHead = !!input.isHead;
        const full = this.merge({ agricultureLand: false, ownSite: false, ownBuilding: false }, input);
        Object.assign(errors, await this.resolveVillageNames(tx, full, input, `members.${i}.`));
        if (isHead && !full.relationshipId && selfRel) full.relationshipId = selfRel.id;
        Object.assign(errors, await this.validateMember(tx, full, isHead, opts, `members.${i}.`));
        if (full.aadhaar) {
          const h = aadhaarHash(String(full.aadhaar));
          if (seenAadhaar.has(h)) errors[`members.${i}.aadhaar`] = `Same Aadhaar as person ${seenAadhaar.get(h)! + 1}.`;
          seenAadhaar.set(h, i);
        }
        full.isHead = isHead;
        fulls.push(full);
      }
      if (Object.keys(errors).length) throw invalid(errors);
      for (const [i, full] of fulls.entries()) if (full.aadhaar) await this.checkAadhaar(tx, String(full.aadhaar), null, `members.${i}.aadhaar`);

      if (!req.familyId) {
        const head = fulls.find((f) => f.isHead)!;
        family = await tx.family.create({
          data: {
            districtId: String(head.presentDistrictId), talukId: String(head.presentTalukId),
            gramPanchayatId: (head.presentGramPanchayatId as string) ?? null, villageId: (head.presentVillageId as string) ?? null,
            createdById: by.adminId, isTestData: !!by.isTestData,
          },
        });
      }

      const created: string[] = [];
      for (const full of fulls) {
        const applicationNo = await this.ids.issueApplicationNo(tx);
        const m = await tx.member.create({
          data: {
            ...this.data(full, opts),
            ...(full.aadhaar ? aadhaarFields(String(full.aadhaar)) : {}),
            applicationNo, familyId: family!.id, isHead: !!full.isHead, status: 'PENDING',
            channel: by.channel ?? 'ADMIN', createdById: by.adminId, isTestData: !!by.isTestData,
          },
        });
        await tx.approvalHistory.create({ data: { memberId: m.id, action: 'SUBMITTED', toStatus: 'PENDING', reviewerId: by.adminId, reviewerName: by.actor.name } });
        await tx.memberHistory.create({ data: { memberId: m.id, action: 'CREATED', newValue: applicationNo, actorId: by.adminId, actorName: by.actor.name } });
        created.push(m.id);
      }
      if (direct) for (const id of created) await this.review.approveInTx(tx, id, by.actor, { direct: true });
      if (req.draftId) await tx.registrationDraft.deleteMany({ where: { id: req.draftId } });
      const fam = await tx.family.findUniqueOrThrow({ where: { id: family!.id }, select: { id: true, familyCode: true, familySerial: true } });
      await this.audit.log(by.actor, 'registration.create', 'Family', fam.id,
        `Registered ${created.length} person(s)${req.familyId ? ' into an existing family' : ' in a new family'}${direct ? ' with direct approval' : ''}`,
        { after: { memberIds: created, familyCode: fam.familyCode, direct } }, tx);
      return { family: fam, memberIds: created, directlyApproved: direct };
    }, { isolationLevel: Prisma.TransactionIsolationLevel.ReadCommitted, timeout: 30000 });
    return result;
  }

  // ───────────── edit (members module + resubmit) ─────────────

  async labelFor(tx: Tx, field: string, value: unknown, opts: OptionMap): Promise<string | null> {
    if (value === null || value === undefined || value === '') return null;
    if (field in OPTION_FIELDS) return opts.get(String(value))?.label ?? String(value);
    if (/DistrictId$/.test(field)) return (await tx.district.findUnique({ where: { id: String(value) } }))?.name ?? String(value);
    if (/TalukId$/.test(field)) return (await tx.taluk.findUnique({ where: { id: String(value) } }))?.name ?? String(value);
    if (/GramPanchayatId$/.test(field)) return (await tx.gramPanchayat.findUnique({ where: { id: String(value) } }))?.name ?? String(value);
    if (/VillageId$/.test(field)) return (await tx.village.findUnique({ where: { id: String(value) } }))?.name ?? String(value);
    if (value instanceof Date) return ymd(value);
    return String(value);
  }

  /** Applies a partial edit, validates the merged record, writes one history row per changed field. */
  async applyEdit(tx: Tx, memberId: string, input: MemberInputDto, actor: Actor, action = 'EDIT') {
    const row = await tx.member.findUnique({ where: { id: memberId } });
    if (!row) throw notFound('Person');
    if (input.isHead !== undefined && input.isHead !== row.isHead) throw invalid({ isHead: 'The head of the family cannot be changed here.' });
    const opts = await this.options(tx);
    const full = this.merge(this.toFull(row), input);
    const errors = await this.resolveVillageNames(tx, full, input);
    Object.assign(errors, await this.validateMember(tx, full, row.isHead, opts));
    if (Object.keys(errors).length) throw invalid(errors);
    const data: Prisma.MemberUncheckedUpdateInput = this.data(full, opts);
    const changes: { field: string; oldValue: string | null; newValue: string | null }[] = [];
    const before = this.data(this.toFull(row), opts) as Record<string, unknown>;
    for (const [k, v] of Object.entries(data)) {
      const a = before[k] instanceof Date ? ymd(before[k] as Date) : before[k];
      const b = v instanceof Date ? ymd(v) : v;
      if (JSON.stringify(a ?? null) !== JSON.stringify(b ?? null)) {
        const sensitive = k === 'mobile';
        changes.push({
          field: k,
          oldValue: sensitive ? (a ? `••••••${String(a).slice(-4)}` : null) : await this.labelFor(tx, k, a, opts),
          newValue: sensitive ? (b ? `••••••${String(b).slice(-4)}` : null) : await this.labelFor(tx, k, b, opts),
        });
      }
    }
    if (input.aadhaar !== undefined) {
      if (input.aadhaar) {
        const f = aadhaarFields(input.aadhaar);
        if (f.aadhaarHash !== row.aadhaarHash) {
          await this.checkAadhaar(tx, input.aadhaar, row.id, 'aadhaar');
          Object.assign(data, f);
          changes.push({ field: 'aadhaar', oldValue: row.aadhaarLast4 ? `XXXX XXXX ${row.aadhaarLast4}` : null, newValue: `XXXX XXXX ${f.aadhaarLast4}` });
        }
      } else if (row.aadhaarHash) {
        Object.assign(data, { aadhaarHash: null, aadhaarLast4: null, aadhaarEncrypted: null });
        changes.push({ field: 'aadhaar', oldValue: `XXXX XXXX ${row.aadhaarLast4}`, newValue: null });
      }
    }
    if (!changes.length) return { changed: 0 };
    await tx.member.update({ where: { id: row.id }, data });
    await tx.memberHistory.createMany({ data: changes.map((c) => ({ memberId: row.id, action, ...c, actorId: actor.id, actorName: actor.name })) });
    // A family without an issued ID follows its head's present place.
    if (row.isHead) {
      const fam = await tx.family.findUniqueOrThrow({ where: { id: row.familyId } });
      if (!fam.familyCode)
        await tx.family.update({ where: { id: fam.id }, data: { districtId: String(full.presentDistrictId), talukId: String(full.presentTalukId), gramPanchayatId: (full.presentGramPanchayatId as string) ?? null, villageId: (full.presentVillageId as string) ?? null } });
    }
    return { changed: changes.length, changes };
  }

  async resubmit(memberId: string, input: MemberInputDto, actor: Actor) {
    return this.prisma.$transaction(async (tx) => {
      const m = await tx.member.findUnique({ where: { id: memberId } });
      if (!m) throw notFound('Application');
      if (m.status !== 'CORRECTION_REQUESTED') throw conflict('Only applications returned for correction can be resubmitted.');
      await this.applyEdit(tx, memberId, input, actor, 'EDIT');
      await tx.member.update({ where: { id: memberId }, data: { status: 'PENDING', submittedAt: new Date() } });
      await tx.approvalHistory.create({ data: { memberId, action: 'RESUBMITTED', fromStatus: 'CORRECTION_REQUESTED', toStatus: 'PENDING', reviewerId: actor.id, reviewerName: actor.name } });
      await this.audit.log(actor, 'registration.resubmit', 'Member', memberId, `Resubmitted ${m.applicationNo}`, {}, tx);
    });
  }

  static assertApiError(e: unknown): e is ApiError { return e instanceof ApiError; }
}
