import 'package:dmst_core/dmst_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers.dart';
import 'widgets/list_toolbar.dart';

/// An `{id, name}` entry of a lookup list (district, taluk, …).
class LookupItem {
  /// Creates an entry.
  const LookupItem({required this.id, required this.name, this.code});

  /// Parses `{id, name, code?}`.
  factory LookupItem.fromJson(Map<String, dynamic> j) => LookupItem(
    id: Json.string(j, 'id'),
    name: Json.string(j, 'name'),
    code: Json.stringOrNull(j, 'code'),
  );

  /// Record id.
  final String id;

  /// Display name.
  final String name;

  /// Short code, when the record has one.
  final String? code;
}

Future<List<LookupItem>> _items(
  Ref ref,
  String path, [
  Map<String, dynamic>? query,
]) => ref
    .watch(apiClientProvider)
    .getItems<LookupItem>(path, query: query, fromJson: LookupItem.fromJson);

/// Active districts (`GET /public/locations/districts`). Cached for the
/// session; call `ref.invalidate(districtsProvider)` after editing masters.
final FutureProvider<List<LookupItem>> districtsProvider =
    FutureProvider<List<LookupItem>>(
      (Ref ref) => _items(ref, '/public/locations/districts'),
    );

/// Active taluks of a district.
final FutureProviderFamily<List<LookupItem>, String> taluksProvider =
    FutureProvider.family<List<LookupItem>, String>(
      (Ref ref, String districtId) => _items(
        ref,
        '/public/locations/taluks',
        <String, dynamic>{'districtId': districtId},
      ),
    );

/// Active gram panchayats of a taluk.
final FutureProviderFamily<List<LookupItem>, String> gramPanchayatsProvider =
    FutureProvider.family<List<LookupItem>, String>(
      (Ref ref, String talukId) => _items(
        ref,
        '/public/locations/gram-panchayats',
        <String, dynamic>{'talukId': talukId},
      ),
    );

/// Active villages of a gram panchayat.
final FutureProviderFamily<List<LookupItem>, String> villagesProvider =
    FutureProvider.family<List<LookupItem>, String>(
      (Ref ref, String gramPanchayatId) => _items(
        ref,
        '/public/locations/villages',
        <String, dynamic>{'gramPanchayatId': gramPanchayatId},
      ),
    );

/// Cascading district → taluk → gram panchayat → village filters, using the
/// backend's filter names (`districtId`, `talukId`, `gramPanchayatId`,
/// `villageId`). Changing a level clears the levels below it.
///
/// ```dart
/// ...adminLocationFilters(ref, state.query, list.setFilters)
/// ```
List<Widget> adminLocationFilters(
  WidgetRef ref,
  ListQuery query,
  void Function(Map<String, Object?> filters) setFilters, {
  int levels = 4,
}) {
  final String? district = query.filter('districtId') as String?;
  final String? taluk = query.filter('talukId') as String?;
  final String? gp = query.filter('gramPanchayatId') as String?;
  final String? village = query.filter('villageId') as String?;

  List<AdminFilterOption<String>> options(AsyncValue<List<LookupItem>>? v) =>
      (v?.valueOrNull ?? const <LookupItem>[])
          .map((LookupItem i) => AdminFilterOption<String>(i.id, i.name))
          .toList();

  return <Widget>[
    AdminFilterDropdown<String>(
      allLabel: 'All districts',
      value: district,
      options: options(ref.watch(districtsProvider)),
      onChanged: (String? v) => setFilters(<String, Object?>{
        'districtId': v,
        'talukId': null,
        'gramPanchayatId': null,
        'villageId': null,
      }),
    ),
    if (levels >= 2)
      AdminFilterDropdown<String>(
        allLabel: 'All taluks',
        value: taluk,
        enabled: district != null,
        options: options(
          district == null ? null : ref.watch(taluksProvider(district)),
        ),
        onChanged: (String? v) => setFilters(<String, Object?>{
          'talukId': v,
          'gramPanchayatId': null,
          'villageId': null,
        }),
      ),
    if (levels >= 3)
      AdminFilterDropdown<String>(
        allLabel: 'All gram panchayats',
        value: gp,
        enabled: taluk != null,
        options: options(
          taluk == null ? null : ref.watch(gramPanchayatsProvider(taluk)),
        ),
        onChanged: (String? v) => setFilters(<String, Object?>{
          'gramPanchayatId': v,
          'villageId': null,
        }),
      ),
    if (levels >= 4)
      AdminFilterDropdown<String>(
        allLabel: 'All villages',
        value: village,
        enabled: gp != null,
        options: options(gp == null ? null : ref.watch(villagesProvider(gp))),
        onChanged: (String? v) => setFilters(<String, Object?>{'villageId': v}),
      ),
  ];
}
