import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers.dart';

/// Published branding from `GET /public/bootstrap`.
class Branding {
  /// Creates branding.
  const Branding({
    this.appName = 'DMST',
    this.organizationName = '',
    this.logoUrl,
    this.logoOnDarkUrl,
    this.brand,
  });

  /// Parses the `branding` object of the bootstrap payload.
  factory Branding.fromJson(Map<String, dynamic> j) {
    final String? logo =
        Json.stringOrNull(j, 'logoUrl') ?? Json.stringOrNull(j, 'logoLightUrl');
    return Branding(
      appName: Json.string(j, 'appName', 'DMST'),
      organizationName: Json.string(j, 'organizationName'),
      logoUrl: logo,
      logoOnDarkUrl: Json.stringOrNull(j, 'logoDarkUrl') ?? logo,
      brand: DmstBrand.fromHex(
        primary: Json.stringOrNull(j, 'primaryColor'),
        secondary: Json.stringOrNull(j, 'secondaryColor'),
        accent: Json.stringOrNull(j, 'accentColor'),
      ),
    );
  }

  /// Product name shown in the sidebar and on the sign-in screen.
  final String appName;

  /// Organization name.
  final String organizationName;

  /// Logo for light surfaces.
  final String? logoUrl;

  /// Logo for the navy sidebar.
  final String? logoOnDarkUrl;

  /// Colour overrides for `DmstTheme`.
  final DmstBrand? brand;
}

/// Branding for the theme, the sign-in screen and the sidebar. Falls back to
/// the defaults when nothing is published or the server is unreachable.
final FutureProvider<Branding> brandingProvider = FutureProvider<Branding>((
  Ref ref,
) async {
  try {
    final Map<String, dynamic> boot = await ref
        .watch(apiClientProvider)
        .getMap('/public/bootstrap', auth: false);
    final Map<String, dynamic>? b = Json.map(boot, 'branding');
    return b == null ? const Branding() : Branding.fromJson(b);
  } on ApiException {
    return const Branding();
  }
});

/// The logo tile of the design system: a navy rounded square with the
/// published logo, or the white "users" outline icon when there is none.
class BrandLogoTile extends ConsumerWidget {
  /// Creates the tile. The reference sign-in screen uses 72 px (radius 18).
  const BrandLogoTile({super.key, this.size = 72, this.onSidebar = false});

  /// Side length.
  final double size;

  /// True on the navy sidebar: the tile uses the sidebar's active tint so it
  /// stays visible.
  final bool onSidebar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DmstTokens t = context.dmst;
    final Branding? b = ref.watch(brandingProvider).valueOrNull;
    final String? url = onSidebar ? b?.logoOnDarkUrl : b?.logoUrl;
    final Color fill = onSidebar
        ? t.sidebarActive
        : (t.isDark ? t.surfaceRaised : t.navy);
    final Widget icon = Icon(
      LucideIcons.users,
      size: size * 0.46,
      color: onSidebar
          ? t.sidebarText
          : (t.isDark ? t.textPrimary : DmstColors.onColor(t.navy)),
    );
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(size * 0.25),
      ),
      child: url == null
          ? icon
          : Image.network(
              url,
              width: size,
              height: size,
              fit: BoxFit.contain,
              semanticLabel: b?.appName,
              errorBuilder:
                  (BuildContext context, Object error, StackTrace? stack) =>
                      icon,
            ),
    );
  }
}
