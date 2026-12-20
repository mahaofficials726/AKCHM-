import { Global, Injectable, Module } from '@nestjs/common';
import type { Actor } from './auth';
import { PrismaService, type Tx } from './prisma.service';

@Injectable()
export class AuditService {
  constructor(private prisma: PrismaService) {}
  async log(actor: Actor, action: string, entityType: string, entityId: string | null | undefined, summary: string,
    extra: { before?: unknown; after?: unknown } = {}, tx?: Tx) {
    await (tx ?? this.prisma).auditLog.create({
      data: {
        actorType: actor.type, actorId: actor.id, actorName: actor.name, action, entityType, entityId: entityId ?? null, summary,
        before: (extra.before ?? undefined) as never, after: (extra.after ?? undefined) as never, ip: actor.ip,
      },
    });
  }
}

@Global()
@Module({ providers: [AuditService], exports: [AuditService] })
export class AuditModule {}
