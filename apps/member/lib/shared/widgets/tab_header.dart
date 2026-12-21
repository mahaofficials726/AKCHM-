import 'package:flutter/material.dart';

import '../brand.dart';
import '../i18n.dart';

/// Maroon title band at the top of a tab, under the status bar.
class TabHeader extends StatelessWidget {
  /// Creates the header.
  const TabHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
  });

  /// Title.
  final String title;

  /// Line under the title.
  final String? subtitle;

  /// Widget before the title (e.g. a back button).
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        leading == null ? 20 : 4,
        MediaQuery.paddingOf(context).top + 14,
        20,
        18,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Brand.primaryBright, Brand.primary],
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(22)),
        border: Border(bottom: BorderSide(color: Brand.accent, width: 2)),
      ),
      child: Row(
        children: <Widget>[
          ?leading,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  t(context, title),
                  style: const TextStyle(
                    fontFamilyFallback: Brand.serifFallback,
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    t(context, subtitle!),
                    style: TextStyle(
                      fontSize: 14.5,
                      color: Brand.onDeepHighlight,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A sub-page scaffold: maroon header with a back button, cream body.
class SubPage extends StatelessWidget {
  /// Creates the page.
  const SubPage({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
  });

  /// Title.
  final String title;

  /// Line under the title.
  final String? subtitle;

  /// Content (scrolls itself if needed).
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Brand.background,
      body: Column(
        children: <Widget>[
          TabHeader(
            title: title,
            subtitle: subtitle,
            leading: IconButton(
              tooltip: t(context, 'Back'),
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}
