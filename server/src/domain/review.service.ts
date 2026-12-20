import { Injectable } from '@nestjs/common';
import { MemberStatus, Prisma } from '@prisma/client';
import { AuditService } from '../common/audit.service';
import type { Actor } from '../common/auth';
import { conflict, invalid, notFound } from '../common/errors';
import { PrismaService, type Tx } from '../common/prisma.service';
import { IdService } from './ids.service';

// Review state machine:
//   PENDING ──approve──▶ APPROVED (Family ID + Member ID issued here)
//   PENDING ──return───▶ CORRECTION_REQUESTED ──resubmit──▶ PENDING
//   PENDING | CORRECTION_REQUESTED ──reject──▶ REJECTED
const TRANSITIONS: Record<'approve' | 'reject' | 'return', MemberStatus[]> = {
  approve: ['PENDING'],
  reject: ['PENDING', 'CORRECTION_REQUESTED'],
  return: ['PENDING'],
};
const PHRASE: Record<MemberStatus, string> = {
  DRAFT: 'A draft', PENDING: 'A pending application', APPROVED: 'An approved application',
  REJECTED: 'A rejected application', CORRECTION_REQUESTED: 'An application waiting for correction',
};

@Injectable()
export class ReviewService {
  constructor(private prisma: PrismaService, private ids: IdService, private audit: AuditService) {}

  private async load(tx: Tx, id: string) {
    await tx.$queryRaw`SELECT id FROM "Member" WHERE id = ${id} FOR UPDATE`;
    const m = await tx.member.findUnique({ where: { id } });
    if (!m) throw notFound('Application');
    return m;
  }

  /** Approves inside the caller's transaction and issues Family ID + Member ID. */
  async approveInTx(tx: Tx, id: string, actor: Actor, o: { direct?: boolean; note?: string } = {}) {
    const m = await this.load(tx, id);
    if (!TRANSITIONS.approve.includes(m.status)) throw conflict(`${PHRASE[m.status]} cannot be approved.`);
    const { familyCode } = await this.ids.ensureFamilyCode(tx, m.familyId);
    const { memberCode, memberNumber } = m.memberCode
      ? { memberCode: m.memberCode, memberNumber: m.memberNumber }
      : await this.ids.issueMemberCode(tx, m.familyId, familyCode);
    await tx.member.update({
      where: { id },
      data: { status: 'APPROVED', memberCode, memberNumber, approvedAt: new Date(), approvedById: actor.id ?? null, authorizedStatus: 'ACTIVE' },
    });
    await tx.approvalHistory.create({
      data: { memberId: id, action: o.direct ? 'DIRECT_APPROVED' : 'APPROVED', fromStatus: m.status, toStatus: 'APPROVED', reason: o.note ?? null, reviewerId: actor.id, reviewerName: actor.name },
    });
    await this.audit.log(actor, o.direct ? 'approval.directApprove' : 'approval.approve', 'Member', id, `Approved ${m.applicationNo} as ${memberCode}`, { after: { memberCode, familyCode } }, tx);
    return { memberCode, familyCode };
  }

  approve(id: string, actor: Actor, note?: string) {
    return this.prisma.$transaction((tx) => this.approveInTx(tx, id, actor, { note }), { isolationLevel: Prisma.TransactionIsolationLevel.ReadCommitted, timeout: 20000 });
  }

  private reason(r: string | undefined) {
    const t = (r ?? '').trim();
    if (t.length < 5) throw invalid({ reason: 'Give a reason (at least 5 characters).' });
    return t;
  }

  async reject(id: string, actor: Actor, reasonIn: string) {
    const reason = this.reason(reasonIn);
    await this.prisma.$transaction(async (tx) => {
      const m = await this.load(tx, id);
      if (!TRANSITIONS.reject.includes(m.status)) throw conflict(`${PHRASE[m.status]} cannot be rejected.`);
      await tx.member.update({ where: { id }, data: { status: 'REJECTED' } });
      await tx.approvalHistory.create({ data: { memberId: id, action: 'REJECTED', fromStatus: m.status, toStatus: 'REJECTED', reason, reviewerId: actor.id, reviewerName: actor.name } });
      const live = await tx.member.count({ where: { familyId: m.familyId, status: { not: 'REJECTED' } } });
      if (!live) await tx.family.update({ where: { id: m.familyId }, data: { status: 'REJECTED' } });
      await this.audit.log(actor, 'approval.reject', 'Member', id, `Rejected ${m.applicationNo}: ${reason}`, {}, tx);
    });
  }

  async returnForCorrection(id: string, actor: Actor, reasonIn: string) {
    const reason = this.reason(reasonIn);
    await this.prisma.$transaction(async (tx) => {
      const m = await this.load(tx, id);
      if (!TRANSITIONS.return.includes(m.status)) throw conflict(`${PHRASE[m.status]} cannot be returned for correction.`);
      await tx.member.update({ where: { id }, data: { status: 'CORRECTION_REQUESTED' } });
      await tx.approvalHistory.create({ data: { memberId: id, action: 'CORRECTION_REQUESTED', fromStatus: m.status, toStatus: 'CORRECTION_REQUESTED', reason, reviewerId: actor.id, reviewerName: actor.name } });
      await this.audit.log(actor, 'approval.return', 'Member', id, `Returned ${m.applicationNo} for correction: ${reason}`, {}, tx);
    });
  }
}
