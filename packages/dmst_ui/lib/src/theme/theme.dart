import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../tokens/colors.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';
import 'brand.dart';
import 'input_border.dart';
import 'tokens.dart';

/// Builds the Midnight Sapphire [ThemeData] for both apps.
abstract final class DmstTheme {
  /// Light theme, with optional CMS [brand] overrides.
  static ThemeData light({DmstBrand? brand, bool? webBody}) =>
      build(brightness: Brightness.light, brand: brand, webBody: webBody);

  /// Dark theme, with optional CMS [brand] overrides.
  static ThemeData dark({DmstBrand? brand, bool? webBody}) =>
      build(brightness: Brightness.dark, brand: brand, webBody: webBody);

  /// Builds the theme for [brightness].
  ///
  /// [webBody] forces the 14/21 web body size (defaults to `kIsWeb`).
  static ThemeData build({
    Brightness brightness = Brightness.light,
    DmstBrand? brand,
    bool? webBody,
  }) {
    final bool dark = brightness == Brightness.dark;
    final DmstTokens t = dark ? DmstTokens.dark(brand) : DmstTokens.light(brand);
    final TextTheme text = DmstTypography.textTheme(
      primary: t.textPrimary,
      secondary: t.textSecondary,
      webBody: webBody,
    );
    final TextStyle body = text.bodyMedium!;
    final Color onRoyal = DmstColors.onColor(t.royal);

    final ColorScheme scheme = ColorScheme(
      brightness: brightness,
      primary: t.primaryFill,
      onPrimary: t.onPrimaryFill,
      primaryContainer: t.accentSoft,
      onPrimaryContainer: dark ? t.textPrimary : t.navy,
      secondary: t.royal,
      onSecondary: onRoyal,
      secondaryContainer: t.accentSoft,
      onSecondaryContainer: t.textPrimary,
      tertiary: t.violet,
      onTertiary: DmstColors.onColor(t.violet),
      tertiaryContainer: DmstColors.soft(t.violet, t.surface, 0.14),
      onTertiaryContainer: t.textPrimary,
      error: t.danger,
      onError: DmstColors.onColor(t.danger),
      errorContainer: t.dangerSoft,
      onErrorContainer: t.onSoft(t.danger),
      surface: t.surface,
      onSurface: t.textPrimary,
      onSurfaceVariant: t.textSecondary,
      surfaceDim: t.background,
      surfaceBright: t.surfaceRaised,
      surfaceContainerLowest: t.surface,
      surfaceContainerLow: t.surface,
      surfaceContainer: t.surfaceRaised,
      surfaceContainerHigh: t.surfaceRaised,
      surfaceContainerHighest: dark ? t.border : t.background,
      outline: t.border,
      outlineVariant: t.border,
      shadow: const Color(0xFF101B3A),
      scrim: const Color(0xFF060B18),
      inverseSurface: dark ? DmstColors.surface : DmstColors.navy,
      onInverseSurface: dark ? DmstColors.textPrimary : DmstColors.white,
      inversePrimary: dark ? DmstColors.navy : DmstColors.electric,
      surfaceTint: Colors.transparent,
    );

    final Color shadowColor =
        dark ? const Color(0x52000000) : const Color(0x14101B3A);
    const RoundedRectangleBorder mdShape =
        RoundedRectangleBorder(borderRadius: DmstRadius.brMd);
    final RoundedRectangleBorder raisedShape = RoundedRectangleBorder(
      borderRadius: DmstRadius.brMd,
      side: BorderSide(color: t.border),
    );

    WidgetStateProperty<Color?> overlay(Color base) =>
        WidgetStateProperty.resolveWith((Set<WidgetState> s) {
          if (s.contains(WidgetState.pressed)) {
            return base.withValues(alpha: 0.14);
          }
          if (s.contains(WidgetState.hovered)) {
            return base.withValues(alpha: 0.08);
          }
          if (s.contains(WidgetState.focused)) {
            return base.withValues(alpha: 0.12);
          }
          return null;
        });

    DmstInputBorder inputBorder(Color color, {double width = 1, Color? ring}) =>
        DmstInputBorder(
          borderSide: BorderSide(color: color, width: width),
          ringColor: ring ?? const Color(0x00000000),
        );

    final WidgetStateProperty<Color?> toggleFill =
        WidgetStateProperty.resolveWith((Set<WidgetState> s) {
      if (s.contains(WidgetState.disabled)) {
        return s.contains(WidgetState.selected)
            ? t.textSecondary.withValues(alpha: 0.4)
            : Colors.transparent;
      }
      if (s.contains(WidgetState.selected)) return t.primaryFill;
      return Colors.transparent;
    });
    final WidgetStateBorderSide toggleSide =
        WidgetStateBorderSide.resolveWith((Set<WidgetState> s) {
      if (s.contains(WidgetState.error)) {
        return BorderSide(color: t.danger, width: 1.5);
      }
      if (s.contains(WidgetState.selected)) {
        return const BorderSide(color: Colors.transparent, width: 0);
      }
      if (s.contains(WidgetState.disabled)) {
        return BorderSide(color: t.border, width: 1.5);
      }
      return BorderSide(
        color: dark ? t.textSecondary : const Color(0xFFB4BFD1),
        width: 1.5,
      );
    });

    final ButtonStyle filled = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll<Size>(Size(64, 52)),
      padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(
        EdgeInsets.symmetric(horizontal: 20),
      ),
      shape: const WidgetStatePropertyAll<OutlinedBorder>(mdShape),
      textStyle: const WidgetStatePropertyAll<TextStyle>(DmstTypography.button),
      elevation: const WidgetStatePropertyAll<double>(0),
      backgroundColor: WidgetStateProperty.resolveWith((Set<WidgetState> s) =>
          s.contains(WidgetState.disabled) ? t.disabledFill : t.primaryFill),
      foregroundColor: WidgetStateProperty.resolveWith((Set<WidgetState> s) =>
          s.contains(WidgetState.disabled) ? t.disabledText : t.onPrimaryFill),
      overlayColor: overlay(t.onPrimaryFill),
    );
    final Color outlineFg = dark ? t.textPrimary : t.link;
    final ButtonStyle outlined = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll<Size>(Size(64, 52)),
      padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(
        EdgeInsets.symmetric(horizontal: 20),
      ),
      shape: const WidgetStatePropertyAll<OutlinedBorder>(mdShape),
      textStyle: const WidgetStatePropertyAll<TextStyle>(DmstTypography.button),
      backgroundColor: WidgetStatePropertyAll<Color>(t.surface),
      foregroundColor: WidgetStateProperty.resolveWith((Set<WidgetState> s) =>
          s.contains(WidgetState.disabled) ? t.disabledText : outlineFg),
      side: WidgetStateProperty.resolveWith((Set<WidgetState> s) => BorderSide(
            color: s.contains(WidgetState.disabled)
                ? t.border
                : (dark ? t.textSecondary : t.navy),
          )),
      overlayColor: overlay(outlineFg),
    );
    final ButtonStyle textBtn = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll<Size>(Size(48, 44)),
      padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(
        EdgeInsets.symmetric(horizontal: 12),
      ),
      shape: const WidgetStatePropertyAll<OutlinedBorder>(mdShape),
      textStyle:
          const WidgetStatePropertyAll<TextStyle>(DmstTypography.buttonMedium),
      foregroundColor: WidgetStateProperty.resolveWith((Set<WidgetState> s) =>
          s.contains(WidgetState.disabled) ? t.disabledText : outlineFg),
      overlayColor: overlay(outlineFg),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      extensions: <ThemeExtension<dynamic>>[t],
      fontFamily: DmstTypography.bodyFamily,
      textTheme: text,
      primaryTextTheme: text,
      scaffoldBackgroundColor: t.background,
      canvasColor: t.surface,
      cardColor: t.surface,
      dividerColor: t.border,
      disabledColor: t.disabledText,
      hintColor: t.textSecondary,
      focusColor: t.royal.withValues(alpha: 0.12),
      hoverColor: t.hover,
      highlightColor: t.hover,
      splashColor: t.royal.withValues(alpha: 0.08),
      splashFactory: kIsWeb ? NoSplash.splashFactory : InkSparkle.splashFactory,
      shadowColor: shadowColor,
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      iconTheme: IconThemeData(color: t.textPrimary, size: 20),
      primaryIconTheme: IconThemeData(color: t.textPrimary, size: 20),
      appBarTheme: AppBarTheme(
        backgroundColor: t.surface,
        foregroundColor: t.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge,
        iconTheme: IconThemeData(color: t.textPrimary, size: 22),
        shape: Border(bottom: BorderSide(color: t.border)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: WidgetStateColor.resolveWith((Set<WidgetState> s) =>
            s.contains(WidgetState.disabled) ? t.disabledFill : t.surface),
        hoverColor: Colors.transparent,
        isDense: true,
        constraints: const BoxConstraints(minHeight: 52),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        hintStyle: body.copyWith(color: t.textSecondary),
        labelStyle: body.copyWith(color: t.textSecondary),
        floatingLabelStyle: DmstTypography.label.copyWith(color: t.textPrimary),
        helperStyle: DmstTypography.caption.copyWith(color: t.textSecondary),
        helperMaxLines: 3,
        errorStyle: DmstTypography.caption.copyWith(color: t.danger),
        errorMaxLines: 3,
        counterStyle: DmstTypography.caption.copyWith(color: t.textSecondary),
        prefixIconColor: t.textSecondary,
        suffixIconColor: t.textSecondary,
        border: inputBorder(t.border),
        enabledBorder: inputBorder(t.border),
        disabledBorder: inputBorder(t.border),
        focusedBorder: inputBorder(t.royal, width: 1.5, ring: t.focusRing),
        errorBorder: inputBorder(t.danger),
        focusedErrorBorder: inputBorder(
          t.danger,
          width: 1.5,
          ring: t.danger.withValues(alpha: 0.18),
        ),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: t.royal,
        selectionColor: t.royal.withValues(alpha: 0.24),
        selectionHandleColor: t.royal,
      ),
      filledButtonTheme: FilledButtonThemeData(style: filled),
      elevatedButtonTheme: ElevatedButtonThemeData(style: filled),
      outlinedButtonTheme: OutlinedButtonThemeData(style: outlined),
      textButtonTheme: TextButtonThemeData(style: textBtn),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.resolveWith(
            (Set<WidgetState> s) => s.contains(WidgetState.disabled)
                ? t.disabledText
                : t.textPrimary,
          ),
          overlayColor: overlay(t.textPrimary),
          iconSize: const WidgetStatePropertyAll<double>(20),
          shape: const WidgetStatePropertyAll<OutlinedBorder>(
            RoundedRectangleBorder(borderRadius: DmstRadius.brSm),
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: t.primaryFill,
        foregroundColor: t.onPrimaryFill,
        elevation: 2,
        highlightElevation: 2,
        shape: const RoundedRectangleBorder(borderRadius: DmstRadius.brLg),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: toggleFill,
        checkColor: WidgetStatePropertyAll<Color>(t.onPrimaryFill),
        side: toggleSide,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(DmstRadius.checkbox)),
        ),
        overlayColor: overlay(t.royal),
        materialTapTargetSize: MaterialTapTargetSize.padded,
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((Set<WidgetState> s) {
          if (s.contains(WidgetState.disabled)) return t.disabledText;
          if (s.contains(WidgetState.selected)) return t.royal;
          return dark ? t.textSecondary : const Color(0xFFB4BFD1);
        }),
        overlayColor: overlay(t.royal),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((Set<WidgetState> s) {
          if (s.contains(WidgetState.disabled)) {
            return dark ? t.textSecondary : DmstColors.white;
          }
          return DmstColors.white;
        }),
        trackColor: WidgetStateProperty.resolveWith((Set<WidgetState> s) {
          if (s.contains(WidgetState.disabled)) {
            return t.border;
          }
          if (s.contains(WidgetState.selected)) return t.royal;
          return dark ? const Color(0xFF3A4768) : const Color(0xFFC9D2E1);
        }),
        trackOutlineColor:
            const WidgetStatePropertyAll<Color>(Colors.transparent),
        trackOutlineWidth: const WidgetStatePropertyAll<double>(0),
        thumbIcon: const WidgetStatePropertyAll<Icon?>(
          Icon(Icons.circle, size: 0, color: Colors.transparent),
        ),
        overlayColor: overlay(t.royal),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: t.surface,
        selectedColor: t.accentSoft,
        disabledColor: t.disabledFill,
        deleteIconColor: t.textSecondary,
        checkmarkColor: t.royal,
        labelStyle: DmstTypography.label.copyWith(color: t.textPrimary),
        secondaryLabelStyle: DmstTypography.label.copyWith(color: t.royal),
        side: BorderSide(color: t.border),
        shape: const RoundedRectangleBorder(borderRadius: DmstRadius.brPill),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        elevation: 0,
        pressElevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: t.surface,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: DmstRadius.brLg,
          side: BorderSide(color: t.border),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: t.surfaceRaised,
        surfaceTintColor: Colors.transparent,
        elevation: 12,
        shadowColor: shadowColor,
        shape: RoundedRectangleBorder(
          borderRadius: DmstRadius.brXl,
          side: dark ? BorderSide(color: t.border) : BorderSide.none,
        ),
        titleTextStyle: text.titleLarge,
        contentTextStyle: body.copyWith(color: t.textSecondary),
        actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: t.surfaceRaised,
        modalBackgroundColor: t.surfaceRaised,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        modalElevation: 0,
        showDragHandle: true,
        dragHandleColor: dark ? const Color(0xFF3A4768) : const Color(0xFFCBD3E1),
        dragHandleSize: const Size(40, 4),
        clipBehavior: Clip.antiAlias,
        shape: const RoundedRectangleBorder(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(DmstRadius.xl)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: dark ? t.surfaceRaised : DmstColors.navy,
        contentTextStyle: body.copyWith(
          color: dark ? t.textPrimary : DmstColors.white,
          fontWeight: FontWeight.w500,
        ),
        actionTextColor: dark ? t.royal : const Color(0xFF9DBBFF),
        closeIconColor: dark ? t.textSecondary : const Color(0xB3FFFFFF),
        elevation: 6,
        insetPadding: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(
          borderRadius: DmstRadius.brMd,
          side: dark ? BorderSide(color: t.border) : BorderSide.none,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 64,
        backgroundColor: t.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        indicatorColor: t.accentSoft,
        indicatorShape:
            const RoundedRectangleBorder(borderRadius: DmstRadius.brPill),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith((Set<WidgetState> s) =>
            IconThemeData(
              size: 22,
              color: s.contains(WidgetState.selected)
                  ? (dark ? t.textPrimary : t.navy)
                  : t.textSecondary,
            )),
        labelTextStyle: WidgetStateProperty.resolveWith((Set<WidgetState> s) =>
            DmstTypography.caption.copyWith(
              fontWeight: s.contains(WidgetState.selected)
                  ? FontWeight.w700
                  : FontWeight.w500,
              color: s.contains(WidgetState.selected)
                  ? (dark ? t.textPrimary : t.navy)
                  : t.textSecondary,
            )),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: t.sidebar,
        elevation: 0,
        minWidth: 76,
        minExtendedWidth: 264,
        useIndicator: true,
        indicatorColor: t.sidebarActive,
        indicatorShape:
            const RoundedRectangleBorder(borderRadius: DmstRadius.brSm),
        selectedIconTheme: IconThemeData(color: t.sidebarText, size: 22),
        unselectedIconTheme: IconThemeData(color: t.sidebarTextMuted, size: 22),
        selectedLabelTextStyle:
            DmstTypography.label.copyWith(color: t.sidebarText),
        unselectedLabelTextStyle:
            DmstTypography.label.copyWith(color: t.sidebarTextMuted),
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: t.sidebar,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        width: 264,
        shape: const RoundedRectangleBorder(),
      ),
      tooltipTheme: TooltipThemeData(
        waitDuration: const Duration(milliseconds: 400),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        textStyle: DmstTypography.caption.copyWith(
          color: dark ? DmstColors.navy : DmstColors.white,
        ),
        decoration: BoxDecoration(
          color: dark ? DmstColors.darkTextPrimary : DmstColors.navy,
          borderRadius: DmstRadius.brXs,
        ),
      ),
      dividerTheme: DividerThemeData(color: t.border, thickness: 1, space: 1),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: t.surfaceRaised,
        surfaceTintColor: Colors.transparent,
        elevation: 12,
        shadowColor: shadowColor,
        shape: const RoundedRectangleBorder(borderRadius: DmstRadius.brXl),
        headerBackgroundColor: dark ? t.surfaceRaised : t.navy,
        headerForegroundColor: dark ? t.textPrimary : DmstColors.onColor(t.navy),
        headerHeadlineStyle: DmstTypography.title1,
        headerHelpStyle: DmstTypography.label,
        weekdayStyle: DmstTypography.caption.copyWith(color: t.textSecondary),
        dayStyle: body,
        dayShape: const WidgetStatePropertyAll<OutlinedBorder>(
          RoundedRectangleBorder(borderRadius: DmstRadius.brSm),
        ),
        dayForegroundColor: WidgetStateProperty.resolveWith((Set<WidgetState> s) {
          if (s.contains(WidgetState.selected)) return onRoyal;
          if (s.contains(WidgetState.disabled)) return t.disabledText;
          return t.textPrimary;
        }),
        dayBackgroundColor: WidgetStateProperty.resolveWith(
          (Set<WidgetState> s) =>
              s.contains(WidgetState.selected) ? t.royal : null,
        ),
        todayForegroundColor: WidgetStateProperty.resolveWith(
          (Set<WidgetState> s) =>
              s.contains(WidgetState.selected) ? onRoyal : t.royal,
        ),
        todayBackgroundColor: WidgetStateProperty.resolveWith(
          (Set<WidgetState> s) =>
              s.contains(WidgetState.selected) ? t.royal : Colors.transparent,
        ),
        todayBorder: BorderSide(color: t.royal),
        yearStyle: body,
        yearForegroundColor: WidgetStateProperty.resolveWith(
          (Set<WidgetState> s) =>
              s.contains(WidgetState.selected) ? onRoyal : t.textPrimary,
        ),
        yearBackgroundColor: WidgetStateProperty.resolveWith(
          (Set<WidgetState> s) =>
              s.contains(WidgetState.selected) ? t.royal : null,
        ),
        dividerColor: t.border,
        cancelButtonStyle: textBtn,
        confirmButtonStyle: textBtn,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: t.royal,
        linearTrackColor: dark ? t.border : const Color(0xFFE1E8F5),
        circularTrackColor: Colors.transparent,
        linearMinHeight: 6,
        borderRadius: DmstRadius.brPill,
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: dark ? t.textPrimary : t.navy,
        unselectedLabelColor: t.textSecondary,
        labelStyle: DmstTypography.label.copyWith(fontSize: 14),
        unselectedLabelStyle: DmstTypography.label
            .copyWith(fontSize: 14, fontWeight: FontWeight.w500),
        indicatorColor: t.royal,
        indicatorSize: TabBarIndicatorSize.label,
        indicator: UnderlineTabIndicator(
          borderSide: BorderSide(color: t.royal, width: 2.5),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
        ),
        dividerColor: t.border,
        dividerHeight: 1,
        overlayColor: overlay(t.royal),
        tabAlignment: TabAlignment.start,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: t.surfaceRaised,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shadowColor: shadowColor,
        shape: raisedShape,
        textStyle: body,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (Set<WidgetState> s) => body.copyWith(
            color: s.contains(WidgetState.disabled)
                ? t.disabledText
                : t.textPrimary,
          ),
        ),
        menuPadding: const EdgeInsets.symmetric(vertical: 6),
      ),
      menuTheme: MenuThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll<Color>(t.surfaceRaised),
          surfaceTintColor:
              const WidgetStatePropertyAll<Color>(Colors.transparent),
          elevation: const WidgetStatePropertyAll<double>(8),
          shadowColor: WidgetStatePropertyAll<Color>(shadowColor),
          shape: WidgetStatePropertyAll<OutlinedBorder>(raisedShape),
          padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(
            EdgeInsets.symmetric(vertical: 6),
          ),
        ),
      ),
      scrollbarTheme: ScrollbarThemeData(
        radius: const Radius.circular(DmstRadius.pill),
        thickness: const WidgetStatePropertyAll<double>(8),
        crossAxisMargin: 2,
        mainAxisMargin: 2,
        thumbColor: WidgetStateProperty.resolveWith((Set<WidgetState> s) {
          final double a = s.contains(WidgetState.dragged)
              ? 0.55
              : (s.contains(WidgetState.hovered) ? 0.42 : 0.28);
          return t.textSecondary.withValues(alpha: a);
        }),
        trackColor: const WidgetStatePropertyAll<Color>(Colors.transparent),
        trackBorderColor:
            const WidgetStatePropertyAll<Color>(Colors.transparent),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: t.textSecondary,
        textColor: t.textPrimary,
        titleTextStyle: DmstTypography.title3.copyWith(color: t.textPrimary),
        subtitleTextStyle:
            DmstTypography.caption.copyWith(color: t.textSecondary),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        minVerticalPadding: 12,
        shape: const RoundedRectangleBorder(borderRadius: DmstRadius.brMd),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: const WidgetStatePropertyAll<OutlinedBorder>(
            RoundedRectangleBorder(borderRadius: DmstRadius.brSm),
          ),
          side: WidgetStatePropertyAll<BorderSide>(BorderSide(color: t.border)),
          backgroundColor: WidgetStateProperty.resolveWith(
            (Set<WidgetState> s) =>
                s.contains(WidgetState.selected) ? t.accentSoft : t.surface,
          ),
          foregroundColor: WidgetStatePropertyAll<Color>(t.textPrimary),
          textStyle:
              const WidgetStatePropertyAll<TextStyle>(DmstTypography.label),
        ),
      ),
      badgeTheme: BadgeThemeData(
        backgroundColor: t.danger,
        textColor: DmstColors.onColor(t.danger),
        textStyle: DmstTypography.caption.copyWith(fontWeight: FontWeight.w700),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(),
    );
  }
}
