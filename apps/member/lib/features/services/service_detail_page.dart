import 'package:dmst_core/dmst_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/api.dart';
import '../../shared/brand.dart';
import '../../shared/i18n.dart';
import '../../shared/widgets/brand_button.dart';
import '../profile/support_page.dart';
import 'services_tab.dart';

/// Everything the admin wrote about one service (`/public/services/:slug`).
class ServiceDetail {
  const ServiceDetail({
    this.description = '',
    this.benefits = const <String>[],
    this.eligibility = const <String>[],
    this.documents = const <String>[],
    this.instructions,
    this.contactName,
    this.contactPhone,
    this.contactEmail,
    this.faqs = const <(String, String)>[],
  });

  factory ServiceDetail.fromJson(Map<String, dynamic> j) {
    List<String> strings(String k) =>
        (j[k] is List ? j[k] as List<dynamic> : const <dynamic>[])
            .map((dynamic e) => '$e')
            .where((String s) => s.trim().isNotEmpty)
            .toList();
    final Map<String, dynamic> contact =
        Json.map(j, 'contact') ?? <String, dynamic>{};
    return ServiceDetail(
      description: Json.stringOrNull(j, 'description') ?? '',
      benefits: strings('benefits'),
      eligibility: strings('eligibility'),
      documents: strings('documents'),
      instructions: Json.stringOrNull(j, 'instructions'),
      contactName: Json.stringOrNull(contact, 'name'),
      contactPhone: Json.stringOrNull(contact, 'phone'),
      contactEmail: Json.stringOrNull(contact, 'email'),
      faqs: Json.list(
        j,
        'faqs',
        (Map<String, dynamic> f) =>
            (Json.string(f, 'question'), Json.string(f, 'answer')),
      ),
    );
  }

  final String description;
  final List<String> benefits;
  final List<String> eligibility;
  final List<String> documents;
  final String? instructions;
  final String? contactName;
  final String? contactPhone;
  final String? contactEmail;
  final List<(String, String)> faqs;
}

final FutureProviderFamily<ServiceDetail, String> serviceDetailProvider =
    FutureProvider.family<ServiceDetail, String>((Ref ref, String slug) async {
      return ServiceDetail.fromJson(
        await ref
            .read(apiClientProvider)
            .getMap('/public/services/$slug', auth: false),
      );
    });

/// Full page for one service: image, description, benefits, eligibility,
/// documents, how to apply, contact, FAQs and an "Ask for Help" button.
class ServiceDetailPage extends ConsumerWidget {
  const ServiceDetailPage({super.key, required this.service});

  final CommunityService service;

  List<Widget> _textPictureText(String description) {
    final (String first, String rest) = splitDescription(description);
    const TextStyle style = TextStyle(
      fontSize: 15.5,
      height: 1.6,
      color: Brand.ink,
    );
    return <Widget>[
      if (first.isNotEmpty) Text(first, style: style),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 18),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE9C27A), width: 1.2),
            boxShadow: const <BoxShadow>[
              BoxShadow(
                color: Color(0x267E030D),
                blurRadius: 14,
                offset: Offset(0, 5),
              ),
            ],
          ),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: _Hero(service: service),
          ),
        ),
      ),
      if (rest.isNotEmpty) Text(rest, style: style),
    ];
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<ServiceDetail>? detail = service.slug.isEmpty
        ? null
        : ref.watch(serviceDetailProvider(service.slug));
    final ServiceDetail d =
        detail?.valueOrNull ?? ServiceDetail(description: service.description);
    return Scaffold(
      backgroundColor: Brand.cream,
      body: CustomScrollView(
        slivers: <Widget>[
          SliverAppBar(
            pinned: true,
            backgroundColor: Brand.maroon,
            foregroundColor: Colors.white,
            title: Text(
              t(context, 'Our Services'),
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            shape: const Border(
              bottom: BorderSide(color: Brand.gold, width: 2),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (service.category != null)
                    Text(
                      service.category!.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 12.5,
                        letterSpacing: 1.4,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFB07A10),
                      ),
                    ),
                  Text(
                    service.title,
                    style: const TextStyle(
                      fontFamilyFallback: Brand.serifFallback,
                      fontSize: 28,
                      height: 1.2,
                      fontWeight: FontWeight.w800,
                      color: Brand.maroon,
                    ),
                  ),
                  Container(
                    width: 56,
                    height: 2.5,
                    margin: const EdgeInsets.only(top: 8, bottom: 14),
                    color: Brand.gold,
                  ),
                  if (detail?.isLoading ?? false)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: LinearProgressIndicator(
                        color: Brand.maroon,
                        backgroundColor: Brand.creamSelected,
                      ),
                    ),
                  // Description, then the picture, then the rest of it.
                  ..._textPictureText(
                    d.description.isEmpty ? service.description : d.description,
                  ),
                  if (d.benefits.isNotEmpty)
                    _Section(title: 'Benefits', child: _Bullets(d.benefits)),
                  if (d.eligibility.isNotEmpty)
                    _Section(
                      title: 'Who can apply',
                      child: _Bullets(d.eligibility),
                    ),
                  if (d.documents.isNotEmpty)
                    _Section(
                      title: 'Documents needed',
                      child: _Bullets(d.documents),
                    ),
                  if ((d.instructions ?? '').trim().isNotEmpty)
                    _Section(
                      title: 'How to apply',
                      child: Text(
                        d.instructions!,
                        style: const TextStyle(
                          fontSize: 15,
                          height: 1.5,
                          color: Brand.ink,
                        ),
                      ),
                    ),
                  if (d.contactName != null ||
                      d.contactPhone != null ||
                      d.contactEmail != null)
                    _Section(
                      title: 'Contact',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          if (d.contactName != null)
                            _ContactRow(
                              Icons.person_outline_rounded,
                              d.contactName!,
                            ),
                          if (d.contactPhone != null)
                            _ContactRow(Icons.phone_outlined, d.contactPhone!),
                          if (d.contactEmail != null)
                            _ContactRow(
                              Icons.mail_outline_rounded,
                              d.contactEmail!,
                            ),
                        ],
                      ),
                    ),
                  if (d.faqs.isNotEmpty)
                    _Section(
                      title: 'Questions',
                      child: Column(
                        children: <Widget>[
                          for (final (String q, String a) in d.faqs)
                            Theme(
                              data: Theme.of(
                                context,
                              ).copyWith(dividerColor: Colors.transparent),
                              child: ExpansionTile(
                                tilePadding: EdgeInsets.zero,
                                childrenPadding: const EdgeInsets.only(
                                  bottom: 10,
                                ),
                                iconColor: Brand.maroon,
                                collapsedIconColor: Brand.maroon,
                                expandedAlignment: Alignment.centerLeft,
                                title: Text(
                                  q,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: Brand.ink,
                                  ),
                                ),
                                children: <Widget>[
                                  Text(
                                    a,
                                    style: const TextStyle(
                                      fontSize: 14.5,
                                      height: 1.5,
                                      color: Brand.inkMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: BrandButton(
            label: 'Ask for Help',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    SupportPage(subject: 'Service enquiry: ${service.title}'),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Splits a description for the "text, picture, text" layout: at the
/// paragraph break nearest the middle, else at the sentence break nearest the
/// middle. A single sentence stays whole, above the picture.
(String, String) splitDescription(String text) {
  final String all = text.trim();
  List<String> parts = all
      .split(RegExp(r'\n\s*\n'))
      .map((String p) => p.trim())
      .where((String p) => p.isNotEmpty)
      .toList();
  String joiner = '\n\n';
  if (parts.length < 2) {
    parts = all
        .split(RegExp(r'(?<=[.!?।])\s+'))
        .where((String p) => p.isNotEmpty)
        .toList();
    joiner = ' ';
  }
  if (parts.length < 2) return (all, '');
  int cut = 1;
  double best = double.infinity;
  int run = 0;
  for (int i = 0; i < parts.length - 1; i++) {
    run += parts[i].length;
    final double diff = (all.length / 2 - run).abs();
    if (diff < best) {
      best = diff;
      cut = i + 1;
    }
  }
  return (parts.take(cut).join(joiner), parts.skip(cut).join(joiner));
}

/// The admin image, or a maroon panel with the Vidhana Soudha artwork and
/// the service icon.
class _Hero extends StatelessWidget {
  const _Hero({required this.service});
  final CommunityService service;

  @override
  Widget build(BuildContext context) {
    final Widget artwork = DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Brand.maroonBright, Brand.maroonDeep],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          const Align(
            alignment: Alignment.bottomCenter,
            child: Opacity(
              opacity: 0.55,
              child: Image(
                image: Brand.footer,
                fit: BoxFit.fitWidth,
                width: double.infinity,
              ),
            ),
          ),
          Center(
            child: Container(
              width: 92,
              height: 92,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0x33F1AF35),
                border: Border.all(color: Brand.gold, width: 2),
              ),
              child: Icon(service.icon, size: 48, color: Brand.gold),
            ),
          ),
        ],
      ),
    );
    if (service.imageUrl == null) return artwork;
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        Image.network(
          service.imageUrl!,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => artwork,
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.center,
              colors: <Color>[Color(0x994C0301), Color(0x004C0301)],
            ),
          ),
        ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 22),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Divider(color: Color(0xFFE8CFA5), height: 1),
        const SizedBox(height: 16),
        Text(
          t(context, title),
          style: const TextStyle(
            fontFamilyFallback: Brand.serifFallback,
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: Brand.maroon,
          ),
        ),
        const SizedBox(height: 8),
        child,
      ],
    ),
  );
}

class _Bullets extends StatelessWidget {
  const _Bullets(this.items);
  final List<String> items;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      for (final String item in items)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.only(top: 8, right: 10),
                child: Icon(Icons.circle, size: 7, color: Brand.gold),
              ),
              Expanded(
                child: Text(
                  item,
                  style: const TextStyle(
                    fontSize: 15,
                    height: 1.5,
                    color: Brand.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
    ],
  );
}

class _ContactRow extends StatelessWidget {
  const _ContactRow(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      children: <Widget>[
        Icon(icon, size: 20, color: Brand.maroon),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 15, color: Brand.ink),
          ),
        ),
      ],
    ),
  );
}
