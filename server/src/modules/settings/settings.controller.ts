import { Body, Controller, Delete, Get, Param, Patch, Post, Put, UploadedFile, UseInterceptors } from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { Transform } from 'class-transformer';
import { ArrayMaxSize, IsArray, IsBoolean, IsIn, IsInt, IsOptional, IsString, IsUrl, Matches, MaxLength, Min, MinLength, ValidateIf } from 'class-validator';
import { AuditService } from '../../common/audit.service';
import { AuthUser, CurrentUser, RequirePermission } from '../../common/auth';
import { config } from '../../common/config';
import { conflict, invalid, notFound } from '../../common/errors';
import { checkImage, fileUrl, store } from '../../common/files';
import { PrismaService } from '../../common/prisma.service';
import { DEFAULT_APP_THEME, HEX, listThemes, publishedTheme } from '../../domain/app-theme';

export const PLATFORMS = ['FACEBOOK', 'INSTAGRAM', 'YOUTUBE', 'X', 'WHATSAPP', 'LINKEDIN', 'TELEGRAM', 'WEBSITE', 'OTHER'];
const trimNull = ({ value }: { value: unknown }) => (typeof value === 'string' ? (value.trim() === '' ? null : value.trim()) : value);
const URL_OPTS = { protocols: ['https', 'http'], require_protocol: true };

class SettingsDto {
  @IsOptional() @Transform(trimNull) @ValidateIf((_, v) => v !== null) @IsString() @MaxLength(500) footerText?: string | null;
  @IsOptional() @Transform(trimNull) @ValidateIf((_, v) => v !== null) @IsString() @MaxLength(1000) postalAddress?: string | null;
}
class LinkDto {
  @IsIn(PLATFORMS, { message: `Platform must be one of ${PLATFORMS.join(', ')}.` }) platform: string;
  @IsUrl(URL_OPTS, { message: 'Enter a full URL starting with https://' }) @MaxLength(500) url: string;
  @IsOptional() @IsBoolean() enabled?: boolean;
  @IsOptional() @IsInt() @Min(0) sortOrder?: number;
}
class LinkPatchDto {
  @IsOptional() @IsIn(PLATFORMS) platform?: string;
  @IsOptional() @IsUrl(URL_OPTS, { message: 'Enter a full URL starting with https://' }) @MaxLength(500) url?: string;
  @IsOptional() @IsBoolean() enabled?: boolean;
  @IsOptional() @IsInt() @Min(0) sortOrder?: number;
}
class AppThemeDto { @IsString() @MaxLength(60) themeId: string }
const hex = ({ value }: { value: unknown }) => (typeof value === 'string' ? value.trim().toUpperCase() : value);
const HEX_MSG = 'Use a colour like #2864F0.';
class ThemeDto {
  @Transform(({ value }) => (typeof value === 'string' ? value.trim().replace(/\s+/g, ' ') : value)) @IsString() @MinLength(2, { message: 'Use at least 2 characters.' }) @MaxLength(40) name: string;
  @Transform(hex) @Matches(HEX, { message: HEX_MSG }) primary: string;
  @Transform(hex) @Matches(HEX, { message: HEX_MSG }) deep: string;
  @Transform(hex) @Matches(HEX, { message: HEX_MSG }) background: string;
  @Transform(hex) @Matches(HEX, { message: HEX_MSG }) surface: string;
  @IsOptional() @Transform(({ value }) => (typeof value === 'string' ? (value.trim() === '' ? null : value.trim().toUpperCase()) : value)) @ValidateIf((_, v) => v !== null) @Matches(HEX, { message: HEX_MSG }) accent?: string | null;
}
const name = ({ value }: { value: unknown }) => (typeof value === 'string' ? value.trim().replace(/\s+/g, ' ') : value);
class ThemePatchDto {
  @IsOptional() @Transform(name) @IsString() @MinLength(2, { message: 'Use at least 2 characters.' }) @MaxLength(40) name?: string;
  @IsOptional() @Transform(hex) @Matches(HEX, { message: HEX_MSG }) primary?: string;
  @IsOptional() @Transform(hex) @Matches(HEX, { message: HEX_MSG }) deep?: string;
  @IsOptional() @Transform(hex) @Matches(HEX, { message: HEX_MSG }) background?: string;
  @IsOptional() @Transform(hex) @Matches(HEX, { message: HEX_MSG }) surface?: string;
  @IsOptional() @Transform(({ value }) => (typeof value === 'string' ? (value.trim() === '' ? null : value.trim().toUpperCase()) : value)) @ValidateIf((_, v) => v !== null) @Matches(HEX, { message: HEX_MSG }) accent?: string | null;
}
class OrderDto { @IsArray() @ArrayMaxSize(100) @IsString({ each: true }) ids: string[] }

@Controller('settings')
export class SettingsController {
  constructor(private prisma: PrismaService, private audit: AuditService) {}

  private async current() {
    const s = await this.prisma.organizationSettings.upsert({ where: { id: 'default' }, create: { id: 'default' }, update: {} });
    const links = await this.prisma.socialLink.findMany({ orderBy: [{ sortOrder: 'asc' }, { createdAt: 'asc' }] });
    return {
      logoUrl: fileUrl('public', s.logoPath), footerText: s.footerText, postalAddress: s.postalAddress,
      socialLinks: links.map((l) => ({ id: l.id, platform: l.platform, url: l.url, enabled: l.enabled, sortOrder: l.sortOrder })), updatedAt: s.updatedAt,
    };
  }

  @Get() @RequirePermission('settings.read')
  get() { return this.current(); }

  @Patch() @RequirePermission('settings.update')
  async update(@Body() b: SettingsDto, @CurrentUser() u: AuthUser) {
    const before = await this.current();
    await this.prisma.organizationSettings.update({ where: { id: 'default' }, data: { footerText: b.footerText, postalAddress: b.postalAddress } });
    const after = await this.current();
    await this.audit.log(u.actor, 'settings.update', 'OrganizationSettings', 'default', 'Updated organisation details', { before: { footerText: before.footerText, postalAddress: before.postalAddress }, after: { footerText: after.footerText, postalAddress: after.postalAddress } });
    return after;
  }

  @Post('logo') @RequirePermission('settings.update')
  @UseInterceptors(FileInterceptor('file', { limits: { fileSize: config.maxUploadBytes + 1 } }))
  async logo(@UploadedFile() file: Express.Multer.File, @CurrentUser() u: AuthUser) {
    const kind = checkImage(file, ['png', 'jpg', 'webp', 'svg']);
    await this.current();
    const name = store('public', file.buffer, kind);
    const before = await this.prisma.organizationSettings.findUnique({ where: { id: 'default' } });
    await this.prisma.organizationSettings.update({ where: { id: 'default' }, data: { logoPath: name } });
    await this.audit.log(u.actor, 'settings.logo', 'OrganizationSettings', 'default', 'Uploaded a new logo', { before: { logo: before?.logoPath }, after: { logo: name } });
    return this.current();
  }

  @Delete('logo') @RequirePermission('settings.update')
  async removeLogo(@CurrentUser() u: AuthUser) {
    await this.current();
    await this.prisma.organizationSettings.update({ where: { id: 'default' }, data: { logoPath: null } });
    await this.audit.log(u.actor, 'settings.logoRemove', 'OrganizationSettings', 'default', 'Removed the logo');
    return this.current();
  }

  // ── Member-app themes: the app-wide palette every member sees (not a personal preference)
  private async themeState() {
    const s = await this.prisma.organizationSettings.upsert({ where: { id: 'default' }, create: { id: 'default' }, update: {} });
    return { current: await publishedTheme(this.prisma), themes: await listThemes(this.prisma), defaultId: DEFAULT_APP_THEME, updatedAt: s.appThemeUpdatedAt };
  }
  private async nameTaken(name: string, exceptId?: string) {
    const hit = await this.prisma.appTheme.findFirst({ where: { name: { equals: name, mode: 'insensitive' }, ...(exceptId ? { id: { not: exceptId } } : {}) } });
    if (hit) throw conflict('A theme with this name already exists.', { fields: { name: 'Already used.' } });
  }
  private async customTheme(id: string) {
    const t = await this.prisma.appTheme.findUnique({ where: { id } });
    if (!t) throw notFound('Theme');
    if (t.builtIn) throw conflict('Built-in themes cannot be changed. Duplicate it to make your own version.');
    return t;
  }

  @Get('app-theme') @RequirePermission('settings.read')
  appTheme() { return this.themeState(); }

  @Put('app-theme') @RequirePermission('settings.update')
  async setAppTheme(@Body() b: AppThemeDto, @CurrentUser() u: AuthUser) {
    const t = await this.prisma.appTheme.findUnique({ where: { id: b.themeId } });
    if (!t) throw invalid({ themeId: 'Choose one of the available themes.' });
    const before = await publishedTheme(this.prisma);
    await this.prisma.organizationSettings.upsert({ where: { id: 'default' }, create: { id: 'default', appTheme: t.id, appThemeUpdatedAt: new Date() }, update: { appTheme: t.id, appThemeUpdatedAt: new Date() } });
    await this.audit.log(u.actor, 'settings.appTheme', 'OrganizationSettings', 'default', `Published the ${t.name} theme to the member app`, { before: { appTheme: before.id }, after: { appTheme: t.id } });
    return this.themeState();
  }

  @Post('app-themes') @RequirePermission('settings.create')
  async createTheme(@Body() b: ThemeDto, @CurrentUser() u: AuthUser) {
    await this.nameTaken(b.name);
    const max = await this.prisma.appTheme.aggregate({ _max: { sortOrder: true } });
    const t = await this.prisma.appTheme.create({ data: { name: b.name, primary: b.primary, deep: b.deep, background: b.background, surface: b.surface, accent: b.accent ?? null, sortOrder: (max._max.sortOrder ?? -1) + 1 } });
    await this.audit.log(u.actor, 'settings.themeCreate', 'AppTheme', t.id, `Created the ${t.name} theme`, { after: t });
    return this.themeState();
  }

  @Patch('app-themes/:id') @RequirePermission('settings.update')
  async updateTheme(@Param('id') id: string, @Body() b: ThemePatchDto, @CurrentUser() u: AuthUser) {
    const before = await this.customTheme(id);
    if (b.name) await this.nameTaken(b.name, id);
    const t = await this.prisma.appTheme.update({ where: { id }, data: { name: b.name, primary: b.primary, deep: b.deep, background: b.background, surface: b.surface, accent: b.accent } });
    await this.audit.log(u.actor, 'settings.themeUpdate', 'AppTheme', id, `Updated the ${t.name} theme`, { before, after: t });
    return this.themeState();
  }

  @Delete('app-themes/:id') @RequirePermission('settings.delete')
  async deleteTheme(@Param('id') id: string, @CurrentUser() u: AuthUser) {
    const t = await this.customTheme(id);
    const s = await this.prisma.organizationSettings.findUnique({ where: { id: 'default' } });
    if ((s?.appTheme ?? DEFAULT_APP_THEME) === id) throw conflict('This theme is live in the member app. Apply another theme first, then delete it.');
    await this.prisma.appTheme.delete({ where: { id } });
    await this.audit.log(u.actor, 'settings.themeDelete', 'AppTheme', id, `Deleted the ${t.name} theme`, { before: t });
    return this.themeState();
  }

  @Get('social-links') @RequirePermission('settings.read')
  async links() { return (await this.current()).socialLinks; }

  @Post('social-links') @RequirePermission('settings.create')
  async addLink(@Body() b: LinkDto, @CurrentUser() u: AuthUser) {
    const max = await this.prisma.socialLink.aggregate({ _max: { sortOrder: true } });
    const l = await this.prisma.socialLink.create({ data: { platform: b.platform, url: b.url, enabled: b.enabled ?? true, sortOrder: b.sortOrder ?? (max._max.sortOrder ?? -1) + 1 } });
    await this.audit.log(u.actor, 'settings.linkCreate', 'SocialLink', l.id, `Added ${l.platform} link`, { after: l });
    return l;
  }

  @Put('social-links/order') @RequirePermission('settings.update')
  async order(@Body() b: OrderDto, @CurrentUser() u: AuthUser) {
    await this.prisma.$transaction(b.ids.map((id, i) => this.prisma.socialLink.updateMany({ where: { id }, data: { sortOrder: i } })));
    await this.audit.log(u.actor, 'settings.linkOrder', 'SocialLink', null, 'Reordered social links', { after: { ids: b.ids } });
    return (await this.current()).socialLinks;
  }

  @Patch('social-links/:id') @RequirePermission('settings.update')
  async patchLink(@Param('id') id: string, @Body() b: LinkPatchDto, @CurrentUser() u: AuthUser) {
    const before = await this.prisma.socialLink.findUnique({ where: { id } });
    if (!before) throw notFound('Social link');
    const l = await this.prisma.socialLink.update({ where: { id }, data: b });
    await this.audit.log(u.actor, 'settings.linkUpdate', 'SocialLink', id, `Updated ${l.platform} link`, { before, after: l });
    return l;
  }

  @Delete('social-links/:id') @RequirePermission('settings.delete')
  async deleteLink(@Param('id') id: string, @CurrentUser() u: AuthUser) {
    const before = await this.prisma.socialLink.findUnique({ where: { id } });
    if (!before) throw notFound('Social link');
    await this.prisma.socialLink.delete({ where: { id } });
    await this.audit.log(u.actor, 'settings.linkDelete', 'SocialLink', id, `Deleted ${before.platform} link`, { before });
    return { ok: true };
  }
}
