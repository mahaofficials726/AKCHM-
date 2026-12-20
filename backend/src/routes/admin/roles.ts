import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { prisma } from "../../db.js";
import { audit } from "../../lib/audit.js";
import { requireAdmin } from "../../lib/auth.js";
import { hashPassword } from "../../lib/crypto.js";
import { conflict, notFound } from "../../lib/errors.js";
import { ALL_PERMS } from "../../lib/permissions.js";
import { parse, emailSchema, nameSchema, pageQuery, passwordSchema } from "../../lib/validate.js";

const perms = z.array(z.enum(ALL_PERMS as [string, ...string[]])).max(ALL_PERMS.length);

export async function roleRoutes(app: FastifyInstance) {
  app.get("/roles", async (req) => {
    await requireAdmin(req, "roles.view");
    const roles = await prisma.role.findMany({ orderBy: { name: "asc" }, include: { permissions: true, _count: { select: { admins: true } } } });
    return { items: roles.map(({ _count, ...r }) => ({ ...r, permissions: r.permissions.map((p) => p.permissionCode), adminCount: _count.admins })) };
  });

  app.post("/roles", async (req) => {
    const admin = await requireAdmin(req, "roles.manage");
    const b = parse(z.object({ key: z.string().trim().toUpperCase().regex(/^[A-Z][A-Z0-9_]{2,39}$/), name: nameSchema, description: z.string().trim().max(500).optional().nullable(), permissions: perms }), req.body);
    if (await prisma.role.findUnique({ where: { key: b.key } })) throw conflict("This role key is already used.");
    const role = await prisma.role.create({ data: { key: b.key, name: b.name, description: b.description, permissions: { create: b.permissions.map((permissionCode) => ({ permissionCode })) } }, include: { permissions: true } });
    await audit(admin.actor, "role.create", "Role", role.id, `Created role ${role.name}`);
    return { ...role, permissions: role.permissions.map((p) => p.permissionCode) };
  });

  app.put<{ Params: { id: string } }>("/roles/:id", async (req) => {
    const admin = await requireAdmin(req, "roles.manage");
    const b = parse(z.object({ name: nameSchema, description: z.string().trim().max(500).optional().nullable(), permissions: perms }), req.body);
    const before = await prisma.role.findUnique({ where: { id: req.params.id } });
    if (!before) throw notFound("Role");
    if (before.isSystem && before.key === "SUPER_ADMIN") throw conflict("The Super Admin role cannot be edited.");
    const role = await prisma.$transaction(async (tx) => {
      await tx.rolePermission.deleteMany({ where: { roleId: before.id } });
      return tx.role.update({ where: { id: before.id }, data: { name: b.name, description: b.description, permissions: { create: b.permissions.map((permissionCode) => ({ permissionCode })) } }, include: { permissions: true } });
    });
    await audit(admin.actor, "role.update", "Role", role.id, `Updated role ${role.name}`, { before, after: role });
    return { ...role, permissions: role.permissions.map((p) => p.permissionCode) };
  });

  app.delete<{ Params: { id: string } }>("/roles/:id", async (req) => {
    const admin = await requireAdmin(req, "roles.manage");
    const role = await prisma.role.findUnique({ where: { id: req.params.id }, include: { _count: { select: { admins: true } } } });
    if (!role) throw notFound("Role");
    if (role.isSystem || role._count.admins) throw conflict("This role is system-managed or assigned to administrators.");
    await prisma.role.delete({ where: { id: role.id } });
    await audit(admin.actor, "role.delete", "Role", role.id, `Deleted role ${role.name}`);
    return { ok: true };
  });

  app.get("/administrators", async (req) => {
    await requireAdmin(req, "roles.view");
    const q = parse(pageQuery, req.query);
    const [items, total] = await Promise.all([
      prisma.adminUser.findMany({ select: { id: true, name: true, email: true, phone: true, isSuperAdmin: true, status: true, role: { select: { id: true, key: true, name: true } }, lastLoginAt: true, createdAt: true }, orderBy: { name: "asc" }, skip: (q.page - 1) * q.pageSize, take: q.pageSize }),
      prisma.adminUser.count(),
    ]);
    return { items, page: q.page, pageSize: q.pageSize, total, pages: Math.ceil(total / q.pageSize) };
  });

  app.post("/administrators", async (req) => {
    const admin = await requireAdmin(req, "roles.manage");
    const b = parse(z.object({ name: nameSchema, email: emailSchema, phone: z.string().trim().max(30).optional().nullable(), password: passwordSchema, roleId: z.string().min(1) }), req.body);
    if (await prisma.adminUser.findUnique({ where: { email: b.email } })) throw conflict("An administrator with this email already exists.");
    const role = await prisma.role.findUnique({ where: { id: b.roleId } });
    if (!role) throw notFound("Role");
    const created = await prisma.adminUser.create({ data: { name: b.name, email: b.email, phone: b.phone, passwordHash: await hashPassword(b.password), roleId: b.roleId }, select: { id: true, name: true, email: true, phone: true, status: true, role: { select: { id: true, key: true, name: true } } } });
    await audit(admin.actor, "admin.create", "AdminUser", created.id, `Created administrator ${created.email}`);
    return created;
  });

  app.patch<{ Params: { id: string } }>("/administrators/:id", async (req) => {
    const admin = await requireAdmin(req, "roles.manage");
    const b = parse(z.object({ name: nameSchema.optional(), phone: z.string().trim().max(30).optional().nullable(), status: z.enum(["ACTIVE", "DISABLED"]).optional(), roleId: z.string().min(1).nullable().optional(), password: passwordSchema.optional() }), req.body);
    const before = await prisma.adminUser.findUnique({ where: { id: req.params.id } });
    if (!before) throw notFound("Administrator");
    if (before.isSuperAdmin && b.status === "DISABLED") throw conflict("The Super Admin account cannot be disabled.");
    const updated = await prisma.adminUser.update({ where: { id: before.id }, data: { name: b.name, phone: b.phone, status: b.status, roleId: b.roleId, ...(b.password ? { passwordHash: await hashPassword(b.password) } : {}) }, select: { id: true, name: true, email: true, phone: true, status: true, isSuperAdmin: true, role: { select: { id: true, key: true, name: true } } } });
    await audit(admin.actor, "admin.update", "AdminUser", updated.id, `Updated administrator ${updated.email}`);
    return updated;
  });
}
