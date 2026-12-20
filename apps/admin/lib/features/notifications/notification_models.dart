import 'package:dmst_core/dmst_core.dart';

/// A delivery channel of a notification template.
enum NotificationChannel {
  /// Text message.
  sms('SMS'),

  /// Email.
  email('Email'),

  /// Push notification in the member app.
  push('App notification');

  const NotificationChannel(this.label);

  /// Name shown to officers.
  final String label;

  /// Channel for an outbox `channel` value; null when unknown.
  static NotificationChannel? of(String? value) {
    for (final NotificationChannel c in values) {
      if (c.name == value?.toLowerCase()) return c;
    }
    return null;
  }
}

/// Channel wording for an outbox `channel` value.
String channelLabel(String? channel) =>
    NotificationChannel.of(channel)?.label ?? enumLabel(channel);

/// One notification template, as `GET /admin/notifications/templates`
/// returns it.
class NotificationTemplate {
  /// Creates a template.
  const NotificationTemplate({
    required this.key,
    required this.name,
    required this.variables,
    this.description,
    this.smsEnabled = false,
    this.smsBody,
    this.emailEnabled = false,
    this.emailSubject,
    this.emailBody,
    this.pushEnabled = false,
    this.pushTitle,
    this.pushBody,
    this.updatedAt,
  });

  /// Parses the API row.
  factory NotificationTemplate.fromJson(Map<String, dynamic> j) =>
      NotificationTemplate(
        key: Json.string(j, 'key'),
        name: Json.string(j, 'name'),
        description: Json.stringOrNull(j, 'description'),
        variables: Json.strings(j, 'variables'),
        smsEnabled: Json.boolean(j, 'smsEnabled'),
        smsBody: Json.stringOrNull(j, 'smsBody'),
        emailEnabled: Json.boolean(j, 'emailEnabled'),
        emailSubject: Json.stringOrNull(j, 'emailSubject'),
        emailBody: Json.stringOrNull(j, 'emailBody'),
        pushEnabled: Json.boolean(j, 'pushEnabled'),
        pushTitle: Json.stringOrNull(j, 'pushTitle'),
        pushBody: Json.stringOrNull(j, 'pushBody'),
        updatedAt: Json.date(j, 'updatedAt'),
      );

  /// Fixed template key, e.g. `REGISTRATION_APPROVED`.
  final String key;

  /// Display name.
  final String name;

  /// When the message is sent.
  final String? description;

  /// Placeholders the texts may use, without braces.
  final List<String> variables;

  /// Whether the text message is sent.
  final bool smsEnabled;

  /// Text message.
  final String? smsBody;

  /// Whether the email is sent.
  final bool emailEnabled;

  /// Email subject.
  final String? emailSubject;

  /// Email text.
  final String? emailBody;

  /// Whether the app notification is sent.
  final bool pushEnabled;

  /// App notification title.
  final String? pushTitle;

  /// App notification text.
  final String? pushBody;

  /// Last change.
  final DateTime? updatedAt;

  /// Whether [channel] is switched on.
  bool enabled(NotificationChannel channel) => switch (channel) {
    NotificationChannel.sms => smsEnabled,
    NotificationChannel.email => emailEnabled,
    NotificationChannel.push => pushEnabled,
  };

  /// Channels that are switched on.
  List<NotificationChannel> get enabledChannels =>
      NotificationChannel.values.where(enabled).toList(growable: false);
}

/// Sample values used by the template preview. The API has no preview
/// endpoint, so the screen substitutes these on the client.
const Map<String, String> templateSampleValues = <String, String>{
  'name': 'Lakshmi Devi',
  'regNo': 'REG-2026-000412',
  'reason': 'The date of birth does not match the identity document.',
  'orgName': 'DMST Community Trust',
  'otp': '482913',
  'minutes': '10',
  'memberId': 'DMST-MYS-HNS-0001-02',
  'familyId': 'DMST-MYS-HNS-0001',
};

/// Replaces `{{variable}}` placeholders in [text] with sample values.
/// Unknown placeholders stay as written so a typing mistake is visible.
String renderTemplatePreview(String text) => text.replaceAllMapped(
  RegExp(r'\{\{\s*([A-Za-z0-9_]+)\s*\}\}'),
  (Match m) => templateSampleValues[m[1]] ?? m[0]!,
);

/// Placeholders used in [text] that are not in [allowed].
List<String> unknownTemplateVariables(String text, List<String> allowed) =>
    RegExp(r'\{\{\s*([A-Za-z0-9_]+)\s*\}\}')
        .allMatches(text)
        .map((Match m) => m[1]!)
        .where((String v) => !allowed.contains(v))
        .toSet()
        .toList(growable: false);

/// One message the system produced, as `GET /admin/notifications/outbox`
/// returns it.
class OutboxMessage {
  /// Creates a message.
  const OutboxMessage({
    required this.id,
    required this.channel,
    required this.recipient,
    required this.body,
    required this.status,
    this.templateKey,
    this.subject,
    this.provider,
    this.error,
    this.createdAt,
  });

  /// Parses the API row.
  factory OutboxMessage.fromJson(Map<String, dynamic> j) => OutboxMessage(
    id: Json.string(j, 'id'),
    channel: Json.string(j, 'channel'),
    recipient: Json.string(j, 'recipient'),
    templateKey: Json.stringOrNull(j, 'templateKey'),
    subject: Json.stringOrNull(j, 'subject'),
    body: Json.string(j, 'body'),
    status: Json.string(j, 'status'),
    provider: Json.stringOrNull(j, 'provider'),
    error: Json.stringOrNull(j, 'error'),
    createdAt: Json.date(j, 'createdAt'),
  );

  /// Message id.
  final String id;

  /// `sms`, `email` or `push`.
  final String channel;

  /// Masked mobile or email; `account` for app notifications.
  final String recipient;

  /// Template that produced the message.
  final String? templateKey;

  /// Email subject or app notification title.
  final String? subject;

  /// Message text.
  final String body;

  /// `SENT` or `FAILED`.
  final String status;

  /// Delivery service.
  final String? provider;

  /// Why delivery failed.
  final String? error;

  /// When it was produced.
  final DateTime? createdAt;

  /// Recipient as shown on screen.
  String get recipientLabel =>
      recipient == 'account' ? 'App account' : recipient;

  /// Template in words.
  String get templateLabel =>
      templateKey == null ? '—' : enumLabel(templateKey);
}

/// One support request, as `GET /admin/notifications/support` returns it.
class SupportRequest {
  /// Creates a request.
  const SupportRequest({
    required this.id,
    required this.ticketNo,
    required this.category,
    required this.subject,
    required this.message,
    required this.status,
    this.adminReply,
    this.accountName,
    this.accountMobile,
    this.accountEmail,
    this.createdAt,
    this.updatedAt,
  });

  /// Parses the API row. `account` is absent in the PATCH response.
  factory SupportRequest.fromJson(Map<String, dynamic> j) {
    final Map<String, dynamic>? account = Json.map(j, 'account');
    return SupportRequest(
      id: Json.string(j, 'id'),
      ticketNo: Json.string(j, 'ticketNo'),
      category: Json.string(j, 'category'),
      subject: Json.string(j, 'subject'),
      message: Json.string(j, 'message'),
      status: Json.string(j, 'status'),
      adminReply: Json.stringOrNull(j, 'adminReply'),
      accountName: account == null
          ? null
          : Json.stringOrNull(account, 'displayName'),
      accountMobile: account == null
          ? null
          : Json.stringOrNull(account, 'mobile'),
      accountEmail: account == null
          ? null
          : Json.stringOrNull(account, 'email'),
      createdAt: Json.date(j, 'createdAt'),
      updatedAt: Json.date(j, 'updatedAt'),
    );
  }

  /// Request id.
  final String id;

  /// Ticket number, e.g. `SR-000001`.
  final String ticketNo;

  /// Category code.
  final String category;

  /// Subject the member wrote.
  final String subject;

  /// Message the member wrote.
  final String message;

  /// `OPEN`, `IN_PROGRESS`, `RESOLVED` or `CLOSED`.
  final String status;

  /// The one reply stored on the request.
  final String? adminReply;

  /// Name on the member account.
  final String? accountName;

  /// Mobile of the member account, as the API sends it.
  final String? accountMobile;

  /// Email of the member account, as the API sends it.
  final String? accountEmail;

  /// When it was raised.
  final DateTime? createdAt;

  /// Last change.
  final DateTime? updatedAt;

  /// True while the request still needs an answer.
  bool get isActive => status == 'OPEN' || status == 'IN_PROGRESS';

  /// Copy with the fields a PATCH response carries, keeping the account.
  SupportRequest merged(SupportRequest saved) => SupportRequest(
    id: id,
    ticketNo: saved.ticketNo.isEmpty ? ticketNo : saved.ticketNo,
    category: saved.category.isEmpty ? category : saved.category,
    subject: saved.subject.isEmpty ? subject : saved.subject,
    message: saved.message.isEmpty ? message : saved.message,
    status: saved.status.isEmpty ? status : saved.status,
    adminReply: saved.adminReply,
    accountName: saved.accountName ?? accountName,
    accountMobile: saved.accountMobile ?? accountMobile,
    accountEmail: saved.accountEmail ?? accountEmail,
    createdAt: saved.createdAt ?? createdAt,
    updatedAt: saved.updatedAt ?? updatedAt,
  );
}
