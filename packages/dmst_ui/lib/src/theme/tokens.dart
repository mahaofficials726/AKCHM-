import 'package:flutter/material.dart';

import '../tokens/colors.dart';
import '../tokens/spacing.dart';
import 'brand.dart';

/// Semantic design tokens for the active theme, exposed as a
/// [ThemeExtension]. Read them with `context.dmst`.
@immutable
class DmstTokens extends ThemeExtension<DmstTokens> {
  /// Creates a token set. Prefer [DmstTokens.light] / [DmstTokens.dark].
  const DmstTokens({
    required this.brightness,
    required this.navy,
    required this.royal,
    required this.electric,
    required this.violet,
    required this.cyan,
    required this.primaryFill,
    required this.onPrimaryFill,
    required this.accentSoft,
    required this.focusRing,
    required this.link,
    required this.background,
    required this.surface,
    required this.surfaceRaised,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.success,
    required this.successSoft,
    required this.warning,
    required this.warningSoft,
    required this.danger,
    required this.dangerSoft,
    required this.info,
    required this.infoSoft,
    required this.neutral,
    required this.neutralSoft,
    required this.sidebar,
    required this.sidebarText,
    required this.sidebarTextMuted,
    required this.sidebarActive,
  });

  /// Light token set, with optional CMS [brand] overrides.
  factory DmstTokens.light([DmstBrand? brand]) {
    final Color navy = brand?.primary ?? DmstColors.navy;
    final Color royal = brand?.secondary ?? DmstColors.royal;
    final Color violet = brand?.accent ?? DmstColors.violet;
    const Color surface = DmstColors.surface;
    final Color sidebarOn = DmstColors.onColor(navy);
    return DmstTokens(
      brightness: Brightness.light,
      navy: navy,
      royal: royal,
      electric: brand?.secondary == null
          ? DmstColors.electric
          : Color.lerp(royal, DmstColors.white, 0.14)!,
      violet: violet,
      cyan: DmstColors.cyan,
      primaryFill: navy,
      onPrimaryFill: DmstColors.onColor(navy),
      accentSoft: DmstColors.soft(royal, surface, 0.10),
      focusRing: royal.withValues(alpha: 0.18),
      link: DmstColors.contrast(navy, surface) >= 4.5
          ? navy
          : DmstColors.textPrimary,
      background: DmstColors.background,
      surface: surface,
      surfaceRaised: surface,
      border: DmstColors.border,
      textPrimary: DmstColors.textPrimary,
      textSecondary: DmstColors.textSecondary,
      success: DmstColors.success,
      successSoft: DmstColors.soft(DmstColors.success, surface),
      warning: DmstColors.warning,
      warningSoft: DmstColors.soft(DmstColors.warning, surface),
      danger: DmstColors.danger,
      dangerSoft: DmstColors.soft(DmstColors.danger, surface, 0.10),
      info: DmstColors.info,
      infoSoft: DmstColors.soft(DmstColors.info, surface, 0.10),
      neutral: DmstColors.neutral,
      neutralSoft: DmstColors.soft(DmstColors.neutral, surface),
      sidebar: navy,
      sidebarText: sidebarOn,
      sidebarTextMuted: sidebarOn.withValues(alpha: 0.66),
      sidebarActive: sidebarOn.withValues(alpha: 0.12),
    );
  }

  /// Dark token set, with optional CMS [brand] overrides.
  factory DmstTokens.dark([DmstBrand? brand]) {
    const Color surface = DmstColors.darkSurface;
    const Color bg = DmstColors.darkBackground;
    // Accent must stay visible on dark surfaces; otherwise keep the default.
    Color visible(Color? candidate, Color fallback) =>
        candidate != null && DmstColors.contrast(candidate, surface) >= 3
            ? candidate
            : fallback;
    final Color royal = visible(brand?.secondary, DmstColors.electric);
    final Color violet = visible(brand?.accent, DmstColors.violet);
    // Navy would vanish as a fill on dark: use the brand primary only when
    // it is light enough, else Electric Blue (or the visible brand accent).
    final Color fill = visible(brand?.primary, royal);
    return DmstTokens(
      brightness: Brightness.dark,
      navy: brand?.primary ?? DmstColors.navy,
      royal: royal,
      electric: Color.lerp(royal, DmstColors.white, 0.16)!,
      violet: violet,
      cyan: DmstColors.cyan,
      primaryFill: fill,
      onPrimaryFill: DmstColors.onColor(fill),
      accentSoft: DmstColors.soft(royal, surface, 0.18),
      focusRing: royal.withValues(alpha: 0.30),
      link: DmstColors.darkTextPrimary,
      background: bg,
      surface: surface,
      surfaceRaised: DmstColors.darkSurfaceRaised,
      border: DmstColors.darkBorder,
      textPrimary: DmstColors.darkTextPrimary,
      textSecondary: DmstColors.darkTextSecondary,
      success: DmstColors.darkSuccess,
      successSoft: DmstColors.soft(DmstColors.darkSuccess, surface, 0.14),
      warning: DmstColors.darkWarning,
      warningSoft: DmstColors.soft(DmstColors.darkWarning, surface, 0.14),
      danger: DmstColors.darkDanger,
      dangerSoft: DmstColors.soft(DmstColors.darkDanger, surface, 0.14),
      info: DmstColors.darkInfo,
      infoSoft: DmstColors.soft(DmstColors.darkInfo, surface, 0.14),
      neutral: DmstColors.darkNeutral,
      neutralSoft: DmstColors.soft(DmstColors.darkNeutral, surface, 0.14),
      sidebar: DmstColors.darkSidebar,
      sidebarText: DmstColors.darkTextPrimary,
      sidebarTextMuted: DmstColors.darkTextSecondary,
      sidebarActive: DmstColors.white.withValues(alpha: 0.08),
    );
  }

  /// Brightness these tokens were built for.
  final Brightness brightness;

  /// Brand primary (Midnight Navy unless overridden).
  final Color navy;

  /// Interactive accent (Royal Blue; Electric Blue in dark).
  final Color royal;

  /// Hover/pressed tone of [royal].
  final Color electric;

  /// Secondary accent (Premium Violet).
  final Color violet;

  /// Selective highlight (Soft Cyan).
  final Color cyan;

  /// Fill of primary buttons and other solid brand surfaces.
  final Color primaryFill;

  /// Text/icon colour on [primaryFill].
  final Color onPrimaryFill;

  /// Soft blue tint for tonal buttons and selected states.
  final Color accentSoft;

  /// Soft halo drawn around focused inputs.
  final Color focusRing;

  /// Colour of underlined text links.
  final Color link;

  /// Page background.
  final Color background;

  /// Cards, inputs, sheets, tables.
  final Color surface;

  /// Raised surfaces: menus, dialogs, sticky bars.
  final Color surfaceRaised;

  /// Hairlines and borders.
  final Color border;

  /// Headings and body text.
  final Color textPrimary;

  /// Supporting text, placeholders, captions.
  final Color textSecondary;

  /// Success colour.
  final Color success;

  /// Success background tint.
  final Color successSoft;

  /// Warning colour.
  final Color warning;

  /// Warning background tint.
  final Color warningSoft;

  /// Danger colour.
  final Color danger;

  /// Danger background tint.
  final Color dangerSoft;

  /// Info colour.
  final Color info;

  /// Info background tint.
  final Color infoSoft;

  /// Neutral colour.
  final Color neutral;

  /// Neutral background tint.
  final Color neutralSoft;

  /// Admin sidebar background.
  final Color sidebar;

  /// Sidebar text and selected icons.
  final Color sidebarText;

  /// Sidebar unselected items.
  final Color sidebarTextMuted;

  /// Sidebar selected-item background.
  final Color sidebarActive;

  /// True for the dark token set.
  bool get isDark => brightness == Brightness.dark;

  /// Soft shadow for raised items in this theme.
  List<BoxShadow> get raisedShadow =>
      isDark ? DmstShadows.raisedDark : DmstShadows.raised;

  /// Disabled fill for inputs and buttons.
  Color get disabledFill => isDark ? surfaceRaised : background;

  /// Disabled text/icon colour.
  Color get disabledText => textSecondary.withValues(alpha: 0.6);

  /// Row/item hover overlay.
  Color get hover =>
      isDark ? const Color(0x0FFFFFFF) : const Color(0x0A101B3A);

  /// Base colour of skeleton placeholders.
  Color get skeleton => isDark ? const Color(0xFF1D2947) : const Color(0xFFE9EEF6);

  /// Highlight colour of the skeleton shimmer.
  Color get skeletonHighlight =>
      isDark ? const Color(0xFF2A3759) : const Color(0xFFF6F8FC);

  /// A text-safe version of a semantic [color] for use on its soft tint
  /// (darkened slightly in light mode so 12 px chip text meets AA).
  Color onSoft(Color color) =>
      isDark ? color : Color.lerp(color, textPrimary, 0.28)!;

  @override
  DmstTokens copyWith({Color? navy, Color? royal, Color? violet}) => DmstTokens(
        brightness: brightness,
        navy: navy ?? this.navy,
        royal: royal ?? this.royal,
        electric: electric,
        violet: violet ?? this.violet,
        cyan: cyan,
        primaryFill: primaryFill,
        onPrimaryFill: onPrimaryFill,
        accentSoft: accentSoft,
        focusRing: focusRing,
        link: link,
        background: background,
        surface: surface,
        surfaceRaised: surfaceRaised,
        border: border,
        textPrimary: textPrimary,
        textSecondary: textSecondary,
        success: success,
        successSoft: successSoft,
        warning: warning,
        warningSoft: warningSoft,
        danger: danger,
        dangerSoft: dangerSoft,
        info: info,
        infoSoft: infoSoft,
        neutral: neutral,
        neutralSoft: neutralSoft,
        sidebar: sidebar,
        sidebarText: sidebarText,
        sidebarTextMuted: sidebarTextMuted,
        sidebarActive: sidebarActive,
      );

  @override
  DmstTokens lerp(ThemeExtension<DmstTokens>? other, double t) {
    if (other is! DmstTokens) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return DmstTokens(
      brightness: t < 0.5 ? brightness : other.brightness,
      navy: l(navy, other.navy),
      royal: l(royal, other.royal),
      electric: l(electric, other.electric),
      violet: l(violet, other.violet),
      cyan: l(cyan, other.cyan),
      primaryFill: l(primaryFill, other.primaryFill),
      onPrimaryFill: l(onPrimaryFill, other.onPrimaryFill),
      accentSoft: l(accentSoft, other.accentSoft),
      focusRing: l(focusRing, other.focusRing),
      link: l(link, other.link),
      background: l(background, other.background),
      surface: l(surface, other.surface),
      surfaceRaised: l(surfaceRaised, other.surfaceRaised),
      border: l(border, other.border),
      textPrimary: l(textPrimary, other.textPrimary),
      textSecondary: l(textSecondary, other.textSecondary),
      success: l(success, other.success),
      successSoft: l(successSoft, other.successSoft),
      warning: l(warning, other.warning),
      warningSoft: l(warningSoft, other.warningSoft),
      danger: l(danger, other.danger),
      dangerSoft: l(dangerSoft, other.dangerSoft),
      info: l(info, other.info),
      infoSoft: l(infoSoft, other.infoSoft),
      neutral: l(neutral, other.neutral),
      neutralSoft: l(neutralSoft, other.neutralSoft),
      sidebar: l(sidebar, other.sidebar),
      sidebarText: l(sidebarText, other.sidebarText),
      sidebarTextMuted: l(sidebarTextMuted, other.sidebarTextMuted),
      sidebarActive: l(sidebarActive, other.sidebarActive),
    );
  }
}

/// Shorthand access to [DmstTokens].
extension DmstThemeContext on BuildContext {
  /// Tokens of the active theme. Falls back to the default light/dark set
  /// when the app theme was not built with `DmstTheme`.
  DmstTokens get dmst {
    final ThemeData theme = Theme.of(this);
    return theme.extension<DmstTokens>() ??
        (theme.brightness == Brightness.dark
            ? DmstTokens.dark()
            : DmstTokens.light());
  }
}
