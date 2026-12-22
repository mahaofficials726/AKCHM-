import { Body, Controller, Delete, Get, Param, Patch, Post, Put, Query, UploadedFile, UseInterceptors } from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { Prisma } from '@prisma/client';
import { Transform, Type } from 'class-transformer';
import {
  ArrayMaxSize, IsArray, IsBoolean, IsEmail, IsInt, IsISO8601, IsObject, IsOptional, IsString, Matches, MaxLength, Min, MinLength, ValidateIf, ValidateNested,
} from 'class-validator';
import { AuditService } from '../../common/audit.service';
import { AuthUser, CurrentUser, Public, RequirePermission } from '../../common/auth';
import { config } from '../../common/config';
import { conflict, invalid, notFound } from '../../common/errors';
import { checkImage, fileUrl, store } from '../../common/files';
import { PrismaService } from '../../common/prisma.service';
import { ContentLang, cleanKn, contentLang, knOf, local } from '../../domain/content-language';

/**
 * App content shown in the member app: announcements (up to 3 images each),
 * services and the home page (slider, About Us, Vision, Mission).
 *
 * Admin routes live under `/content` and use the Settings permissions. The
 * app reads the published content from the `/public/*` routes below.
 * Images are uploaded first (`POST /content/images`) and then referenced by
 * the returned key.
 */

const IMAGE_KEY = /^[A-Za-z0-9_-]+\.(png|jpg|webp)$/;
const YMD = /^\d{4}-\d{2}-\d{2}$/;
/** '2026-12-31' → Date at UTC midnight; null clears; undefined leaves unchanged. */
const day = (v: string | null | undefined) => (v === undefined ? undefined : v === null ? null : new Date(`${v}T00:00:00Z`));
const KEY_MSG = { message: 'Upload the image again.' };
const trimNull = ({ value }: { value: unknown }) => (typeof value === 'string' ? (value.trim() === '' ? null : value.trim()) : value);
const trim = ({ value }: { value: unknown }) => (typeof value === 'string' ? value.trim() : value);
const lines = ({ value }: { value: unknown }) =>
  Array.isArray(value) ? value.filter((v): v is string => typeof v === 'string').map((v) => v.trim()).filter(Boolean) : value;
const nullable = (_: unknown, v: unknown) => v !== null;
const url = (key: string | null | undefined) => fileUrl('public', key ?? null);

// Kannada versions (all optional; an empty field shows the English text in the app).
class AnnouncementKnDto {
  @IsOptional() @Transform(trim) @IsString() @MaxLength(160) title?: string;
  @IsOptional() @Transform(trim) @IsString() @MaxLength(5000) body?: string;
  @IsOptional() @Transform(trim) @IsString() @MaxLength(80) location?: string;
}
class ServiceKnDto {
  @IsOptional() @Transform(trim) @IsString() @MaxLength(120) title?: string;
  @IsOptional() @Transform(trim) @IsString() @MaxLength(240) shortDescription?: string;
  @IsOptional() @Transform(trim) @IsString() @MaxLength(5000) description?: string;
  @IsOptional() @Transform(trim) @IsString() @MaxLength(80) category?: string;
  @IsOptional() @Transform(lines) @IsArray() @ArrayMaxSize(30) @IsString({ each: true }) @MaxLength(300, { each: true }) benefits?: string[];
  @IsOptional() @Transform(lines) @IsArray() @ArrayMaxSize(30) @IsString({ each: true }) @MaxLength(300, { each: true }) eligibility?: string[];
  @IsOptional() @Transform(lines) @IsArray() @ArrayMaxSize(30) @IsString({ each: true }) @MaxLength(300, { each: true }) documents?: string[];
  @IsOptional() @Transform(trim) @IsString() @MaxLength(3000) instructions?: string;
}
class HomeKnDto {
  @IsOptional() @Transform(trim) @IsString() @MaxLength(2000) aboutBody?: string;
  @IsOptional() @Transform(trim) @IsString() @MaxLength(120) visionTitle?: string;
  @IsOptional() @Transform(trim) @IsString() @MaxLength(2000) visionBody?: string;
  @IsOptional() @Transform(trim) @IsString() @MaxLength(120) missionTitle?: string;
  @IsOptional() @Transform(trim) @IsString() @MaxLength(2000) missionBody?: string;
}
class PageKnDto {
  @IsOptional() @Transform(trim) @IsString() @MaxLength(120) title?: string;
  @IsOptional() @IsString() @MaxLength(50000) content?: string;
}

class AnnouncementDto {
  @Transform(trim) @IsString() @MinLength(2, { message: 'Enter a title.' }) @MaxLength(160) title: string;
  @Transform(trim) @IsString() @MinLength(2, { message: 'Enter the announcement text.' }) @MaxLength(5000) body: string;
  @IsOptional() @IsArray() @ArrayMaxSize(3, { message: 'Add at most 3 images.' }) @Matches(IMAGE_KEY, { each: true, ...KEY_MSG }) images?: string[];
  @IsOptional() @Transform(trimNull) @ValidateIf(nullable) @Matches(YMD, { message: 'Enter a valid date.' }) eventDate?: string | null;
  @IsOptional() @Transform(trimNull) @ValidateIf(nullable) @IsString() @MaxLength(80) location?: string | null;
  @IsOptional() @IsBoolean() pinned?: boolean;
  @IsOptional() @IsBoolean() published?: boolean;
  @IsOptional() @IsISO8601() publishedAt?: string;
  @IsOptional() @IsObject() @ValidateNested() @Type(() => AnnouncementKnDto) kn?: AnnouncementKnDto;
}
class AnnouncementPatchDto {
  @IsOptional() @Transform(trim) @IsString() @MinLength(2, { message: 'Enter a title.' }) @MaxLength(160) title?: string;
  @IsOptional() @Transform(trim) @IsString() @MinLength(2, { message: 'Enter the announcement text.' }) @MaxLength(5000) body?: string;
  @IsOptional() @IsArray() @ArrayMaxSize(3, { message: 'Add at most 3 images.' }) @Matches(IMAGE_KEY, { each: true, ...KEY_MSG }) images?: string[];
  @IsOptional() @Transform(trimNull) @ValidateIf(nullable) @Matches(YMD, { message: 'Enter a valid date.' }) eventDate?: string | null;
  @IsOptional() @Transform(trimNull) @ValidateIf(nullable) @IsString() @MaxLength(80) location?: string | null;
  @IsOptional() @IsBoolean() pinned?: boolean;
  @IsOptional() @IsBoolean() published?: boolean;
  @IsOptional() @IsISO8601() publishedAt?: string;
  @IsOptional() @IsObject() @ValidateNested() @Type(() => AnnouncementKnDto) kn?: AnnouncementKnDto;
}

class ServiceDto {
  @Transform(trim) @IsString() @MinLength(2, { message: 'Enter the service name.' }) @MaxLength(120) title: string;
  @Transform(trim) @IsString() @MinLength(2, { message: 'Enter a short description.' }) @MaxLength(240) shortDescription: string;
  @IsOptional() @Transform(trimNull) @ValidateIf(nullable) @IsString() @MaxLength(5000) description?: string | null;
  @IsOptional() @Transform(trimNull) @ValidateIf(nullable) @IsString() @MaxLength(80) category?: string | null;
  @IsOptional() @Transform(trimNull) @ValidateIf(nullable) @IsString() @MaxLength(40) icon?: string | null;
  @IsOptional() @Transform(trimNull) @ValidateIf(nullable) @Matches(IMAGE_KEY, KEY_MSG) image?: string | null;
  @IsOptional() @Transform(lines) @IsArray() @ArrayMaxSize(30) @IsString({ each: true }) @MaxLength(300, { each: true }) benefits?: string[];
  @IsOptional() @Transform(lines) @IsArray() @ArrayMaxSize(30) @IsString({ each: true }) @MaxLength(300, { each: true }) eligibility?: string[];
  @IsOptional() @Transform(lines) @IsArray() @ArrayMaxSize(30) @IsString({ each: true }) @MaxLength(300, { each: true }) documents?: string[];
  @IsOptional() @Transform(trimNull) @ValidateIf(nullable) @IsString() @MaxLength(3000) instructions?: string | null;
  @IsOptional() @Transform(trimNull) @ValidateIf(nullable) @IsString() @MaxLength(120) contactName?: string | null;
  @IsOptional() @Transform(trimNull) @ValidateIf(nullable) @IsString() @MaxLength(30) contactPhone?: string | null;
  @IsOptional() @Transform(trimNull) @ValidateIf(nullable) @IsEmail({}, { message: 'Enter a valid email.' }) @MaxLength(160) contactEmail?: string | null;
  @IsOptional() @IsInt() @Min(0) sortOrder?: number;
  @IsOptional() @IsBoolean() published?: boolean;
  @IsOptional() @IsObject() @ValidateNested() @Type(() => ServiceKnDto) kn?: ServiceKnDto;
}
class ServicePatchDto extends ServiceDto {
  @IsOptional() declare title: string;
  @IsOptional() declare shortDescription: string;
}

class SlideDto {
  @IsOptional() @Transform(trim) @IsString() @MaxLength(120) title?: string;
  @IsOptional() @Transform(trim) @IsString() @MaxLength(300) body?: string;
  @IsOptional() @Transform(trim) @IsString() @MaxLength(120) titleKn?: string;
  @IsOptional() @Transform(trim) @IsString() @MaxLength(300) bodyKn?: string;
  @IsOptional() @Transform(trimNull) @ValidateIf(nullable) @Matches(IMAGE_KEY, KEY_MSG) image?: string | null;
}
class HomeDto {
  @IsOptional() @IsArray() @ArrayMaxSize(8, { message: 'Add at most 8 slides.' }) @ValidateNested({ each: true }) @Type(() => SlideDto) slides?: SlideDto[];
  @IsOptional() @Transform(trimNull) @ValidateIf(nullable) @IsString() @MaxLength(2000) aboutBody?: string | null;
  @IsOptional() @Transform(trimNull) @ValidateIf(nullable) @Matches(IMAGE_KEY, KEY_MSG) aboutImage?: string | null;
  @IsOptional() @Transform(trimNull) @ValidateIf(nullable) @IsString() @MaxLength(120) visionTitle?: string | null;
  @IsOptional() @Transform(trimNull) @ValidateIf(nullable) @IsString() @MaxLength(2000) visionBody?: string | null;
  @IsOptional() @Transform(trimNull) @ValidateIf(nullable) @Matches(IMAGE_KEY, KEY_MSG) visionImage?: string | null;
  @IsOptional() @Transform(trimNull) @ValidateIf(nullable) @IsString() @MaxLength(120) missionTitle?: string | null;
  @IsOptional() @Transform(trimNull) @ValidateIf(nullable) @IsString() @MaxLength(2000) missionBody?: string | null;
  @IsOptional() @Transform(trimNull) @ValidateIf(nullable) @Matches(IMAGE_KEY, KEY_MSG) missionImage?: string | null;
  @IsOptional() @IsObject() @ValidateNested() @Type(() => HomeKnDto) kn?: HomeKnDto;
}

const SLUG = /^[a-z0-9]+(?:-[a-z0-9]+)*$/;
const HTTP_URL = /^https?:\/\/\S+$/i;

class PageDto {
  @Transform(trim) @IsString() @MinLength(2, { message: 'Enter a title.' }) @MaxLength(120) title: string;
  @IsOptional() @Transform(trim) @IsString() @MaxLength(80) @Matches(SLUG, { message: 'Use lowercase letters, numbers and dashes.' }) slug?: string;
  @IsOptional() @IsString() @MaxLength(50000) content?: string;
  @IsOptional() @Transform(trimNull) @ValidateIf(nullable) @Matches(HTTP_URL, { message: 'Enter a full link starting with https://' }) @MaxLength(500) linkUrl?: string | null;
  @IsOptional() @IsInt() @Min(0) sortOrder?: number;
  @IsOptional() @IsBoolean() published?: boolean;
  @IsOptional() @IsObject() @ValidateNested() @Type(() => PageKnDto) kn?: PageKnDto;
}
class PagePatchDto extends PageDto {
  @IsOptional() declare title: string;
}

type AnnouncementRow = Prisma.AnnouncementGetPayload<object>;
type ServiceRow = Prisma.ServiceGetPayload<object>;
type StoredSlide = { title?: string; body?: string; titleKn?: string; bodyKn?: string; imagePath?: string | null };

const slug = (title: string) =>
  title.toLowerCase().normalize('NFKD').replace(/[^a-z0-9]+/g, '-').replace(/^-+|-+$/g, '').slice(0, 60) || 'service';

const storedSlides = (v: unknown): StoredSlide[] => (Array.isArray(v) ? (v as StoredSlide[]) : []);

/** Announcement as the app and the admin read it; `images` are storage keys for editing. */
const announcementView = (a: AnnouncementRow, admin = false, lang: ContentLang = 'en') => ({
  id: a.id, title: local(lang, a.kn, 'title', a.title), body: local(lang, a.kn, 'body', a.body),
  imageUrl: url(a.imagePaths[0]), imageUrls: a.imagePaths.map((p) => url(p)),
  eventDate: a.eventDate ? a.eventDate.toISOString().slice(0, 10) : null, location: local(lang, a.kn, 'location', a.location),
  pinned: a.pinned, publishedAt: a.publishedAt,
  ...(admin ? { images: a.imagePaths, published: a.published, updatedAt: a.updatedAt, kn: knOf(a.kn) } : {}),
});

const serviceCard = (s: ServiceRow, lang: ContentLang = 'en') => ({
  id: s.id, slug: s.slug, title: local(lang, s.kn, 'title', s.title), shortDescription: local(lang, s.kn, 'shortDescription', s.shortDescription), icon: s.icon,
  imageUrl: url(s.imagePath), category: s.category ? { name: local(lang, s.kn, 'category', s.category) } : null,
});

const serviceDetail = (s: ServiceRow, admin = false, lang: ContentLang = 'en') => ({
  ...serviceCard(s, lang), description: local(lang, s.kn, 'description', s.description),
  benefits: local(lang, s.kn, 'benefits', s.benefits), eligibility: local(lang, s.kn, 'eligibility', s.eligibility), documents: local(lang, s.kn, 'documents', s.documents),
  instructions: local(lang, s.kn, 'instructions', s.instructions), contact: { name: s.contactName, phone: s.contactPhone, email: s.contactEmail }, faqs: [],
  ...(admin
    ? { image: s.imagePath, categoryName: s.category, contactName: s.contactName, contactPhone: s.contactPhone, contactEmail: s.contactEmail, sortOrder: s.sortOrder, published: s.published, updatedAt: s.updatedAt, kn: knOf(s.kn) }
    : {}),
});

const liveAnnouncements = (): Prisma.AnnouncementWhereInput => ({ published: true, publishedAt: { lte: new Date() } });
const announcementOrder: Prisma.AnnouncementOrderByWithRelationInput[] = [{ pinned: 'desc' }, { publishedAt: 'desc' }];

@Controller()
export class ContentController {
  constructor(private prisma: PrismaService, private audit: AuditService) {}

  // ───────────── Images ─────────────

  @Post('content/images') @RequirePermission('settings.update')
  @UseInterceptors(FileInterceptor('file', { limits: { fileSize: config.maxUploadBytes + 1 } }))
  image(@UploadedFile() file: Express.Multer.File) {
    const key = store('public', file?.buffer, checkImage(file, ['jpg', 'png', 'webp']));
    return { key, url: url(key) };
  }

  // ───────────── Announcements (admin) ─────────────

  @Get('content/announcements') @RequirePermission('settings.read')
  async announcements() {
    const rows = await this.prisma.announcement.findMany({ orderBy: announcementOrder });
    return { items: rows.map((a) => announcementView(a, true)) };
  }

  @Post('content/announcements') @RequirePermission('settings.create')
  async addAnnouncement(@Body() b: AnnouncementDto, @CurrentUser() u: AuthUser) {
    const a = await this.prisma.announcement.create({
      data: { title: b.title, body: b.body, imagePaths: b.images ?? [], eventDate: day(b.eventDate) ?? null, location: b.location ?? null, pinned: b.pinned ?? false, published: b.published ?? true, kn: cleanKn(b.kn), ...(b.publishedAt ? { publishedAt: new Date(b.publishedAt) } : {}) },
    });
    await this.audit.log(u.actor, 'content.announcementCreate', 'Announcement', a.id, `Posted announcement "${a.title}"`, { after: a });
    return announcementView(a, true);
  }

  @Patch('content/announcements/:id') @RequirePermission('settings.update')
  async patchAnnouncement(@Param('id') id: string, @Body() b: AnnouncementPatchDto, @CurrentUser() u: AuthUser) {
    const before = await this.prisma.announcement.findUnique({ where: { id } });
    if (!before) throw notFound('Announcement');
    const a = await this.prisma.announcement.update({
      where: { id },
      data: { title: b.title, body: b.body, imagePaths: b.images, eventDate: day(b.eventDate), location: b.location, pinned: b.pinned, published: b.published, publishedAt: b.publishedAt ? new Date(b.publishedAt) : undefined, kn: cleanKn(b.kn) },
    });
    await this.audit.log(u.actor, 'content.announcementUpdate', 'Announcement', id, `Updated announcement "${a.title}"`, { before, after: a });
    return announcementView(a, true);
  }

  @Delete('content/announcements/:id') @RequirePermission('settings.delete')
  async deleteAnnouncement(@Param('id') id: string, @CurrentUser() u: AuthUser) {
    const before = await this.prisma.announcement.findUnique({ where: { id } });
    if (!before) throw notFound('Announcement');
    await this.prisma.announcement.delete({ where: { id } });
    await this.audit.log(u.actor, 'content.announcementDelete', 'Announcement', id, `Deleted announcement "${before.title}"`, { before });
    return { ok: true };
  }

  // ───────────── Services (admin) ─────────────

  @Get('content/services') @RequirePermission('settings.read')
  async services() {
    const rows = await this.prisma.service.findMany({ orderBy: [{ sortOrder: 'asc' }, { createdAt: 'asc' }] });
    return { items: rows.map((s) => serviceDetail(s, true)) };
  }

  private async freeSlug(title: string) {
    const base = slug(title);
    for (let i = 1; i < 200; i++) {
      const candidate = i === 1 ? base : `${base}-${i}`;
      if (!(await this.prisma.service.findUnique({ where: { slug: candidate } }))) return candidate;
    }
    throw conflict('Choose a different service name.');
  }

  private serviceData(b: Partial<ServiceDto>) {
    return {
      title: b.title, shortDescription: b.shortDescription, description: b.description, category: b.category, icon: b.icon,
      imagePath: b.image, benefits: b.benefits, eligibility: b.eligibility, documents: b.documents, instructions: b.instructions,
      contactName: b.contactName, contactPhone: b.contactPhone, contactEmail: b.contactEmail, sortOrder: b.sortOrder, published: b.published,
      kn: cleanKn(b.kn),
    };
  }

  @Post('content/services') @RequirePermission('settings.create')
  async addService(@Body() b: ServiceDto, @CurrentUser() u: AuthUser) {
    const max = await this.prisma.service.aggregate({ _max: { sortOrder: true } });
    const s = await this.prisma.service.create({
      data: { ...this.serviceData(b), title: b.title, shortDescription: b.shortDescription, slug: await this.freeSlug(b.title), sortOrder: b.sortOrder ?? (max._max.sortOrder ?? -1) + 1 },
    });
    await this.audit.log(u.actor, 'content.serviceCreate', 'Service', s.id, `Added service "${s.title}"`, { after: s });
    return serviceDetail(s, true);
  }

  @Patch('content/services/:id') @RequirePermission('settings.update')
  async patchService(@Param('id') id: string, @Body() b: ServicePatchDto, @CurrentUser() u: AuthUser) {
    const before = await this.prisma.service.findUnique({ where: { id } });
    if (!before) throw notFound('Service');
    // The slug is the service's address in the app, so it never changes.
    const s = await this.prisma.service.update({ where: { id }, data: this.serviceData(b) });
    await this.audit.log(u.actor, 'content.serviceUpdate', 'Service', id, `Updated service "${s.title}"`, { before, after: s });
    return serviceDetail(s, true);
  }

  @Delete('content/services/:id') @RequirePermission('settings.delete')
  async deleteService(@Param('id') id: string, @CurrentUser() u: AuthUser) {
    const before = await this.prisma.service.findUnique({ where: { id } });
    if (!before) throw notFound('Service');
    await this.prisma.service.delete({ where: { id } });
    await this.audit.log(u.actor, 'content.serviceDelete', 'Service', id, `Deleted service "${before.title}"`, { before });
    return { ok: true };
  }

  // ───────────── Home page (admin) ─────────────

  private async homeRow() {
    return this.prisma.homeContent.upsert({ where: { id: 'default' }, create: { id: 'default' }, update: {} });
  }

  private async homeAdmin() {
    const h = await this.homeRow();
    return {
      slides: storedSlides(h.slides).map((s) => ({ title: s.title ?? '', body: s.body ?? '', titleKn: s.titleKn ?? '', bodyKn: s.bodyKn ?? '', image: s.imagePath ?? null, imageUrl: url(s.imagePath) })),
      aboutBody: h.aboutBody, aboutImage: h.aboutImagePath, aboutImageUrl: url(h.aboutImagePath),
      visionTitle: h.visionTitle, visionBody: h.visionBody, visionImage: h.visionImagePath, visionImageUrl: url(h.visionImagePath),
      missionTitle: h.missionTitle, missionBody: h.missionBody, missionImage: h.missionImagePath, missionImageUrl: url(h.missionImagePath),
      kn: knOf(h.kn),
      updatedAt: h.updatedAt,
    };
  }

  @Get('content/home') @RequirePermission('settings.read')
  homeForAdmin() { return this.homeAdmin(); }

  @Put('content/home') @RequirePermission('settings.update')
  async saveHome(@Body() b: HomeDto, @CurrentUser() u: AuthUser) {
    const before = await this.homeRow();
    const slides = b.slides
      ?.map((s) => ({ title: s.title ?? '', body: s.body ?? '', titleKn: s.titleKn ?? '', bodyKn: s.bodyKn ?? '', imagePath: s.image ?? null }))
      .filter((s) => s.title || s.body || s.titleKn || s.bodyKn || s.imagePath);
    const after = await this.prisma.homeContent.update({
      where: { id: 'default' },
      data: {
        slides: slides as Prisma.InputJsonValue | undefined,
        aboutBody: b.aboutBody, aboutImagePath: b.aboutImage,
        visionTitle: b.visionTitle, visionBody: b.visionBody, visionImagePath: b.visionImage,
        missionTitle: b.missionTitle, missionBody: b.missionBody, missionImagePath: b.missionImage,
        kn: cleanKn(b.kn),
      },
    });
    await this.audit.log(u.actor, 'content.homeUpdate', 'HomeContent', 'default', 'Updated the home page content', { before, after });
    return this.homeAdmin();
  }

  // ───────────── Profile pages (admin) ─────────────
  // Terms & Conditions, Privacy Policy and any other page or link the app
  // lists under Profile. The app reads them from /public/policies.

  @Get('content/pages') @RequirePermission('settings.read')
  async pages() {
    return { items: await this.prisma.appPage.findMany({ orderBy: [{ sortOrder: 'asc' }, { createdAt: 'asc' }] }) };
  }

  private async freePageSlug(title: string, wanted?: string, exceptId?: string) {
    const base = wanted || slug(title).replace(/^service$/, 'page');
    for (let i = 1; i < 200; i++) {
      const candidate = i === 1 ? base : `${base}-${i}`;
      const taken = await this.prisma.appPage.findUnique({ where: { slug: candidate } });
      if (!taken || taken.id === exceptId) return candidate;
      if (wanted) throw conflict('Another page already uses this address.', { fields: { slug: 'Another page already uses this address.' } });
    }
    throw conflict('Choose a different title.');
  }

  private checkPage(content: string, linkUrl: string | null | undefined, published: boolean) {
    if (published && !linkUrl && !content.trim())
      throw invalid({ content: 'Write the page text or add a link before publishing.' });
  }

  @Post('content/pages') @RequirePermission('settings.create')
  async addPage(@Body() b: PageDto, @CurrentUser() u: AuthUser) {
    const content = b.content ?? '';
    this.checkPage(content, b.linkUrl, b.published ?? false);
    const max = await this.prisma.appPage.aggregate({ _max: { sortOrder: true } });
    const p = await this.prisma.appPage.create({
      data: { title: b.title, slug: await this.freePageSlug(b.title, b.slug), content, linkUrl: b.linkUrl ?? null, published: b.published ?? false, kn: cleanKn(b.kn) ?? {}, sortOrder: b.sortOrder ?? (max._max.sortOrder ?? -1) + 1 },
    });
    await this.audit.log(u.actor, 'content.pageCreate', 'AppPage', p.id, `Added page "${p.title}"`, { after: p });
    return p;
  }

  @Patch('content/pages/:id') @RequirePermission('settings.update')
  async patchPage(@Param('id') id: string, @Body() b: PagePatchDto, @CurrentUser() u: AuthUser) {
    const before = await this.prisma.appPage.findUnique({ where: { id } });
    if (!before) throw notFound('Page');
    this.checkPage(b.content ?? before.content, b.linkUrl === undefined ? before.linkUrl : b.linkUrl, b.published ?? before.published);
    const p = await this.prisma.appPage.update({
      where: { id },
      data: {
        title: b.title, content: b.content, linkUrl: b.linkUrl, sortOrder: b.sortOrder, published: b.published, kn: cleanKn(b.kn),
        slug: b.slug && b.slug !== before.slug ? await this.freePageSlug(b.title ?? before.title, b.slug, id) : undefined,
      },
    });
    await this.audit.log(u.actor, 'content.pageUpdate', 'AppPage', id, `Updated page "${p.title}"`, { before, after: p });
    return p;
  }

  @Delete('content/pages/:id') @RequirePermission('settings.delete')
  async deletePage(@Param('id') id: string, @CurrentUser() u: AuthUser) {
    const before = await this.prisma.appPage.findUnique({ where: { id } });
    if (!before) throw notFound('Page');
    await this.prisma.appPage.delete({ where: { id } });
    await this.audit.log(u.actor, 'content.pageDelete', 'AppPage', id, `Deleted page "${before.title}"`, { before });
    return { ok: true };
  }

  // ───────────── Public (member app) ─────────────

  // `?lang=kn` returns the Kannada text wherever the office has entered it.

  @Public() @Get('public/home')
  async publicHome(@Query('lang') langParam?: string) {
    const lang = contentLang(langParam);
    const [h, announcements, featured] = await Promise.all([
      this.prisma.homeContent.findUnique({ where: { id: 'default' } }),
      this.prisma.announcement.findMany({ where: liveAnnouncements(), orderBy: announcementOrder, take: 5 }),
      this.prisma.service.findMany({ where: { published: true }, orderBy: [{ sortOrder: 'asc' }, { createdAt: 'asc' }], take: 6 }),
    ]);
    return {
      version: h ? h.updatedAt.getTime() : 1,
      content: h
        ? {
          slides: storedSlides(h.slides).map((s) => ({
            title: (lang === 'kn' && s.titleKn) || s.title || '', body: (lang === 'kn' && s.bodyKn) || s.body || '', imageUrl: url(s.imagePath),
          })),
          aboutPreview: local(lang, h.kn, 'aboutBody', h.aboutBody), aboutImageUrl: url(h.aboutImagePath),
          vision: { title: local(lang, h.kn, 'visionTitle', h.visionTitle), body: local(lang, h.kn, 'visionBody', h.visionBody), imageUrl: url(h.visionImagePath) },
          mission: { title: local(lang, h.kn, 'missionTitle', h.missionTitle), body: local(lang, h.kn, 'missionBody', h.missionBody), imageUrl: url(h.missionImagePath) },
        }
        : null,
      featuredServices: featured.map((s) => serviceCard(s, lang)),
      announcements: announcements.map((a) => announcementView(a, false, lang)),
    };
  }

  @Public() @Get('public/announcements')
  async publicAnnouncements(@Query('page') page?: string, @Query('pageSize') pageSize?: string, @Query('lang') lang?: string) {
    const size = Math.min(Math.max(Number(pageSize) || 20, 1), 100);
    const p = Math.max(Number(page) || 1, 1);
    const where = liveAnnouncements();
    const [rows, total] = await Promise.all([
      this.prisma.announcement.findMany({ where, orderBy: announcementOrder, skip: (p - 1) * size, take: size }),
      this.prisma.announcement.count({ where }),
    ]);
    return { items: rows.map((a) => announcementView(a, false, contentLang(lang))), page: p, pageSize: size, total };
  }

  @Public() @Get('public/services')
  async publicServices(@Query('lang') lang?: string) {
    const rows = await this.prisma.service.findMany({ where: { published: true }, orderBy: [{ sortOrder: 'asc' }, { createdAt: 'asc' }] });
    return { items: rows.map((s) => serviceCard(s, contentLang(lang))) };
  }

  @Public() @Get('public/services/:slug')
  async publicService(@Param('slug') slugParam: string, @Query('lang') lang?: string) {
    const s = await this.prisma.service.findFirst({ where: { slug: slugParam, published: true } });
    if (!s) throw notFound('Service');
    return serviceDetail(s, false, contentLang(lang));
  }
}
