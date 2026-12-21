/**
 * Colour presets an administrator can publish to the member app. The app falls back to
 * DEFAULT_APP_THEME when nothing valid is published, so keep that id stable.
 */
export type AppThemePreset = { id: string; name: string; primary: string; deep: string; background: string; surface: string };

export const APP_THEMES: readonly AppThemePreset[] = [
  { id: 'royal-blue', name: 'Royal Blue', primary: '#2864F0', deep: '#101B3A', background: '#F5F7FC', surface: '#FFFFFF' },
  { id: 'emerald-luxe', name: 'Emerald Luxe', primary: '#087F68', deep: '#103C36', background: '#F3F8F5', surface: '#FFFFFF' },
  { id: 'indigo-lavender', name: 'Indigo Lavender', primary: '#635BDB', deep: '#272554', background: '#F6F5FC', surface: '#FFFFFF' },
  { id: 'teal-champagne', name: 'Teal Champagne', primary: '#087E8B', deep: '#123A40', background: '#F3F8F9', surface: '#FFFFFF' },
];

export const DEFAULT_APP_THEME = 'royal-blue';
export const APP_THEME_IDS = APP_THEMES.map((t) => t.id);

/** The preset for `id`, or the default when the stored id is unknown. */
export function appTheme(id: string | null | undefined): AppThemePreset {
  return APP_THEMES.find((t) => t.id === id) ?? APP_THEMES.find((t) => t.id === DEFAULT_APP_THEME)!;
}

/** Public shape sent to the member app: colours plus a version that changes on every publish. */
export function publishedTheme(s: { appTheme?: string | null; appThemeUpdatedAt?: Date | null } | null) {
  const t = appTheme(s?.appTheme);
  return { ...t, version: s?.appThemeUpdatedAt ? s.appThemeUpdatedAt.toISOString() : 'default' };
}
