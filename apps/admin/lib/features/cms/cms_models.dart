import 'package:dmst_core/dmst_core.dart';

/// Deep copy of a decoded JSON value (maps and lists become growable).
Object? cmsCloneJson(Object? v) {
  if (v is Map) {
    return <String, dynamic>{
      for (final MapEntry<dynamic, dynamic> e in v.entries)
        e.key.toString(): cmsCloneJson(e.value),
    };
  }
  if (v is List) return <dynamic>[for (final Object? e in v) cmsCloneJson(e)];
  return v;
}

/// Canonical text of a JSON value (object keys sorted) for comparing two
/// documents regardless of key order.
String cmsCanonicalJson(Object? v) {
  if (v is Map) {
    final List<String> keys = v.keys.map((dynamic k) => k.toString()).toList()
      ..sort();
    return '{${keys.map((String k) => '"$k":${cmsCanonicalJson(v[k])}').join(',')}}';
  }
  if (v is List) return '[${v.map(cmsCanonicalJson).join(',')}]';
  if (v is String) return '"${v.replaceAll('"', r'\"')}"';
  return '$v';
}

/// `My page title` → `my-page-title`, the slug form the API accepts.
String cmsSlugify(String text) => text
    .toLowerCase()
    .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
    .replaceAll(RegExp(r'^-+|-+$'), '');

/// One row of `GET /admin/cms/documents`.
class CmsDocumentSummary {
  /// Creates a summary.
  const CmsDocumentSummary({
    required this.key,
    required this.publishedVersion,
    required this.hasUnpublishedChanges,
    this.publishedAt,
    this.updatedAt,
  });

  /// Parses the API row.
  factory CmsDocumentSummary.fromJson(Map<String, dynamic> j) =>
      CmsDocumentSummary(
        key: Json.string(j, 'key'),
        publishedVersion: Json.integer(j, 'publishedVersion'),
        hasUnpublishedChanges: Json.boolean(j, 'hasUnpublishedChanges'),
        publishedAt: Json.date(j, 'publishedAt'),
        updatedAt: Json.date(j, 'updatedAt'),
      );

  /// `organization`, `branding`, `home` or `footer`.
  final String key;

  /// 0 until the first publish.
  final int publishedVersion;

  /// The saved draft differs from what members see.
  final bool hasUnpublishedChanges;

  /// Last publish.
  final DateTime? publishedAt;

  /// Last draft save.
  final DateTime? updatedAt;
}

/// `GET /admin/cms/documents/:key`.
class CmsDocument {
  /// Creates a document.
  const CmsDocument({
    required this.key,
    required this.draft,
    required this.preview,
    required this.publishedVersion,
    required this.hasUnpublishedChanges,
    this.published,
    this.publishedAt,
    this.updatedAt,
  });

  /// Parses the API object.
  factory CmsDocument.fromJson(Map<String, dynamic> j) => CmsDocument(
    key: Json.string(j, 'key'),
    draft: Json.map(j, 'draft') ?? <String, dynamic>{},
    preview: Json.map(j, 'preview') ?? <String, dynamic>{},
    published: Json.map(j, 'published'),
    publishedVersion: Json.integer(j, 'publishedVersion'),
    hasUnpublishedChanges: Json.boolean(j, 'hasUnpublishedChanges'),
    publishedAt: Json.date(j, 'publishedAt'),
    updatedAt: Json.date(j, 'updatedAt'),
  );

  /// Document key.
  final String key;

  /// The saved draft.
  final Map<String, dynamic> draft;

  /// The draft with an image URL next to every image id.
  final Map<String, dynamic> preview;

  /// What members see; null before the first publish.
  final Map<String, dynamic>? published;

  /// 0 until the first publish.
  final int publishedVersion;

  /// The saved draft differs from the published document.
  final bool hasUnpublishedChanges;

  /// Last publish.
  final DateTime? publishedAt;

  /// Last draft save.
  final DateTime? updatedAt;
}

/// One published version of a document.
class CmsRevision {
  /// Creates a revision.
  const CmsRevision({
    required this.id,
    required this.version,
    required this.data,
    this.publishedAt,
    this.publishedBy,
  });

  /// Parses the API row.
  factory CmsRevision.fromJson(Map<String, dynamic> j) => CmsRevision(
    id: Json.string(j, 'id'),
    version: Json.integer(j, 'version'),
    data: Json.map(j, 'data') ?? <String, dynamic>{},
    publishedAt: Json.date(j, 'publishedAt'),
    publishedBy: Json.stringOrNull(j, 'publishedBy'),
  );

  /// Revision id.
  final String id;

  /// Version number.
  final int version;

  /// The document as published.
  final Map<String, dynamic> data;

  /// When it was published.
  final DateTime? publishedAt;

  /// Administrator who published it (null for the seed).
  final String? publishedBy;
}

/// A CMS page.
class CmsPage {
  /// Creates a page.
  const CmsPage({
    required this.id,
    required this.slug,
    required this.title,
    required this.draftBody,
    required this.status,
    this.summary,
    this.publishedBody,
    this.publishedTitle,
    this.publishedAt,
    this.updatedAt,
  });

  /// Parses the API object.
  factory CmsPage.fromJson(Map<String, dynamic> j) => CmsPage(
    id: Json.string(j, 'id'),
    slug: Json.string(j, 'slug'),
    title: Json.string(j, 'title'),
    summary: Json.stringOrNull(j, 'summary'),
    draftBody: Json.string(j, 'draftBody'),
    publishedBody: j['publishedBody'] as String?,
    publishedTitle: Json.stringOrNull(j, 'publishedTitle'),
    status: Json.string(j, 'status', 'DRAFT'),
    publishedAt: Json.date(j, 'publishedAt'),
    updatedAt: Json.date(j, 'updatedAt'),
  );

  /// Page id.
  final String id;

  /// URL name.
  final String slug;

  /// Draft title.
  final String title;

  /// One-line summary.
  final String? summary;

  /// Draft Markdown.
  final String draftBody;

  /// Published Markdown (kept when unpublished).
  final String? publishedBody;

  /// Title at the last publish.
  final String? publishedTitle;

  /// `DRAFT`, `PUBLISHED` or `ARCHIVED`.
  final String status;

  /// Last publish.
  final DateTime? publishedAt;

  /// Last change.
  final DateTime? updatedAt;

  /// Members can read it.
  bool get isPublished => status == 'PUBLISHED';

  /// Published, with a saved draft that differs from what members see.
  bool get hasUnpublishedChanges =>
      isPublished && (draftBody != publishedBody || title != publishedTitle);
}

/// An announcement.
class Announcement {
  /// Creates an announcement.
  const Announcement({
    required this.id,
    required this.title,
    required this.body,
    required this.pinned,
    required this.status,
    this.imageId,
    this.imageUrl,
    this.publishedAt,
    this.expiresAt,
    this.createdAt,
    this.updatedAt,
  });

  /// Parses the API row.
  factory Announcement.fromJson(Map<String, dynamic> j) => Announcement(
    id: Json.string(j, 'id'),
    title: Json.string(j, 'title'),
    body: Json.string(j, 'body'),
    pinned: Json.boolean(j, 'pinned'),
    status: Json.string(j, 'status', 'DRAFT'),
    imageId: Json.stringOrNull(j, 'imageId'),
    imageUrl: Json.stringOrNull(j, 'imageUrl'),
    publishedAt: Json.date(j, 'publishedAt'),
    expiresAt: Json.date(j, 'expiresAt'),
    createdAt: Json.date(j, 'createdAt'),
    updatedAt: Json.date(j, 'updatedAt'),
  );

  /// Id.
  final String id;

  /// Headline.
  final String title;

  /// Markdown text.
  final String body;

  /// Shown first in the app.
  final bool pinned;

  /// `DRAFT`, `PUBLISHED` or `ARCHIVED`.
  final String status;

  /// Upload id of the picture.
  final String? imageId;

  /// URL of the picture.
  final String? imageUrl;

  /// First publish.
  final DateTime? publishedAt;

  /// Members stop seeing it after this moment.
  final DateTime? expiresAt;

  /// Created.
  final DateTime? createdAt;

  /// Last change.
  final DateTime? updatedAt;

  /// What members experience at [now]: `DRAFT`, `PUBLISHED`, `EXPIRED` or
  /// `ARCHIVED`. A published announcement past its end date is expired.
  String stateAt(DateTime now) =>
      status == 'PUBLISHED' && expiresAt != null && !expiresAt!.isAfter(now)
      ? 'EXPIRED'
      : status;
}

/// A service category.
class ServiceCategory {
  /// Creates a category.
  const ServiceCategory({
    required this.id,
    required this.name,
    required this.slug,
    required this.sortOrder,
    required this.isActive,
    this.icon,
    this.serviceCount = 0,
  });

  /// Parses the API row.
  factory ServiceCategory.fromJson(Map<String, dynamic> j) => ServiceCategory(
    id: Json.string(j, 'id'),
    name: Json.string(j, 'name'),
    slug: Json.string(j, 'slug'),
    icon: Json.stringOrNull(j, 'icon'),
    sortOrder: Json.integer(j, 'sortOrder'),
    isActive: Json.boolean(j, 'isActive', true),
    serviceCount: Json.integer(j, 'serviceCount'),
  );

  /// Id.
  final String id;

  /// Name.
  final String name;

  /// URL name.
  final String slug;

  /// Icon name used by the member app.
  final String? icon;

  /// Position.
  final int sortOrder;

  /// Shown in the app.
  final bool isActive;

  /// Services in it.
  final int serviceCount;

  /// Request body for `PUT`, with overrides.
  Map<String, dynamic> toBody({int? sortOrder, bool? isActive}) =>
      <String, dynamic>{
        'name': name,
        'slug': slug,
        'icon': icon,
        'sortOrder': sortOrder ?? this.sortOrder,
        'isActive': isActive ?? this.isActive,
      };
}

/// A row of `GET /admin/cms/services`.
class ServiceRow {
  /// Creates a row.
  const ServiceRow({
    required this.id,
    required this.slug,
    required this.title,
    required this.status,
    required this.isFeatured,
    required this.sortOrder,
    required this.faqCount,
    this.category,
    this.categoryId,
    this.updatedAt,
  });

  /// Parses the API row.
  factory ServiceRow.fromJson(Map<String, dynamic> j) => ServiceRow(
    id: Json.string(j, 'id'),
    slug: Json.string(j, 'slug'),
    title: Json.string(j, 'title'),
    status: Json.string(j, 'status', 'DRAFT'),
    isFeatured: Json.boolean(j, 'isFeatured'),
    sortOrder: Json.integer(j, 'sortOrder'),
    faqCount: Json.integer(j, 'faqCount'),
    category: Json.stringOrNull(j, 'category'),
    categoryId: Json.stringOrNull(j, 'categoryId'),
    updatedAt: Json.date(j, 'updatedAt'),
  );

  /// Id.
  final String id;

  /// URL name.
  final String slug;

  /// Title.
  final String title;

  /// `DRAFT`, `PUBLISHED` or `ARCHIVED`.
  final String status;

  /// Featured on the home screen.
  final bool isFeatured;

  /// Position.
  final int sortOrder;

  /// Number of questions and answers.
  final int faqCount;

  /// Category name.
  final String? category;

  /// Category id.
  final String? categoryId;

  /// Last change.
  final DateTime? updatedAt;
}

/// Full service record (`GET /admin/cms/services/:id`), kept as the raw
/// object because the editor round-trips every field.
class ServiceDetail {
  /// Creates a detail.
  const ServiceDetail(this.json);

  /// Parses the API object.
  factory ServiceDetail.fromJson(Map<String, dynamic> j) => ServiceDetail(j);

  /// Raw record.
  final Map<String, dynamic> json;

  /// Id.
  String get id => Json.string(json, 'id');

  /// Title.
  String get title => Json.string(json, 'title');

  /// `DRAFT`, `PUBLISHED` or `ARCHIVED`.
  String get status => Json.string(json, 'status', 'DRAFT');

  /// Last publish.
  DateTime? get publishedAt => Json.date(json, 'publishedAt');

  /// Last change.
  DateTime? get updatedAt => Json.date(json, 'updatedAt');
}

/// One version of a policy.
class PolicyVersion {
  /// Creates a version.
  const PolicyVersion({
    required this.id,
    required this.version,
    required this.title,
    required this.content,
    required this.status,
    this.changeSummary,
    this.effectiveDate,
    this.publishedAt,
    this.updatedAt,
    this.acknowledgements = 0,
  });

  /// Parses the API object.
  factory PolicyVersion.fromJson(Map<String, dynamic> j) => PolicyVersion(
    id: Json.string(j, 'id'),
    version: Json.integer(j, 'version'),
    title: Json.string(j, 'title'),
    content: Json.string(j, 'content'),
    status: Json.string(j, 'status', 'DRAFT'),
    changeSummary: Json.stringOrNull(j, 'changeSummary'),
    effectiveDate: Json.date(j, 'effectiveDate'),
    publishedAt: Json.date(j, 'publishedAt'),
    updatedAt: Json.date(j, 'updatedAt'),
    acknowledgements: Json.integer(j, 'acknowledgements'),
  );

  /// Id.
  final String id;

  /// Version number.
  final int version;

  /// Title of this version.
  final String title;

  /// Markdown text.
  final String content;

  /// `DRAFT`, `PUBLISHED` or `ARCHIVED` (replaced by a newer version).
  final String status;

  /// What changed.
  final String? changeSummary;

  /// From when it applies.
  final DateTime? effectiveDate;

  /// When it was published.
  final DateTime? publishedAt;

  /// Last change.
  final DateTime? updatedAt;

  /// Members who accepted this version.
  final int acknowledgements;

  /// Still editable.
  bool get isDraft => status == 'DRAFT';
}

/// A policy with its settings; [versions] is filled by the detail endpoint.
class Policy {
  /// Creates a policy.
  const Policy({
    required this.id,
    required this.slug,
    required this.title,
    required this.status,
    required this.requiresAcknowledgement,
    required this.reacknowledgeOnNewVersion,
    required this.showInFooter,
    required this.sortOrder,
    this.currentVersionId,
    this.currentVersionNumber,
    this.currentEffectiveDate,
    this.hasDraft = false,
    this.versionCount = 0,
    this.acknowledgements = 0,
    this.updatedAt,
    this.versions = const <PolicyVersion>[],
  });

  /// Parses a list row or the detail object.
  factory Policy.fromJson(Map<String, dynamic> j) {
    final List<PolicyVersion> versions = Json.list(
      j,
      'versions',
      PolicyVersion.fromJson,
    );
    final Map<String, dynamic>? cur = Json.map(j, 'currentVersion');
    final String? curId =
        Json.stringOrNull(j, 'currentVersionId') ??
        (cur == null ? null : Json.stringOrNull(cur, 'id'));
    PolicyVersion? current;
    for (final PolicyVersion v in versions) {
      if (v.id == curId) current = v;
    }
    return Policy(
      id: Json.string(j, 'id'),
      slug: Json.string(j, 'slug'),
      title: Json.string(j, 'title'),
      status: Json.string(j, 'status', 'DRAFT'),
      requiresAcknowledgement: Json.boolean(j, 'requiresAcknowledgement'),
      reacknowledgeOnNewVersion: Json.boolean(
        j,
        'reacknowledgeOnNewVersion',
        true,
      ),
      showInFooter: Json.boolean(j, 'showInFooter', true),
      sortOrder: Json.integer(j, 'sortOrder'),
      currentVersionId: curId,
      currentVersionNumber:
          current?.version ??
          (cur == null ? null : Json.intOrNull(cur, 'version')),
      currentEffectiveDate:
          current?.effectiveDate ??
          (cur == null ? null : Json.date(cur, 'effectiveDate')),
      hasDraft: j.containsKey('hasDraft')
          ? Json.boolean(j, 'hasDraft')
          : versions.any((PolicyVersion v) => v.isDraft),
      versionCount: Json.intOrNull(j, 'versionCount') ?? versions.length,
      acknowledgements:
          Json.intOrNull(j, 'acknowledgements') ??
          (current?.acknowledgements ?? 0),
      updatedAt: Json.date(j, 'updatedAt'),
      versions: versions,
    );
  }

  /// Id.
  final String id;

  /// URL name.
  final String slug;

  /// Title.
  final String title;

  /// `DRAFT`, `PUBLISHED` or `ARCHIVED`.
  final String status;

  /// Members must accept it.
  final bool requiresAcknowledgement;

  /// Members must accept each new version again.
  final bool reacknowledgeOnNewVersion;

  /// Linked from the app footer.
  final bool showInFooter;

  /// Position.
  final int sortOrder;

  /// Id of the version members see.
  final String? currentVersionId;

  /// Number of the version members see.
  final int? currentVersionNumber;

  /// Effective date of the version members see.
  final DateTime? currentEffectiveDate;

  /// A draft version is waiting.
  final bool hasDraft;

  /// Number of versions.
  final int versionCount;

  /// Acceptances of the current version.
  final int acknowledgements;

  /// Last change.
  final DateTime? updatedAt;

  /// Versions, newest first (detail only).
  final List<PolicyVersion> versions;

  /// The editable draft version, if any.
  PolicyVersion? get draft {
    for (final PolicyVersion v in versions) {
      if (v.isDraft) return v;
    }
    return null;
  }

  /// The version members see, if any.
  PolicyVersion? get current {
    for (final PolicyVersion v in versions) {
      if (v.id == currentVersionId) return v;
    }
    return null;
  }

  /// What publishing a new version means for members.
  String get publishConsequence {
    if (!requiresAcknowledgement) {
      return 'Members see the new text immediately. They are not asked to accept this policy.';
    }
    if (reacknowledgeOnNewVersion) {
      return 'Every member, including those who accepted an earlier version, must accept the new version the next time they open the app.';
    }
    return 'Members who accepted an earlier version are not asked again. Members who have not accepted yet accept the new version.';
  }
}

/// One acceptance of a policy version.
class PolicyAcknowledgement {
  /// Creates a row.
  const PolicyAcknowledgement({
    required this.id,
    required this.accountName,
    required this.mobileLast4,
    required this.version,
    this.acknowledgedAt,
    this.ip,
  });

  /// Parses the API row.
  factory PolicyAcknowledgement.fromJson(Map<String, dynamic> j) =>
      PolicyAcknowledgement(
        id: Json.string(j, 'id'),
        accountName: Json.string(j, 'accountName'),
        mobileLast4: Json.string(j, 'mobileLast4'),
        version: Json.integer(j, 'version'),
        acknowledgedAt: Json.date(j, 'acknowledgedAt'),
        ip: Json.stringOrNull(j, 'ip'),
      );

  /// Id.
  final String id;

  /// Member account name.
  final String accountName;

  /// Last four digits of the account mobile.
  final String mobileLast4;

  /// Version accepted.
  final int version;

  /// When.
  final DateTime? acknowledgedAt;

  /// From which address.
  final String? ip;
}
