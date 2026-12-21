import { Controller, Get } from '@nestjs/common';
import { Public } from '../../common/auth';
import { fileUrl } from '../../common/files';
import { PrismaService } from '../../common/prisma.service';
import { publishedTheme } from '../../domain/app-theme';

@Controller('public')
export class PublicController {
  constructor(private prisma: PrismaService) {}

  @Public() @Get('organization')
  async organization() {
    const [s, links] = await Promise.all([
      this.prisma.organizationSettings.findUnique({ where: { id: 'default' } }),
      this.prisma.socialLink.findMany({ where: { enabled: true }, orderBy: [{ sortOrder: 'asc' }, { createdAt: 'asc' }] }),
    ]);
    return {
      logoUrl: fileUrl('public', s?.logoPath ?? null), footerText: s?.footerText ?? null, postalAddress: s?.postalAddress ?? null,
      socialLinks: links.map((l) => ({ platform: l.platform, url: l.url, sortOrder: l.sortOrder })),
      appTheme: await publishedTheme(this.prisma),
    };
  }
}
