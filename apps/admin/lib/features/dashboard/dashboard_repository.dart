import 'package:dmst_core/dmst_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/shared.dart';
import 'dashboard_models.dart';

/// Location and date filters of the dashboard. A [ListQuery] is used only
/// as a filter bag so the shared location filters work unchanged.
final AutoDisposeStateProvider<ListQuery> dashboardFiltersProvider =
    StateProvider.autoDispose<ListQuery>((Ref ref) => const ListQuery());

/// `GET /admin/dashboard` for the current filters.
final AutoDisposeFutureProvider<DashboardData> dashboardProvider =
    FutureProvider.autoDispose<DashboardData>((Ref ref) async {
      final ListQuery filters = ref.watch(dashboardFiltersProvider);
      final Map<String, dynamic> data = await ref
          .watch(apiClientProvider)
          .getMap(
            '/admin/dashboard',
            query: filters.toQueryParameters(paging: false),
          );
      return DashboardData.fromJson(data);
    });
