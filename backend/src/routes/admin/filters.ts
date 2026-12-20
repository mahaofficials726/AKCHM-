import { Prisma } from "@prisma/client";
import { z } from "zod";

export const locationFilter = z.object({
  from: z.string().regex(/^\d{4}-\d{2}-\d{2}$/).optional(),
  to: z.string().regex(/^\d{4}-\d{2}-\d{2}$/).optional(),
  districtId: z.string().optional(),
  talukId: z.string().optional(),
  gramPanchayatId: z.string().optional(),
  villageId: z.string().optional(),
});
export type LocationFilter = z.infer<typeof locationFilter>;

export const dayStart = (d: string) => new Date(`${d}T00:00:00`);
export const dayEnd = (d: string) => new Date(`${d}T23:59:59.999`);

export function familyWhere(f: LocationFilter): Prisma.FamilyWhereInput {
  return {
    ...(f.districtId ? { districtId: f.districtId } : {}),
    ...(f.talukId ? { talukId: f.talukId } : {}),
    ...(f.gramPanchayatId ? { gramPanchayatId: f.gramPanchayatId } : {}),
    ...(f.villageId ? { villageId: f.villageId } : {}),
  };
}

export function dateRange(f: LocationFilter): Prisma.DateTimeFilter | undefined {
  if (!f.from && !f.to) return undefined;
  return { ...(f.from ? { gte: dayStart(f.from) } : {}), ...(f.to ? { lte: dayEnd(f.to) } : {}) };
}

// SQL fragment for raw aggregate queries over "Member" m JOIN "Family" f.
export function sqlConds(f: LocationFilter, dateColumn = Prisma.sql`m."createdAt"`) {
  const c: Prisma.Sql[] = [Prisma.sql`TRUE`];
  if (f.districtId) c.push(Prisma.sql`f."districtId" = ${f.districtId}`);
  if (f.talukId) c.push(Prisma.sql`f."talukId" = ${f.talukId}`);
  if (f.gramPanchayatId) c.push(Prisma.sql`f."gramPanchayatId" = ${f.gramPanchayatId}`);
  if (f.villageId) c.push(Prisma.sql`f."villageId" = ${f.villageId}`);
  if (f.from) c.push(Prisma.sql`${dateColumn} >= ${dayStart(f.from)}`);
  if (f.to) c.push(Prisma.sql`${dateColumn} <= ${dayEnd(f.to)}`);
  return Prisma.join(c, " AND ");
}
