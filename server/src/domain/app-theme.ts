import type { PrismaService } from '../common/prisma.service';

/**
 * Member-app colour themes. The list lives in the AppTheme table (built-ins are
 * seeded by migration); OrganizationSettings.appTheme holds the published id.
 */
export type AppThemeColours = { primary: string; deep: string; background: string; surface: string; accent: string | null };
export type AppThemeView = AppThemeColours & { id: string; name: string; builtIn: boolean; sortOrder: number };

/** The original maroon, gold and cream. The default, and the fallback for anything missing. */
export const DEFAULT_APP_THEME = 'classic-maroon';
const FALLBACK: AppThemeView = {
  id: DEFAULT_APP_THEME, name: 'Classic Maroon', primary: '#7E030D', deep: '#4C0301', background: '#FEF3E2', surface: '#FFFFFF', accent: '#F1AF35', builtIn: true, sortOrder: 0,
};

export const HEX = /^#[0-9A-F]{6}$/;

type Row = { id: string; name: string; primary: string; deep: string; background: string; surface: string; accent: string | null; builtIn: boolean; sortOrder: number };
export const themeView = (t: Row): AppThemeView => ({
  id: t.id, name: t.name, primary: t.primary, deep: t.deep, background: t.background, surface: t.surface, accent: t.accent, builtIn: t.builtIn, sortOrder: t.sortOrder,
});

export async function listThemes(prisma: PrismaService): Promise<AppThemeView[]> {
  const rows = await prisma.appTheme.findMany({ orderBy: [{ builtIn: 'desc' }, { sortOrder: 'asc' }, { createdAt: 'asc' }] });
  return rows.length ? rows.map(themeView) : [FALLBACK];
}

/** The published theme with a version that changes on every publish or edit, for the member app. */
export async function publishedTheme(prisma: PrismaService) {
  const s = await prisma.organizationSettings.findUnique({ where: { id: 'default' } });
  const id = s?.appTheme ?? DEFAULT_APP_THEME;
  const row = (await prisma.appTheme.findUnique({ where: { id } })) ?? (await prisma.appTheme.findUnique({ where: { id: DEFAULT_APP_THEME } }));
  const t = row ? themeView(row) : FALLBACK;
  const stamps = [s?.appThemeUpdatedAt, row?.updatedAt].filter((d): d is Date => !!d).map((d) => d.getTime());
  return {
    id: t.id, name: t.name, primary: t.primary, deep: t.deep, background: t.background, surface: t.surface, accent: t.accent,
    version: stamps.length ? new Date(Math.max(...stamps)).toISOString() : 'default',
  };
}
