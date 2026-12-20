import 'package:dmst_core/dmst_core.dart';

import '../../shared/shared.dart';

/// Registrations submitted on one day.
class GrowthPoint {
  /// Creates a point.
  const GrowthPoint(this.date, this.count);

  /// Calendar day (`YYYY-MM-DD`, server local time).
  final DateTime date;

  /// Registrations submitted that day.
  final int count;
}

/// Active members in one district or taluk.
class PlaceCount {
  /// Creates a count.
  const PlaceCount({
    required this.id,
    required this.name,
    required this.count,
    this.district,
  });

  /// Parses `{id, name, district?, count}`.
  factory PlaceCount.fromJson(Map<String, dynamic> j) => PlaceCount(
    id: Json.string(j, 'id'),
    name: Json.string(j, 'name'),
    district: Json.stringOrNull(j, 'district'),
    count: Json.integer(j, 'count'),
  );

  /// Location id.
  final String id;

  /// Location name.
  final String name;

  /// District of a taluk.
  final String? district;

  /// Active members.
  final int count;
}

/// A line of "Latest registrations".
class LatestRegistration {
  /// Creates a line.
  const LatestRegistration({
    required this.id,
    required this.regNo,
    required this.memberName,
    required this.status,
    this.location,
    this.submittedAt,
  });

  /// Parses the API object.
  factory LatestRegistration.fromJson(Map<String, dynamic> j) =>
      LatestRegistration(
        id: Json.string(j, 'id'),
        regNo: Json.string(j, 'regNo'),
        memberName: Json.string(j, 'memberName'),
        status: Json.string(j, 'status'),
        location: Json.stringOrNull(j, 'location'),
        submittedAt: Json.date(j, 'submittedAt'),
      );

  /// Registration record id.
  final String id;

  /// Registration ID.
  final String regNo;

  /// Applicant.
  final String memberName;

  /// Review status.
  final String status;

  /// "Maddur, Mandya".
  final String? location;

  /// Submitted at.
  final DateTime? submittedAt;
}

/// A line of "Latest decisions".
class ApprovalActivity {
  /// Creates a line.
  const ApprovalActivity({
    required this.id,
    required this.registrationId,
    required this.regNo,
    required this.memberName,
    required this.action,
    this.by,
    this.reason,
    this.at,
  });

  /// Parses the API object.
  factory ApprovalActivity.fromJson(Map<String, dynamic> j) =>
      ApprovalActivity(
        id: Json.string(j, 'id'),
        registrationId: Json.string(j, 'registrationId'),
        regNo: Json.string(j, 'regNo'),
        memberName: Json.string(j, 'memberName'),
        action: Json.string(j, 'action'),
        by: Json.stringOrNull(j, 'by'),
        reason: Json.stringOrNull(j, 'reason'),
        at: Json.date(j, 'at'),
      );

  /// Review action id.
  final String id;

  /// Registration record id.
  final String registrationId;

  /// Registration ID.
  final String regNo;

  /// Applicant.
  final String memberName;

  /// `VERIFIED`, `APPROVED`, `REJECTED` or `CORRECTION_REQUESTED`.
  final String action;

  /// Officer.
  final String? by;

  /// Reason given.
  final String? reason;

  /// When.
  final DateTime? at;
}

/// A line of "Recent administrator activity".
class AdminActivity {
  /// Creates a line.
  const AdminActivity({
    required this.id,
    required this.summary,
    this.actor,
    this.at,
  });

  /// Parses the API object.
  factory AdminActivity.fromJson(Map<String, dynamic> j) => AdminActivity(
    id: Json.string(j, 'id'),
    actor: Json.stringOrNull(j, 'actor'),
    summary: Json.string(j, 'summary'),
    at: Json.date(j, 'at'),
  );

  /// Audit entry id.
  final String id;

  /// Who.
  final String? actor;

  /// What happened.
  final String summary;

  /// When.
  final DateTime? at;
}

/// `GET /admin/dashboard`.
class DashboardData {
  /// Creates the data.
  const DashboardData({
    required this.kpis,
    required this.pending,
    this.from,
    this.to,
    this.growth = const <GrowthPoint>[],
    this.byDistrict = const <PlaceCount>[],
    this.byTaluk = const <PlaceCount>[],
    this.latestRegistrations = const <LatestRegistration>[],
    this.latestApprovalActivity = const <ApprovalActivity>[],
    this.recentAdminActivity = const <AdminActivity>[],
  });

  /// Parses the API response.
  factory DashboardData.fromJson(Map<String, dynamic> j) {
    final Map<String, dynamic> filters =
        Json.map(j, 'filters') ?? <String, dynamic>{};
    final List<GrowthPoint> growth = <GrowthPoint>[];
    final Object? g = j['growth'];
    if (g is List) {
      for (final Object? e in g) {
        if (e is! Map) continue;
        final DateTime? d = DateTime.tryParse('${e['date']}');
        final Object? c = e['count'];
        if (d != null) growth.add(GrowthPoint(d, c is num ? c.toInt() : 0));
      }
    }
    final Map<String, dynamic> k = Json.map(j, 'kpis') ?? <String, dynamic>{};
    return DashboardData(
      from: Json.stringOrNull(filters, 'from'),
      to: Json.stringOrNull(filters, 'to'),
      kpis: <String, int>{
        for (final String key in k.keys) key: Json.integer(k, key),
      },
      pending: AdminAlerts.fromJson(
        Json.map(j, 'pendingActions') ?? <String, dynamic>{},
      ),
      growth: growth,
      byDistrict: Json.list(j, 'byDistrict', PlaceCount.fromJson),
      byTaluk: Json.list(j, 'byTaluk', PlaceCount.fromJson),
      latestRegistrations: Json.list(
        j,
        'latestRegistrations',
        LatestRegistration.fromJson,
      ),
      latestApprovalActivity: Json.list(
        j,
        'latestApprovalActivity',
        ApprovalActivity.fromJson,
      ),
      recentAdminActivity: Json.list(
        j,
        'recentAdminActivity',
        AdminActivity.fromJson,
      ),
    );
  }

  /// Start of the growth range (`YYYY-MM-DD`).
  final String? from;

  /// End of the growth range (`YYYY-MM-DD`).
  final String? to;

  /// Headline numbers by key (`totalMembers`, `todayRegistrations`, …).
  final Map<String, int> kpis;

  /// Work waiting for officers (not affected by the filters).
  final AdminAlerts pending;

  /// Registrations submitted per day, zero-filled.
  final List<GrowthPoint> growth;

  /// Active members by district (top 15).
  final List<PlaceCount> byDistrict;

  /// Active members by taluk (top 15).
  final List<PlaceCount> byTaluk;

  /// Newest registrations.
  final List<LatestRegistration> latestRegistrations;

  /// Newest review decisions.
  final List<ApprovalActivity> latestApprovalActivity;

  /// Newest audit entries.
  final List<AdminActivity> recentAdminActivity;

  /// A headline number (0 when the server did not send it).
  int kpi(String key) => kpis[key] ?? 0;
}
