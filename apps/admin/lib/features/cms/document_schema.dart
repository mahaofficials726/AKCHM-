// Field definitions of the four CMS documents. They mirror the zod schemas
// in `backend/src/lib/content.ts` (limits, enums, nesting), so the editor
// can render a typed form instead of raw JSON.

/// Reads the value at a dotted [path] (`hero.cta.label`, `social.0.url`).
Object? docGet(Object? root, String path) {
  Object? cur = root;
  for (final String seg in path.split('.')) {
    if (cur is Map) {
      cur = cur[seg];
    } else if (cur is List) {
      final int? i = int.tryParse(seg);
      cur = i != null && i >= 0 && i < cur.length ? cur[i] : null;
    } else {
      return null;
    }
  }
  return cur;
}

/// Writes [value] at a dotted [path], creating missing objects on the way.
void docSet(Map<String, dynamic> root, String path, Object? value) {
  final List<String> segs = path.split('.');
  Object? cur = root;
  for (int n = 0; n < segs.length - 1; n++) {
    final String seg = segs[n];
    if (cur is Map) {
      cur = cur[seg] ??= <String, dynamic>{};
    } else if (cur is List) {
      cur = cur[int.parse(seg)];
    }
  }
  final String last = segs.last;
  if (cur is Map) {
    cur[last] = value;
  } else if (cur is List) {
    cur[int.parse(last)] = value;
  }
}

/// What a text field holds; drives the keyboard and the local check.
enum DocTextKind {
  /// Any text.
  plain,

  /// `http(s)://…` or empty.
  url,

  /// Email address or empty.
  email,

  /// Phone number.
  phone,

  /// 6-digit PIN code or empty.
  pin,
}

/// One field of a document.
sealed class DocField {
  const DocField(this.key, this.label, {this.helper});

  /// Dotted path relative to the document (or to the list item).
  final String key;

  /// Label shown above the field.
  final String label;

  /// Hint under the field.
  final String? helper;

  /// True when the field needs the whole row.
  bool get wide => false;
}

/// Single- or multi-line text.
class DocText extends DocField {
  /// Creates a text field of at most [max] characters.
  const DocText(
    super.key,
    super.label, {
    required this.max,
    this.lines = 1,
    this.required = false,
    this.min = 0,
    this.kind = DocTextKind.plain,
    super.helper,
  });

  /// Character limit.
  final int max;

  /// Visible lines (more than 1 makes a text area).
  final int lines;

  /// Must be filled.
  final bool required;

  /// Minimum length when [required].
  final int min;

  /// Content type.
  final DocTextKind kind;

  @override
  bool get wide => lines > 1;

  /// Message for [value], or null when it is acceptable.
  String? check(String value) {
    final String v = value.trim();
    if (v.isEmpty) return required ? 'Enter ${label.toLowerCase()}.' : null;
    if (v.length < min) return 'Use at least $min characters.';
    return switch (kind) {
      DocTextKind.url =>
        RegExp(r'^https?://\S+$', caseSensitive: false).hasMatch(v)
            ? null
            : 'Use a full link starting with https://',
      DocTextKind.email =>
        RegExp(r'^\S+@\S+\.\S+$').hasMatch(v)
            ? null
            : 'Enter an email address like name@example.org.',
      DocTextKind.pin =>
        RegExp(r'^[1-9]\d{5}$').hasMatch(v) ? null : 'Use a 6-digit PIN code.',
      _ => null,
    };
  }
}

/// Markdown with a live preview.
class DocMarkdown extends DocField {
  /// Creates a Markdown field.
  const DocMarkdown(super.key, super.label, {required this.max, super.helper});

  /// Character limit.
  final int max;

  @override
  bool get wide => true;
}

/// `#RRGGBB` colour.
class DocColor extends DocField {
  /// Creates a colour field.
  const DocColor(super.key, super.label, {this.nullable = false, super.helper});

  /// "Not set" is allowed.
  final bool nullable;
}

/// Uploaded image, stored as an upload id.
class DocImage extends DocField {
  /// Creates an image field.
  const DocImage(super.key, super.label, {required this.purpose, super.helper});

  /// `purpose` label sent with the upload.
  final String purpose;
}

/// On/off.
class DocBool extends DocField {
  /// Creates a switch.
  const DocBool(super.key, super.label, {super.helper});
}

/// Whole number in a small range.
class DocInt extends DocField {
  /// Creates a number field.
  const DocInt(
    super.key,
    super.label, {
    required this.min,
    required this.max,
    super.helper,
  });

  /// Smallest value.
  final int min;

  /// Largest value.
  final int max;
}

/// One of a fixed set of values.
class DocChoice extends DocField {
  /// Creates a choice field; [options] are `(value, label)` pairs.
  const DocChoice(super.key, super.label, {required this.options, super.helper});

  /// Choices.
  final List<(String, String)> options;
}

/// List of short texts.
class DocStrings extends DocField {
  /// Creates a list field.
  const DocStrings(
    super.key,
    super.label, {
    required this.max,
    required this.itemMax,
    required this.itemName,
    super.helper,
  });

  /// Most items.
  final int max;

  /// Longest item.
  final int itemMax;

  /// Singular noun ("point").
  final String itemName;

  @override
  bool get wide => true;
}

/// List of small objects (links, quick actions).
class DocObjects extends DocField {
  /// Creates an object list.
  const DocObjects(
    super.key,
    super.label, {
    required this.fields,
    required this.max,
    required this.itemName,
    required this.blank,
    super.helper,
  });

  /// Fields of one item (keys relative to the item).
  final List<DocField> fields;

  /// Most items.
  final int max;

  /// Singular noun ("link").
  final String itemName;

  /// A new, empty item.
  final Map<String, dynamic> blank;

  @override
  bool get wide => true;
}

/// Fixed set of `{key, visible}` entries: order and visibility only.
class DocToggleOrder extends DocField {
  /// Creates the field; [names] maps each key to its label.
  const DocToggleOrder(super.key, super.label, {required this.names, super.helper});

  /// Label of every allowed key, in the default order.
  final Map<String, String> names;

  @override
  bool get wide => true;
}

/// Up to [max] published services, stored as ids.
class DocServices extends DocField {
  /// Creates the field.
  const DocServices(super.key, super.label, {required this.max, super.helper});

  /// Most services.
  final int max;

  @override
  bool get wide => true;
}

/// A titled group of fields.
class DocSection {
  /// Creates a section.
  const DocSection(this.title, this.fields, {this.description});

  /// Heading.
  final String title;

  /// One line under the heading.
  final String? description;

  /// Fields, in order.
  final List<DocField> fields;
}

/// The form of one CMS document.
class DocSchema {
  /// Creates a schema.
  const DocSchema({
    required this.key,
    required this.title,
    required this.summary,
    required this.sections,
  });

  /// API key.
  final String key;

  /// Name officers know it by.
  final String title;

  /// What it controls, one sentence.
  final String summary;

  /// Form sections.
  final List<DocSection> sections;

  /// Every top-level field, flattened.
  Iterable<DocField> get fields =>
      sections.expand((DocSection s) => s.fields);
}

const List<(String, String)> _platforms = <(String, String)>[
  ('facebook', 'Facebook'),
  ('instagram', 'Instagram'),
  ('x', 'X'),
  ('youtube', 'YouTube'),
  ('linkedin', 'LinkedIn'),
  ('whatsapp', 'WhatsApp'),
  ('telegram', 'Telegram'),
  ('website', 'Website'),
];

const List<(String, String)> _destinations = <(String, String)>[
  ('registration', 'Registration'),
  ('services', 'Services'),
  ('profile', 'Profile'),
  ('family', 'My family'),
  ('member-card', 'Member card'),
  ('notifications', 'Notifications'),
  ('support', 'Support'),
  ('about', 'About us'),
  ('url', 'A web link'),
];

const DocObjects _social = DocObjects(
  'social',
  'Social media links',
  max: 10,
  itemName: 'link',
  blank: <String, dynamic>{'platform': 'facebook', 'url': ''},
  fields: <DocField>[
    DocChoice('platform', 'Platform', options: _platforms),
    DocText('url', 'Link', max: 500, kind: DocTextKind.url),
  ],
);

const String _linkOnly = 'Used only when the destination is "A web link".';

/// Schemas by document key, in the order the API lists them.
const Map<String, DocSchema> cmsDocSchemas = <String, DocSchema>{
  'organization': DocSchema(
    key: 'organization',
    title: 'Organisation details',
    summary: 'Name, About us text, address and contact details shown in the app.',
    sections: <DocSection>[
      DocSection('Organisation', <DocField>[
        DocText('name', 'Organisation name', max: 120, min: 2, required: true),
        DocText('shortName', 'Short name', max: 40),
        DocText(
          'shortIntro',
          'Short introduction',
          max: 400,
          lines: 3,
          helper: 'Two or three sentences shown on the home screen.',
        ),
        DocMarkdown('aboutUs', 'About us', max: 20000),
      ]),
      DocSection('Address', <DocField>[
        DocText('address.line1', 'Address line 1', max: 200),
        DocText('address.line2', 'Address line 2', max: 200),
        DocText('address.cityOrVillage', 'City or village', max: 80),
        DocText('address.taluk', 'Taluk', max: 80),
        DocText('address.district', 'District', max: 80),
        DocText('address.state', 'State', max: 80),
        DocText('address.country', 'Country', max: 80),
        DocText(
          'address.postalCode',
          'PIN code',
          max: 6,
          kind: DocTextKind.pin,
        ),
      ]),
      DocSection('Contact', <DocField>[
        DocText('contactPhone', 'Office phone', max: 20, kind: DocTextKind.phone),
        DocText(
          'supportPhone',
          'Support phone',
          max: 20,
          kind: DocTextKind.phone,
        ),
        DocText('email', 'Email', max: 200, kind: DocTextKind.email),
        DocText('website', 'Website', max: 500, kind: DocTextKind.url),
        DocText('officeHours', 'Office hours', max: 120),
        DocText(
          'mapUrl',
          'Map link',
          max: 500,
          kind: DocTextKind.url,
          helper: 'A link that opens the office location in a maps app.',
        ),
      ]),
      DocSection('Social media', <DocField>[_social]),
    ],
  ),
  'branding': DocSchema(
    key: 'branding',
    title: 'Branding',
    summary:
        'App name, logos and brand colours of the member app and this portal.',
    sections: <DocSection>[
      DocSection('Names', <DocField>[
        DocText('appName', 'App name', max: 40, min: 2, required: true),
        DocText(
          'organizationName',
          'Organisation name',
          max: 120,
          min: 2,
          required: true,
        ),
        DocText('tagline', 'Tagline', max: 120),
      ]),
      DocSection(
        'Colours',
        description:
            'Primary colours navigation and main buttons, secondary colours links, '
            'focus and selection. The theme picks white or navy button text, whichever reads better.',
        <DocField>[
          DocColor('primaryColor', 'Primary colour'),
          DocColor('secondaryColor', 'Secondary colour'),
          DocColor(
            'accentColor',
            'Accent colour',
            nullable: true,
            helper: 'Rare highlights. Leave empty to keep the default violet.',
          ),
        ],
      ),
      DocSection('Logos and images', <DocField>[
        DocImage(
          'logoId',
          'Logo',
          purpose: 'logo',
          helper: 'Square PNG works best. Shown on the sign-in screen.',
        ),
        DocImage(
          'logoLightId',
          'Logo for light backgrounds',
          purpose: 'logo',
        ),
        DocImage(
          'logoDarkId',
          'Logo for dark backgrounds',
          purpose: 'logo',
          helper: 'Shown on the navy sidebar.',
        ),
        DocImage('splashImageId', 'Splash image', purpose: 'splash'),
        DocImage(
          'bannerLogoId',
          'Member app header logo',
          purpose: 'logo',
          helper: 'Square image shown at the left of the member app header. Leave empty to keep the built-in emblem.',
        ),
        DocImage(
          'faviconId',
          'Browser icon',
          purpose: 'favicon',
          helper: 'ICO or PNG, 32 × 32 px or larger.',
        ),
      ]),
    ],
  ),
  'home': DocSchema(
    key: 'home',
    title: 'Home screen',
    summary: 'What members see first in the app: banner, shortcuts and sections.',
    sections: <DocSection>[
      DocSection('Welcome and banner', <DocField>[
        DocText('welcomeMessage', 'Welcome message', max: 120),
        DocText('hero.heading', 'Banner heading', max: 120),
        DocText('hero.description', 'Banner text', max: 400, lines: 3),
        DocImage('hero.bannerImageId', 'Banner image', purpose: 'banner'),
        DocText('hero.cta.label', 'Banner button label', max: 40),
        DocChoice(
          'hero.cta.destination',
          'Banner button opens',
          options: _destinations,
        ),
        DocText(
          'hero.cta.url',
          'Banner button link',
          max: 500,
          kind: DocTextKind.url,
          helper: _linkOnly,
        ),
      ]),
      DocSection('Shortcuts', <DocField>[
        DocObjects(
          'quickActions',
          'Quick actions',
          max: 8,
          itemName: 'quick action',
          blank: <String, dynamic>{
            'label': '',
            'icon': '',
            'destination': 'registration',
            'url': '',
          },
          fields: <DocField>[
            DocText('label', 'Label', max: 30),
            DocText(
              'icon',
              'Icon name',
              max: 40,
              helper: 'Name of the app icon, for example person_add.',
            ),
            DocChoice('destination', 'Opens', options: _destinations),
            DocText(
              'url',
              'Link',
              max: 500,
              kind: DocTextKind.url,
              helper: _linkOnly,
            ),
          ],
        ),
      ]),
      DocSection('About, vision and mission', <DocField>[
        DocText('aboutPreview', 'About preview', max: 600, lines: 3),
        DocImage('aboutImageId', 'About image', purpose: 'content'),
        DocText('vision.title', 'Vision title', max: 60),
        DocImage('vision.imageId', 'Vision image', purpose: 'content'),
        DocText('vision.body', 'Vision text', max: 1200, lines: 4),
        DocText('mission.title', 'Mission title', max: 60),
        DocImage('mission.imageId', 'Mission image', purpose: 'content'),
        DocText('mission.body', 'Mission text', max: 1200, lines: 4),
        DocStrings(
          'mission.points',
          'Mission points',
          max: 8,
          itemMax: 200,
          itemName: 'point',
        ),
      ]),
      DocSection('Services and announcements', <DocField>[
        DocServices(
          'featuredServiceIds',
          'Featured services',
          max: 2,
          helper: 'One or two published services shown on the home screen.',
        ),
        DocInt(
          'announcementsCount',
          'Announcements shown',
          min: 0,
          max: 10,
          helper: 'How many of the latest announcements appear on the home screen.',
        ),
      ]),
      DocSection(
        'Sections',
        description: 'Order of the home screen, top to bottom. Hidden sections are skipped.',
        <DocField>[
          DocToggleOrder(
            'sections',
            'Home screen sections',
            names: <String, String>{
              'identity': 'Member identity',
              'quickActions': 'Quick actions',
              'about': 'About',
              'featuredServices': 'Featured services',
              'vision': 'Vision',
              'mission': 'Mission',
              'announcements': 'Announcements',
              'footer': 'Footer',
            },
          ),
        ],
      ),
    ],
  ),
  'footer': DocSchema(
    key: 'footer',
    title: 'Footer',
    summary: 'Contact details, links and copyright line at the bottom of the app.',
    sections: <DocSection>[
      DocSection('About', <DocField>[
        DocText('organizationName', 'Organisation name', max: 120),
        DocImage('logoId', 'Footer logo', purpose: 'logo'),
        DocText('description', 'Description', max: 400, lines: 3),
      ]),
      DocSection('Contact', <DocField>[
        DocText('address', 'Address', max: 300, lines: 2),
        DocText('contactNumber', 'Phone', max: 20, kind: DocTextKind.phone),
        DocText('email', 'Email', max: 200, kind: DocTextKind.email),
        DocText('website', 'Website', max: 500, kind: DocTextKind.url),
      ]),
      DocSection('Links', <DocField>[
        DocObjects(
          'usefulLinks',
          'Useful links',
          max: 10,
          itemName: 'link',
          blank: <String, dynamic>{'label': '', 'url': ''},
          fields: <DocField>[
            DocText('label', 'Label', max: 40),
            DocText('url', 'Link', max: 500, kind: DocTextKind.url),
          ],
        ),
        _social,
      ]),
      DocSection('Layout and visibility', <DocField>[
        DocChoice(
          'layout',
          'Layout',
          options: <(String, String)>[
            ('stacked', 'Stacked, one block under another'),
            ('columns', 'Columns, side by side'),
          ],
        ),
        DocText('copyright', 'Copyright line', max: 160),
        DocBool(
          'showPolicyLinks',
          'Link to the policies',
          helper: 'Lists the policies marked "Show in footer".',
        ),
        DocBool('visibility.about', 'Show the about block'),
        DocBool('visibility.contact', 'Show the contact block'),
        DocBool('visibility.links', 'Show the useful links'),
        DocBool('visibility.policies', 'Show the policy links'),
        DocBool('visibility.social', 'Show the social media links'),
      ]),
    ],
  ),
};

/// Completes [data] in place so the form has something to show for every
/// field: a `{key, visible}` entry for each section the stored document
/// lacks. Call it on a copy before editing and before comparing.
void docNormalize(DocSchema schema, Map<String, dynamic> data) {
  for (final DocField f in schema.fields) {
    if (f is! DocToggleOrder) continue;
    final Object? v = docGet(data, f.key);
    final List<dynamic> items = v is List ? v : <dynamic>[];
    if (v is! List) docSet(data, f.key, items);
    final Set<Object?> present = <Object?>{
      for (final Object? e in items)
        if (e is Map) e['key'],
    };
    for (final String k in f.names.keys) {
      if (!present.contains(k)) {
        items.add(<String, dynamic>{'key': k, 'visible': true});
      }
    }
  }
}

/// Local problems in [data] by field path, checked before saving a draft.
Map<String, String> docValidate(DocSchema schema, Map<String, dynamic> data) {
  final Map<String, String> out = <String, String>{};
  void visit(DocField f, String path) {
    final Object? v = docGet(data, path);
    switch (f) {
      case DocText():
        final String? m = f.check(v is String ? v : '');
        if (m != null) out[path] = m;
      case DocColor():
        final bool ok =
            v is String && RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(v);
        if (!ok && !(f.nullable && v == null)) {
          out[path] = 'Use a colour like #2864F0.';
        }
      case DocObjects():
        final List<dynamic> items = v is List ? v : const <dynamic>[];
        for (int i = 0; i < items.length; i++) {
          for (final DocField c in f.fields) {
            visit(c, '$path.$i.${c.key}');
          }
        }
      default:
    }
  }

  for (final DocField f in schema.fields) {
    visit(f, f.key);
  }
  return out;
}
