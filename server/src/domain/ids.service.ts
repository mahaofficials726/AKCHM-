import { Injectable } from '@nestjs/common';
import { badRequest } from '../common/errors';
import type { Tx } from '../common/prisma.service';

// The approved ID generation service (ported from DMST/backend/src/lib/ids.ts).
// IDs are issued only here, inside the caller's transaction, and are stored
// verbatim — never recomputed — so they never change once issued.
//   Family ID  = DIST-TALU-0000   (serial per present-residence taluk)
//   Member ID  = DIST-TALU-0000-01 (per family, never reused)
@Injectable()
export class IdService {
  async nextSequence(tx: Tx, scopeKey: string): Promise<number> {
    const rows = await tx.$queryRaw<{ lastValue: number }[]>`
      INSERT INTO "IdSequence" ("scopeKey", "lastValue", "updatedAt") VALUES (${scopeKey}, 1, now())
      ON CONFLICT ("scopeKey") DO UPDATE SET "lastValue" = "IdSequence"."lastValue" + 1, "updatedAt" = now()
      RETURNING "lastValue"`;
    return Number(rows[0].lastValue);
  }

  formatFamilyCode(districtCode: string, talukCode: string, serial: number) {
    return `${districtCode}-${talukCode}-${String(serial).padStart(4, '0')}`;
  }

  /** Issues the Family ID if the family has none yet. Row-locks the family. */
  async ensureFamilyCode(tx: Tx, familyId: string): Promise<{ familyCode: string; familySerial: number }> {
    await tx.$queryRaw`SELECT id FROM "Family" WHERE id = ${familyId} FOR UPDATE`;
    const f = await tx.family.findUniqueOrThrow({ where: { id: familyId }, include: { district: true, taluk: true } });
    if (f.familyCode && f.familySerial) return { familyCode: f.familyCode, familySerial: f.familySerial };
    for (let attempt = 0; attempt < 50; attempt++) {
      const serial = await this.nextSequence(tx, `family:T:${f.talukId}`);
      if (serial > 9999) throw badRequest(`Family serials for taluk ${f.taluk.name} are exhausted (9999).`);
      const code = this.formatFamilyCode(f.district.code, f.taluk.code, serial);
      const taken = await tx.family.findUnique({ where: { familyCode: code }, select: { id: true } });
      if (taken) continue;
      await tx.family.update({ where: { id: f.id }, data: { familyCode: code, familySerial: serial, codeIssuedAt: new Date(), status: 'APPROVED' } });
      return { familyCode: code, familySerial: serial };
    }
    throw badRequest('Could not allocate a unique Family ID.');
  }

  /** Next member number in the family (row-level increment serialises concurrent approvals). */
  async issueMemberCode(tx: Tx, familyId: string, familyCode: string) {
    const rows = await tx.$queryRaw<{ n: number }[]>`
      UPDATE "Family" SET "nextMemberNumber" = "nextMemberNumber" + 1, "updatedAt" = now()
      WHERE "id" = ${familyId} RETURNING "nextMemberNumber" - 1 AS n`;
    const n = Number(rows[0].n);
    if (n > 99) throw badRequest('This family has reached 99 member numbers.');
    return { memberNumber: n, memberCode: `${familyCode}-${String(n).padStart(2, '0')}` };
  }

  async issueApplicationNo(tx: Tx) {
    const year = new Date().getFullYear();
    const seq = await this.nextSequence(tx, `app:${year}`);
    return `APP-${year}-${String(seq).padStart(6, '0')}`;
  }
}
