import { Prisma } from '@prisma/client';
import { maskAadhaar } from '../common/aadhaar';
import { decrypt } from '../common/crypto';
import { ageOn, ymd } from '../common/list';

const opt = { select: { id: true, code: true, label: true } } as const;
const loc = { select: { id: true, name: true, code: true } } as const;
const loc2 = { select: { id: true, name: true } } as const;

export const memberInclude = {
  family: { select: { id: true, familyCode: true, familySerial: true, status: true, members: { where: { isHead: true }, select: { id: true, fullName: true }, take: 1 } } },
  relationship: opt, gender: opt, caste: opt, education: opt, occupation: opt, maritalStatus: opt,
  nativeDistrict: loc, nativeTaluk: loc, nativeGramPanchayat: loc2, nativeVillage: loc2,
  presentDistrict: loc, presentTaluk: loc, presentGramPanchayat: loc2, presentVillage: loc2,
  approvals: { orderBy: { createdAt: 'desc' as const }, take: 1 },
} satisfies Prisma.MemberInclude;

export type MemberRow = Prisma.MemberGetPayload<{ include: typeof memberInclude }>;

export interface ViewOpts { showSensitive: boolean; admins?: Map<string, string> }

export const photoUrl = (key: string | null) => (key ? `/api/v1/files/photos/${key}` : null);

export function memberView(m: MemberRow, o: ViewOpts) {
  const who = (id: string | null) => (id ? { id, name: o.admins?.get(id) ?? null } : null);
  const last = m.approvals[0];
  return {
    id: m.id,
    serialNo: m.serialNo,
    applicationNo: m.applicationNo,
    memberCode: m.memberCode,
    memberNumber: m.memberNumber,
    family: { id: m.family.id, familyCode: m.family.familyCode, familySerial: m.family.familySerial, status: m.family.status, headName: m.family.members[0]?.fullName ?? null },
    isHead: m.isHead,
    relationship: m.relationship,
    fullName: m.fullName,
    fatherOrHusbandName: m.fatherOrHusbandName,
    mobile: m.mobile,
    aadhaar: m.aadhaarLast4
      ? { last4: m.aadhaarLast4, masked: maskAadhaar(m.aadhaarLast4), full: o.showSensitive && m.aadhaarEncrypted ? decrypt(m.aadhaarEncrypted) : null }
      : null,
    gender: m.gender,
    caste: m.caste,
    nativePlace: { district: m.nativeDistrict, taluk: m.nativeTaluk, gramPanchayat: m.nativeGramPanchayat, village: m.nativeVillage },
    presentPlace: { district: m.presentDistrict, taluk: m.presentTaluk, gramPanchayat: m.presentGramPanchayat, village: m.presentVillage },
    dateOfBirth: ymd(m.dateOfBirth),
    age: ageOn(m.dateOfBirth),
    gotraBedagu: m.gotraBedagu,
    education: m.education,
    educationOther: m.educationOther,
    occupation: m.occupation,
    maritalStatus: m.maritalStatus,
    dateOfMarriage: ymd(m.dateOfMarriage),
    agricultureLand: m.agricultureLand,
    ownSite: m.ownSite,
    ownBuilding: m.ownBuilding,
    rdNumber: m.rdNumber,
    postalAddress: m.postalAddress,
    remarks: m.remarks,
    photo: m.photo,
    photoUrl: photoUrl(m.photo),
    status: m.status,
    authorizedStatus: m.authorizedStatus,
    archivedAt: m.archivedAt,
    archiveReason: m.archiveReason,
    channel: m.channel,
    isTestData: m.isTestData,
    submittedAt: m.submittedAt,
    approvedAt: m.approvedAt,
    approvedBy: who(m.approvedById),
    createdBy: who(m.createdById),
    createdAt: m.createdAt,
    updatedAt: m.updatedAt,
    lastDecision: last ? { action: last.action, reason: last.reason, reviewer: { id: last.reviewerId, name: last.reviewerName }, at: last.createdAt } : null,
  };
}
export type MemberView = ReturnType<typeof memberView>;

/** Resolves admin names for createdBy/approvedBy. */
export async function adminNames(prisma: { adminUser: { findMany: (a: object) => Promise<{ id: string; name: string }[]> } }, rows: { createdById: string | null; approvedById: string | null }[]) {
  const ids = [...new Set(rows.flatMap((r) => [r.createdById, r.approvedById]).filter((x): x is string => !!x))];
  if (!ids.length) return new Map<string, string>();
  const admins = await prisma.adminUser.findMany({ where: { id: { in: ids } }, select: { id: true, name: true } });
  return new Map(admins.map((a) => [a.id, a.name]));
}
