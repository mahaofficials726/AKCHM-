import { Body, Controller, Delete, Get, Param, Patch, Post, Query, UploadedFile, UseInterceptors } from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { Transform } from 'class-transformer';
import { IsBoolean, IsIn, IsInt, IsOptional, IsString, Matches, MaxLength, Min, MinLength } from 'class-validator';
import { AuditService } from '../../common/audit.service';
import { AuthUser, CurrentUser, RequirePermission } from '../../common/auth';
import { ApiError, conflict, invalid, notFound } from '../../common/errors';
import { ListQuery, listResult, pageArgs } from '../../common/list';
import { PrismaService } from '../../common/prisma.service';

const trim = ({ value }: { value: unknown }) => (typeof value === 'string' ? value.trim().replace(/\s+/g, ' ') : value);
const upper = ({ value }: { value: unknown }) => (typeof value === 'string' ? value.trim().toUpperCase() : value);
const CODE = /^[A-Z]{4}$/;
const CODE_MSG = 'Use exactly 4 capital letters.';

class LocQuery extends ListQuery {
  @IsOptional() @IsString() districtId?: string;
  @IsOptional() @IsString() talukId?: string;
  @IsOptional() @IsString() gramPanchayatId?: string;
  @IsOptional() @IsIn(['true', 'false']) includeInactive?: string;
}
class DistrictDto { @Transform(trim) @IsString() @MinLength(2) @MaxLength(80) name: string; @Transform(upper) @Matches(CODE, { message: CODE_MSG }) code: string; @IsOptional() @IsInt() @Min(0) sortOrder?: number }
class DistrictPatch { @IsOptional() @Transform(trim) @IsString() @MinLength(2) @MaxLength(80) name?: string; @IsOptional() @Transform(upper) @Matches(CODE, { message: CODE_MSG }) code?: string; @IsOptional() @IsBoolean() isActive?: boolean; @IsOptional() @IsInt() @Min(0) sortOrder?: number }
class TalukDto extends DistrictDto { @IsString() districtId: string }
class TalukPatch extends DistrictPatch {}
class GpDto { @IsString() talukId: string; @Transform(trim) @IsString() @MinLength(2) @MaxLength(80) name: string; @IsOptional() @IsInt() @Min(0) sortOrder?: number }
class GpPatch { @IsOptional() @Transform(trim) @IsString() @MinLength(2) @MaxLength(80) name?: string; @IsOptional() @IsBoolean() isActive?: boolean; @IsOptional() @IsInt() @Min(0) sortOrder?: number }
class VillageDto { @IsString() gramPanchayatId: string; @Transform(trim) @IsString() @MinLength(2) @MaxLength(80) name: string; @IsOptional() @Matches(/^[1-9]\d{5}$/, { message: 'Enter a 6-digit PIN code.' }) pincode?: string; @IsOptional() @IsInt() @Min(0) sortOrder?: number }
class VillagePatch extends GpPatch { @IsOptional() @Matches(/^[1-9]\d{5}$/, { message: 'Enter a 6-digit PIN code.' }) pincode?: string }

function parseCsv(text: string): string[][] {
  const rows: string[][] = [];
  let row: string[] = [], cur = '', q = false;
  for (let i = 0; i < text.length; i++) {
    const c = text[i];
    if (q) { if (c === '"' && text[i + 1] === '"') { cur += '"'; i++; } else if (c === '"') q = false; else cur += c; }
    else if (c === '"') q = true;
    else if (c === ',') { row.push(cur); cur = ''; }
    else if (c === '\n' || c === '\r') { if (c === '\r' && text[i + 1] === '\n') i++; row.push(cur); rows.push(row); row = []; cur = ''; }
    else cur += c;
  }
  if (cur || row.length) { row.push(cur); rows.push(row); }
  return rows.filter((r) => r.some((x) => x.trim()));
}

@Controller('settings/locations')
export class LocationsController {
  constructor(private prisma: PrismaService, private audit: AuditService) {}

  private active(q: LocQuery) { return q.includeInactive === 'true' ? {} : { isActive: true }; }
  private name(q: LocQuery) { return q.q ? { name: { contains: q.q, mode: 'insensitive' as const } } : {}; }

  // ── districts
  @Get('districts') @RequirePermission('settings.read')
  async districts(@Query() q: LocQuery) {
    const { page, pageSize, skip, take } = pageArgs({ ...q, pageSize: q.pageSize ?? 100 });
    const where = { ...this.active(q), ...this.name(q) };
    const [rows, total] = await Promise.all([this.prisma.district.findMany({ where, skip, take, orderBy: [{ sortOrder: 'asc' }, { name: 'asc' }], include: { _count: { select: { taluks: true } } } }), this.prisma.district.count({ where })]);
    return listResult(rows.map(({ _count, ...r }) => ({ ...r, talukCount: _count.taluks })), total, page, pageSize);
  }
  @Post('districts') @RequirePermission('settings.create')
  async addDistrict(@Body() b: DistrictDto, @CurrentUser() u: AuthUser) {
    if (await this.prisma.district.findUnique({ where: { code: b.code } })) throw conflict('This district code is already used.', { fields: { code: 'Already used.' } });
    const r = await this.prisma.district.create({ data: b });
    await this.audit.log(u.actor, 'locations.create', 'District', r.id, `Added district ${r.name} (${r.code})`, { after: r });
    return r;
  }
  @Patch('districts/:id') @RequirePermission('settings.update')
  async patchDistrict(@Param('id') id: string, @Body() b: DistrictPatch, @CurrentUser() u: AuthUser) {
    const before = await this.prisma.district.findUnique({ where: { id } });
    if (!before) throw notFound('District');
    if (b.code && b.code !== before.code) {
      if (await this.prisma.family.count({ where: { districtId: id, familyCode: { not: null } } })) throw conflict('Family IDs have been issued with this district code; it can no longer change.', { fields: { code: 'Locked by issued IDs.' } });
      if (await this.prisma.district.findUnique({ where: { code: b.code } })) throw conflict('This district code is already used.', { fields: { code: 'Already used.' } });
    }
    const r = await this.prisma.district.update({ where: { id }, data: b });
    await this.audit.log(u.actor, 'locations.update', 'District', id, `Updated district ${r.name}`, { before, after: r });
    return r;
  }
  @Delete('districts/:id') @RequirePermission('settings.delete')
  async delDistrict(@Param('id') id: string, @CurrentUser() u: AuthUser) {
    const r = await this.prisma.district.findUnique({ where: { id }, include: { _count: { select: { taluks: true, families: true, nativeMembers: true, presentMembers: true } } } });
    if (!r) throw notFound('District');
    if (Object.values(r._count).some((n) => n > 0)) throw conflict('This district has taluks or members. Deactivate it instead.');
    await this.prisma.district.delete({ where: { id } });
    await this.audit.log(u.actor, 'locations.delete', 'District', id, `Deleted district ${r.name}`);
    return { ok: true };
  }

  // ── taluks
  @Get('taluks') @RequirePermission('settings.read')
  async taluks(@Query() q: LocQuery) {
    const { page, pageSize, skip, take } = pageArgs({ ...q, pageSize: q.pageSize ?? 100 });
    const where = { ...this.active(q), ...this.name(q), ...(q.districtId ? { districtId: q.districtId } : {}) };
    const [rows, total] = await Promise.all([this.prisma.taluk.findMany({ where, skip, take, orderBy: [{ sortOrder: 'asc' }, { name: 'asc' }], include: { district: { select: { id: true, name: true, code: true } }, _count: { select: { gramPanchayats: true } } } }), this.prisma.taluk.count({ where })]);
    return listResult(rows.map(({ _count, ...r }) => ({ ...r, gramPanchayatCount: _count.gramPanchayats })), total, page, pageSize);
  }
  @Post('taluks') @RequirePermission('settings.create')
  async addTaluk(@Body() b: TalukDto, @CurrentUser() u: AuthUser) {
    if (!(await this.prisma.district.findUnique({ where: { id: b.districtId } }))) throw invalid({ districtId: 'Select a district.' });
    if (await this.prisma.taluk.findFirst({ where: { districtId: b.districtId, code: b.code } })) throw conflict('This taluk code is already used in the district.', { fields: { code: 'Already used.' } });
    const r = await this.prisma.taluk.create({ data: b });
    await this.audit.log(u.actor, 'locations.create', 'Taluk', r.id, `Added taluk ${r.name} (${r.code})`, { after: r });
    return r;
  }
  @Patch('taluks/:id') @RequirePermission('settings.update')
  async patchTaluk(@Param('id') id: string, @Body() b: TalukPatch, @CurrentUser() u: AuthUser) {
    const before = await this.prisma.taluk.findUnique({ where: { id } });
    if (!before) throw notFound('Taluk');
    if (b.code && b.code !== before.code) {
      if (await this.prisma.family.count({ where: { talukId: id, familyCode: { not: null } } })) throw conflict('Family IDs have been issued with this taluk code; it can no longer change.', { fields: { code: 'Locked by issued IDs.' } });
      if (await this.prisma.taluk.findFirst({ where: { districtId: before.districtId, code: b.code } })) throw conflict('This taluk code is already used in the district.', { fields: { code: 'Already used.' } });
    }
    const r = await this.prisma.taluk.update({ where: { id }, data: b });
    await this.audit.log(u.actor, 'locations.update', 'Taluk', id, `Updated taluk ${r.name}`, { before, after: r });
    return r;
  }
  @Delete('taluks/:id') @RequirePermission('settings.delete')
  async delTaluk(@Param('id') id: string, @CurrentUser() u: AuthUser) {
    const r = await this.prisma.taluk.findUnique({ where: { id }, include: { _count: { select: { gramPanchayats: true, families: true, nativeMembers: true, presentMembers: true } } } });
    if (!r) throw notFound('Taluk');
    if (Object.values(r._count).some((n) => n > 0)) throw conflict('This taluk has gram panchayats or members. Deactivate it instead.');
    await this.prisma.taluk.delete({ where: { id } });
    await this.audit.log(u.actor, 'locations.delete', 'Taluk', id, `Deleted taluk ${r.name}`);
    return { ok: true };
  }

  // ── gram panchayats
  @Get('gram-panchayats') @RequirePermission('settings.read')
  async gps(@Query() q: LocQuery) {
    const { page, pageSize, skip, take } = pageArgs({ ...q, pageSize: q.pageSize ?? 100 });
    const where = { ...this.active(q), ...this.name(q), ...(q.talukId ? { talukId: q.talukId } : {}) };
    const [rows, total] = await Promise.all([this.prisma.gramPanchayat.findMany({ where, skip, take, orderBy: [{ sortOrder: 'asc' }, { name: 'asc' }], include: { taluk: { select: { id: true, name: true, code: true } }, _count: { select: { villages: true } } } }), this.prisma.gramPanchayat.count({ where })]);
    return listResult(rows.map(({ _count, ...r }) => ({ ...r, villageCount: _count.villages })), total, page, pageSize);
  }
  @Post('gram-panchayats') @RequirePermission('settings.create')
  async addGp(@Body() b: GpDto, @CurrentUser() u: AuthUser) {
    if (!(await this.prisma.taluk.findUnique({ where: { id: b.talukId } }))) throw invalid({ talukId: 'Select a taluk.' });
    const r = await this.prisma.gramPanchayat.create({ data: b });
    await this.audit.log(u.actor, 'locations.create', 'GramPanchayat', r.id, `Added gram panchayat ${r.name}`, { after: r });
    return r;
  }
  @Patch('gram-panchayats/:id') @RequirePermission('settings.update')
  async patchGp(@Param('id') id: string, @Body() b: GpPatch, @CurrentUser() u: AuthUser) {
    const before = await this.prisma.gramPanchayat.findUnique({ where: { id } });
    if (!before) throw notFound('Gram panchayat');
    const r = await this.prisma.gramPanchayat.update({ where: { id }, data: b });
    await this.audit.log(u.actor, 'locations.update', 'GramPanchayat', id, `Updated gram panchayat ${r.name}`, { before, after: r });
    return r;
  }
  @Delete('gram-panchayats/:id') @RequirePermission('settings.delete')
  async delGp(@Param('id') id: string, @CurrentUser() u: AuthUser) {
    const r = await this.prisma.gramPanchayat.findUnique({ where: { id }, include: { _count: { select: { villages: true, families: true, nativeMembers: true, presentMembers: true } } } });
    if (!r) throw notFound('Gram panchayat');
    if (Object.values(r._count).some((n) => n > 0)) throw conflict('This gram panchayat has villages or members. Deactivate it instead.');
    await this.prisma.gramPanchayat.delete({ where: { id } });
    await this.audit.log(u.actor, 'locations.delete', 'GramPanchayat', id, `Deleted gram panchayat ${r.name}`);
    return { ok: true };
  }

  // ── villages
  @Get('villages') @RequirePermission('settings.read')
  async villages(@Query() q: LocQuery) {
    const { page, pageSize, skip, take } = pageArgs({ ...q, pageSize: q.pageSize ?? 100 });
    const where = { ...this.active(q), ...this.name(q), ...(q.gramPanchayatId ? { gramPanchayatId: q.gramPanchayatId } : {}) };
    const [items, total] = await Promise.all([this.prisma.village.findMany({ where, skip, take, orderBy: [{ sortOrder: 'asc' }, { name: 'asc' }], include: { gramPanchayat: { select: { id: true, name: true } } } }), this.prisma.village.count({ where })]);
    return listResult(items, total, page, pageSize);
  }
  @Post('villages') @RequirePermission('settings.create')
  async addVillage(@Body() b: VillageDto, @CurrentUser() u: AuthUser) {
    if (!(await this.prisma.gramPanchayat.findUnique({ where: { id: b.gramPanchayatId } }))) throw invalid({ gramPanchayatId: 'Select a gram panchayat.' });
    const r = await this.prisma.village.create({ data: b });
    await this.audit.log(u.actor, 'locations.create', 'Village', r.id, `Added village ${r.name}`, { after: r });
    return r;
  }
  @Patch('villages/:id') @RequirePermission('settings.update')
  async patchVillage(@Param('id') id: string, @Body() b: VillagePatch, @CurrentUser() u: AuthUser) {
    const before = await this.prisma.village.findUnique({ where: { id } });
    if (!before) throw notFound('Village');
    const r = await this.prisma.village.update({ where: { id }, data: b });
    await this.audit.log(u.actor, 'locations.update', 'Village', id, `Updated village ${r.name}`, { before, after: r });
    return r;
  }
  @Delete('villages/:id') @RequirePermission('settings.delete')
  async delVillage(@Param('id') id: string, @CurrentUser() u: AuthUser) {
    const r = await this.prisma.village.findUnique({ where: { id }, include: { _count: { select: { families: true, nativeMembers: true, presentMembers: true } } } });
    if (!r) throw notFound('Village');
    if (Object.values(r._count).some((n) => n > 0)) throw conflict('This village has members. Deactivate it instead.');
    await this.prisma.village.delete({ where: { id } });
    await this.audit.log(u.actor, 'locations.delete', 'Village', id, `Deleted village ${r.name}`);
    return { ok: true };
  }

  // ── CSV import: district,districtCode,taluk,talukCode,gramPanchayat,village,pincode
  @Post('import') @RequirePermission('settings.create')
  @UseInterceptors(FileInterceptor('file', { limits: { fileSize: 5 * 1024 * 1024 } }))
  async import(@UploadedFile() file: Express.Multer.File, @CurrentUser() u: AuthUser) {
    if (!file) throw invalid({ file: 'Choose a CSV file.' });
    const rows = parseCsv(file.buffer.toString('utf8').replace(/^﻿/, ''));
    const header = (rows.shift() ?? []).map((h) => h.trim().toLowerCase());
    const need = ['district', 'districtcode', 'taluk', 'talukcode', 'grampanchayat', 'village', 'pincode'];
    const idx = Object.fromEntries(need.map((h) => [h, header.indexOf(h)]));
    if (idx.district < 0 || idx.taluk < 0) throw new ApiError(422, 'VALIDATION_FAILED', 'The CSV header must include district,districtCode,taluk,talukCode,gramPanchayat,village,pincode.', { fields: { file: 'Bad header.' } });
    const created = { districts: 0, taluks: 0, gramPanchayats: 0, villages: 0 };
    const errors: { line: number; message: string }[] = [];
    let skipped = 0;
    for (const [i, r] of rows.entries()) {
      const line = i + 2;
      const get = (k: string) => (idx[k] >= 0 ? (r[idx[k]] ?? '').trim() : '');
      const dName = get('district'), dCode = get('districtcode').toUpperCase(), tName = get('taluk'), tCode = get('talukcode').toUpperCase();
      const gName = get('grampanchayat'), vName = get('village'), pin = get('pincode');
      try {
        if (!dName || !tName) throw new Error('district and taluk are required');
        let d = await this.prisma.district.findFirst({ where: { name: { equals: dName, mode: 'insensitive' } } });
        if (!d) {
          if (!CODE.test(dCode)) throw new Error(`districtCode "${dCode}" must be 4 capital letters for a new district`);
          if (await this.prisma.district.findUnique({ where: { code: dCode } })) throw new Error(`district code ${dCode} is already used`);
          d = await this.prisma.district.create({ data: { name: dName, code: dCode } });
          created.districts++;
        }
        let t = await this.prisma.taluk.findFirst({ where: { districtId: d.id, name: { equals: tName, mode: 'insensitive' } } });
        if (!t) {
          if (!CODE.test(tCode)) throw new Error(`talukCode "${tCode}" must be 4 capital letters for a new taluk`);
          if (await this.prisma.taluk.findFirst({ where: { districtId: d.id, code: tCode } })) throw new Error(`taluk code ${tCode} is already used in ${d.name}`);
          t = await this.prisma.taluk.create({ data: { districtId: d.id, name: tName, code: tCode } });
          created.taluks++;
        }
        if (!gName) { if (!vName) { skipped += created.taluks || created.districts ? 0 : 1; continue; } throw new Error('village given without gramPanchayat'); }
        let g = await this.prisma.gramPanchayat.findFirst({ where: { talukId: t.id, name: { equals: gName, mode: 'insensitive' } } });
        if (!g) { g = await this.prisma.gramPanchayat.create({ data: { talukId: t.id, name: gName } }); created.gramPanchayats++; }
        if (!vName) continue;
        if (pin && !/^[1-9]\d{5}$/.test(pin)) throw new Error(`pincode "${pin}" is not a 6-digit PIN`);
        const v = await this.prisma.village.findFirst({ where: { gramPanchayatId: g.id, name: { equals: vName, mode: 'insensitive' } } });
        if (!v) { await this.prisma.village.create({ data: { gramPanchayatId: g.id, name: vName, pincode: pin || null } }); created.villages++; } else skipped++;
      } catch (e) {
        errors.push({ line, message: e instanceof Error ? e.message : String(e) });
      }
    }
    await this.audit.log(u.actor, 'locations.import', 'Location', null, `Imported locations: ${JSON.stringify(created)}, ${errors.length} error(s)`, { after: { created, skipped, errors: errors.slice(0, 50) } });
    return { created, skipped, errors };
  }
}
