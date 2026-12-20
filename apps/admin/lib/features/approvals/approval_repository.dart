import 'package:dmst_core/dmst_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/shared.dart';
import 'approval_models.dart';

/// A code sent to the member's mobile for officer-assisted verification.
class ContactChallenge {
  /// Creates the challenge.
  const ContactChallenge({required this.expiresInSeconds, this.devCode});

  /// Parses `{otp: {challengeId, expiresInSeconds, devCode?}}`.
  factory ContactChallenge.fromJson(Map<String, dynamic> j) {
    final Map<String, dynamic> otp =
        Json.map(j, 'otp') ?? const <String, dynamic>{};
    return ContactChallenge(
      expiresInSeconds: Json.integer(otp, 'expiresInSeconds', 600),
      devCode: Json.stringOrNull(otp, 'devCode'),
    );
  }

  /// Seconds until the code expires.
  final int expiresInSeconds;

  /// The code itself; the server sends it only in development.
  final String? devCode;
}

/// Approval queue endpoints.
class ApprovalRepository {
  /// Creates the repository.
  const ApprovalRepository(this._api);

  final ApiClient _api;

  String _path(String id, [String action = '']) =>
      '/admin/approvals/${Uri.encodeComponent(id)}$action';

  /// `GET /admin/approvals` — `{items, total, page, pageSize}`.
  Future<Paged<ApprovalRow>> list(ApprovalQueue queue, ListQuery query) =>
      _api.getPage<ApprovalRow>(
        '/admin/approvals',
        query: query,
        extra: <String, dynamic>{'queue': queue.key},
        fromJson: ApprovalRow.fromJson,
      );

  /// `GET /admin/approvals/counts`.
  Future<ApprovalCounts> counts() async =>
      ApprovalCounts.fromJson(await _api.getMap('/admin/approvals/counts'));

  /// `GET /admin/approvals/:id`.
  Future<ReviewRecord> get(String id) async =>
      ReviewRecord.fromJson(await _api.getMap(_path(id)));

  Future<ReviewRecord> _act(
    String id,
    String action,
    Map<String, dynamic> body,
  ) async {
    final dynamic data = await _api.post(_path(id, action), body: body);
    return ReviewRecord.fromJson(Map<String, dynamic>.from(data as Map));
  }

  static Map<String, dynamic> _note(String? note) => <String, dynamic>{
    if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
  };

  /// `POST …/verify` — SUBMITTED → VERIFIED.
  Future<ReviewRecord> verify(String id, {String? note}) =>
      _act(id, '/verify', _note(note));

  /// `POST …/approve` — → APPROVED.
  Future<ReviewRecord> approve(String id, {String? note}) =>
      _act(id, '/approve', _note(note));

  /// `POST …/reject` — → REJECTED; reason of 10+ characters.
  Future<ReviewRecord> reject(String id, String reason) =>
      _act(id, '/reject', <String, dynamic>{'reason': reason});

  /// `POST …/request-correction` — → CORRECTION_REQUESTED.
  Future<ReviewRecord> requestCorrection(String id, String reason) =>
      _act(id, '/request-correction', <String, dynamic>{'reason': reason});

  /// `POST …/note` — adds an internal note.
  Future<ReviewRecord> addNote(String id, String note) =>
      _act(id, '/note', <String, dynamic>{'note': note});

  /// `POST …/identity` — records the identity verification outcome.
  Future<ReviewRecord> setIdentity(String id, String status, String note) =>
      _act(id, '/identity', <String, dynamic>{'status': status, 'note': note});

  /// `POST …/contact/request` — sends a code to the member's mobile.
  Future<ContactChallenge> requestContactCode(String id) async {
    final dynamic data = await _api.post(_path(id, '/contact/request'));
    return ContactChallenge.fromJson(Map<String, dynamic>.from(data as Map));
  }

  /// `POST …/contact/confirm` — confirms the code the member read back.
  Future<ReviewRecord> confirmContactCode(String id, String code) =>
      _act(id, '/contact/confirm', <String, dynamic>{'code': code});

  /// The oldest registration waiting in [queue] other than [exceptId].
  Future<String?> nextInQueue(ApprovalQueue queue, String exceptId) async {
    final Paged<ApprovalRow> page = await list(
      queue,
      const ListQuery(pageSize: 2, sort: 'submittedAt', dir: SortDir.asc),
    );
    for (final ApprovalRow r in page.items) {
      if (r.id != exceptId) return r.id;
    }
    return null;
  }
}

/// Approval repository.
final Provider<ApprovalRepository> approvalRepositoryProvider =
    Provider<ApprovalRepository>(
      (Ref ref) => ApprovalRepository(ref.watch(apiClientProvider)),
    );

/// Live counts for the queue tabs.
final AutoDisposeFutureProvider<ApprovalCounts> approvalCountsProvider =
    FutureProvider.autoDispose<ApprovalCounts>(
      (Ref ref) => ref.watch(approvalRepositoryProvider).counts(),
    );

/// Controller of one queue's list. Oldest first, as officers work it.
final AutoDisposeStateNotifierProviderFamily<
  PagedListController<ApprovalRow>,
  PagedListState<ApprovalRow>,
  ApprovalQueue
>
approvalsListProvider = pagedListFamily<ApprovalRow, ApprovalQueue>(
  (Ref ref, ListQuery query, ApprovalQueue queue) =>
      ref.read(approvalRepositoryProvider).list(queue, query),
  initial: (ApprovalQueue queue) => ListQuery(
    sort: 'submittedAt',
    dir: queue.isOpen ? SortDir.asc : SortDir.desc,
  ),
);

/// Holds the registration under review; actions replace it with the
/// record the server returns.
class ReviewRecordController
    extends AutoDisposeFamilyAsyncNotifier<ReviewRecord, String> {
  @override
  Future<ReviewRecord> build(String arg) =>
      ref.watch(approvalRepositoryProvider).get(arg);

  /// Shows [record] (the answer of an action).
  void show(ReviewRecord record) =>
      state = AsyncValue<ReviewRecord>.data(record);
}

/// The registration under review, by id.
final AutoDisposeAsyncNotifierProviderFamily<
  ReviewRecordController,
  ReviewRecord,
  String
>
reviewRecordProvider = AsyncNotifierProvider.autoDispose
    .family<ReviewRecordController, ReviewRecord, String>(
      ReviewRecordController.new,
    );
