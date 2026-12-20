import type { Tx } from "../db.js";
import { prisma } from "../db.js";

export interface Actor {
  type: "ADMIN" | "MEMBER" | "SYSTEM";
  id?: string;
  name: string;
  ip?: string;
}

export async function audit(
  actor: Actor,
  action: string,
  entityType: string,
  entityId: string | null | undefined,
  summary: string,
  extra: { before?: unknown; after?: unknown } = {},
  tx: Tx = prisma,
) {
  await tx.auditLog.create({
    data: {
      actorType: actor.type,
      actorId: actor.id,
      actorName: actor.name,
      action,
      entityType,
      entityId: entityId ?? null,
      summary,
      before: (extra.before ?? undefined) as never,
      after: (extra.after ?? undefined) as never,
      ip: actor.ip,
    },
  });
}
