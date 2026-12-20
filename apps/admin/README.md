# DMST admin portal (Flutter Web)

The officer-facing portal. This README is the guide for building screens on
top of the foundation. Read these first, in this order:

1. `docs/02-DESIGN-SYSTEM.md` — client-approved colours, fonts, layout. Final.
2. `docs/04-SCREEN-DESIGN-AND-COPY.md` — **required reading** for every screen:
   structure, motion and copy rules, and the self-check to run before a screen
   is done. Where it disagrees with 02, 02 wins.
3. `docs/03-ADMIN-API.md` — the admin API (or `backend/src/routes/admin/*.ts`).
4. The reference screens: `lib/features/audit/` (list + detail) and
   `lib/features/_example/district_form_example.dart` (unpaged list + form).

## Run

```bash
cd apps/admin
flutter pub get
flutter run -d chrome --web-port 5173 --dart-define=API_BASE_URL=http://localhost:4000
```

`API_BASE_URL` is the backend origin without `/api/v1` (default
`http://localhost:4000`). Super admin login for local work is in `backend/.env`
(`SUPERADMIN_EMAIL` / `SUPERADMIN_PASSWORD`). URLs are path based
(`/registrations/abc`), so a static host must serve `index.html` for unknown
paths.

```bash
flutter analyze          # must stay clean
flutter test             # navigation/route/controller/widget tests
flutter build web --dart-define=API_BASE_URL=https://api.example.org
```

## Folder layout

```
lib/
  main.dart                      bootstrap (path URLs, preferences, ProviderScope)
  app/
    app.dart                     MaterialApp.router, theme, restore splash
    config.dart                  AppConfig.apiBaseUrl
    navigation.dart              THE sidebar registry (sections, items, permissions, badges)
    router.dart                  GoRouter: auth redirect, permission gate, 404
    routes/app_route.dart        AppRoute (path, title, permission, parent, builder)
    routes/<module>_routes.dart  one route table per module
    shell/                       sidebar, top bar, breadcrumbs
    pages/                       splash, 403, 404
  shared/                        building blocks used by every screen (see below)
    contrib/                     new shared files added by screen builders
  features/
    auth/                        login page, change-password dialog
    audit/                       REFERENCE: list + detail
    _example/                    REFERENCE: unpaged list + form dialog (debug only)
    <module>/<screen>_page.dart  one file per route (placeholders today)
```

`packages/dmst_core` holds everything UI-free: `ApiClient`, `ApiException`,
`ListQuery`, `Paged<T>`, `AdminUser`, `Perms`, `DmstFormat`, `DmstMask`,
`enumLabel`, `statusTone`, `Json`. `packages/dmst_ui` holds the design system.

## Who edits what (three people build screens in parallel)

| You may | Files |
|---|---|
| Edit freely | `lib/features/<your module>/**` — replace the placeholder pages, add models, repositories, providers and widgets next to them |
| Edit | `lib/app/routes/<your module>_routes.dart` — only to add a brand-new route to your module |
| Add new files | `lib/shared/contrib/<your module>_<name>.dart` — a helper that another module also needs. New files only |
| Add new files | `test/<your module>_*.dart` |
| Do not edit | `lib/app/navigation.dart`, `lib/app/router.dart`, `lib/app/shell/**`, `lib/app/pages/**`, `lib/shared/*.dart`, `lib/shared/widgets/**`, `lib/shared/auth/**`, `lib/shared/files/**`, `lib/features/auth/**`, `pubspec.yaml`, another module's folder or route file, `packages/**` |

Modules: `dashboard`, `search`, `registrations`, `approvals`, `onboarding`,
`reports`, `masters`, `cms`, `notifications`, `roles`, `audit`.

If something in a do-not-edit file is wrong or missing, say so in your report
instead of changing it; three people editing the same file is what this table
prevents. Need a package that is not in `pubspec.yaml`? Report it too.

Names: nothing in this app may start with `Dmst` (that prefix belongs to
`dmst_ui`, which is still growing). Shared widgets here start with `Admin`.
Prefer a `dmst_ui` component when one exists (`DmstStatusChip`, `DmstIdBadge`,
`DmstDialog`/`confirmDmst`, `DmstCard`, …); use the `Admin*` widgets for what
this app wires to its own controllers (page frame, paged table, toolbar).

## Add a screen

Every route already exists and points at its own page file. To build a
screen, **replace the contents of that file** and keep the class name and
constructor. Do not touch the router or the navigation.

Route values arrive through the constructor:

```dart
class RegistrationDetailPage extends ConsumerWidget {
  const RegistrationDetailPage({super.key, required this.id});   // /registrations/:id
  final String id;
  ...
}
```

Pages that serve two routes get a nullable value: `PageEditPage(id: null)` for
`/cms/pages/new`, `PageEditPage(id: 'x')` for `/cms/pages/x`.
`ApprovalsListPage(queue:)` and `SearchPage(query:)` receive the `?queue=` /
`?q=` query parameter.

A page returns an `AdminPage`; the shell already supplies the sidebar, top
bar, breadcrumbs and the permission check for the route.

Navigate with `context.go('/registrations/$id')` (go_router). The browser
back button, reload and deep links then work without extra code.

### A brand-new route

Only when the screen has no route yet. In `lib/app/routes/<module>_routes.dart`
add an `AppRoute`; put fixed paths (`/x/new`) before parameter paths (`/x/:id`):

```dart
AppRoute(
  path: '/registrations/:id/documents',
  title: 'Documents',                       // breadcrumb label, sentence case
  permission: Perms.registrationsView,      // guard; null = any administrator
  parent: '/registrations/:id',             // breadcrumb + sidebar highlight
  builder: (GoRouterState s) => RegistrationDocumentsPage(id: s.pathParameters['id']!),
),
```

That is all: the router builds the `GoRoute`, wraps it in the permission
gate, and breadcrumbs follow `parent`. A new **sidebar entry** needs one
`NavItem` in `lib/app/navigation.dart`, which is a shared file: ask for it in
your report rather than editing it. `test/navigation_router_test.dart` fails
if a sidebar entry has no route or the permissions differ.

## Building blocks (`import '../../shared/shared.dart';`)

| Need | Use |
|---|---|
| API calls | `ref.read(apiClientProvider)` → `get/getMap/post/put/patch/delete`, `getPage`, `getItems`, `upload`, `download`. Paths are relative to `/api/v1`: `'/admin/roles'` |
| Who is signed in | `ref.watch(currentAdminProvider)` (`AdminUser`) |
| Permission check | `can(ref, Perms.x)`, `Can(Perms.x, child: …)`, `Can.any([...])`, `Can.all([...])` |
| Page frame | `AdminPage(title:, subtitle:, actions:, child:)`, `AdminPanel`, `AdminDetailRow` |
| Load one thing | `FutureProvider` + `AsyncValueView(value:, onRetry:, what:, data:)` |
| Paged list | `pagedListProvider` / `pagedListFamily` + `AdminListToolbar` + `AdminPagedTable` |
| Filters | `AdminFilterDropdown`, `AdminDateFilter`, `adminLocationFilters(ref, query, list.setFilters)` |
| Lookups | `districtsProvider`, `taluksProvider(id)`, `gramPanchayatsProvider(id)`, `villagesProvider(id)` |
| States | `AdminLoadingView`, `AdminEmptyView`, `AdminErrorView`, `AdminMessageView` |
| Form submit + errors | `FormSubmitController`, `AdminInlineError` |
| Action feedback | `showAdminMessage(context, 'Role saved')`, `showApiError(context, e)` |
| Files | `saveDownloadedFile`, `saveBytes`, `pickFile`, `imageUploadExtensions` |
| Bell and sidebar counts | `ref.invalidate(alertsProvider)` after an action that changes a queue |
| Formatting | `DmstFormat.dateTime/date/relative/number`, `DmstMask.mobileDisplay`, `enumLabel`, `statusTone` |

### Paged list controller

The backend list convention is `page`, `pageSize`, `q`, `sort`, `dir` plus
endpoint filters, answering `{items, page, pageSize, total, pages}`.
`ListQuery` and `Paged<T>` model exactly that.

```dart
// 1. Declare (top level, next to the repository).
final registrationsListProvider = pagedListProvider<RegistrationRow>(
  (ref, query) => ref.read(apiClientProvider).getPage(
        '/admin/registrations', query: query, fromJson: RegistrationRow.fromJson),
  initial: const ListQuery(sort: 'submittedAt', dir: SortDir.desc),
);

// 2. Use.
final state = ref.watch(registrationsListProvider);            // PagedListState<T>
final list  = ref.read(registrationsListProvider.notifier);    // PagedListController<T>

list.setSearch(text);            // debounced 350 ms, back to page 1
list.setFilter('status', 'APPROVED');   // null or '' removes the filter
list.setFilters({'districtId': id, 'talukId': null});
list.setSort('memberName');      // same column again flips the direction
list.setPage(3);  list.setPageSize(50);
list.clearFilters();
await list.refresh();            // after create / edit / delete
```

`state.query` is the current `ListQuery`; `state.page` is an
`AsyncValue<Paged<T>>` that keeps the previous rows while the next page loads.
Outdated responses are dropped. Filter values may be `String`, `bool`, `num`,
`Enum` or `DateTime` (sent as `yyyy-MM-dd`). For a list scoped by an argument
(a queue, a parent id) use `pagedListFamily<T, Arg>`. Endpoints that return
only `{items}` work with `getPage(..., paging: false)` or `getItems`.

`AdminPagedTable` renders the state: sortable headers (`sortKey` = the
endpoint's `sort` value), row tap, loading, error with retry, two empty
states (nothing yet / nothing matches) and the pager. See
`lib/features/audit/audit_list_page.dart`: the whole screen is one widget.

### Permissions

Codes live in `Perms` and mirror `backend/src/lib/permissions.ts`. The route
guard only covers opening the screen. Inside a screen, hide what the
administrator may not do; the server refuses it anyway:

```dart
Can(Perms.approvalsApprove, child: DmstButton(label: 'Approve registration', onPressed: _approve))
if (can(ref, Perms.registrationsViewContact)) ...   // inside build
```

Contact details arrive masked unless the administrator holds
`registrations.viewContact`; show what the API sends (`DmstMask.mobileDisplay`
formats both forms).

### Errors

Every failed call throws `ApiException` (`code`, `message`, `statusCode`,
`fieldErrors`, `isForbidden`, `isNotFound`, `isConnectivity`, …). The message
is written for the user; do not replace it with a generic one.

- **Loading a page or list:** let the provider throw. `AsyncValueView` and
  `AdminPagedTable` show the reason and a "Try again" button.
- **Forms:** `FormSubmitController`. Name its `fields` after the request body
  keys; the API's `details.fields` messages then appear under the matching
  inputs and anything else goes to the banner.

  ```dart
  final _form = FormSubmitController(fields: {'name', 'code'});
  // ListenableBuilder(listenable: _form, builder: …)
  AdminInlineError(_form.message),
  DmstTextField(label: 'Name', errorText: _form['name'], onChanged: (_) => _form.clear('name')),
  DmstButton(label: 'Save district', loading: _form.submitting, onPressed: _save),

  Future<void> _save() async {
    final ok = await _form.run(() => api.post('/admin/masters/districts', body: body));
    if (ok && mounted) { showAdminMessage(context, 'District saved'); Navigator.pop(context, true); }
  }
  ```
  Nested fields use the server's dotted path: `address.line1`, `members.0.fullName`.
- **Actions** (approve, delete, export): `try { … } on ApiException catch (e) { if (mounted) showApiError(context, e); }`
  and `showAdminMessage(context, 'Registration approved')` on success.
- A 401 is handled for you: the client refreshes the session once and retries;
  if that fails the administrator lands on the sign-in screen and returns to
  the same URL afterwards.

### Download and upload

```dart
// Report export: authenticated download, file name from Content-Disposition.
final file = await ref.read(apiClientProvider).download(
  '/admin/reports/members/export', query: {'format': 'xlsx', ...filters});
saveDownloadedFile(file);

// Image upload (PNG, JPG, WebP, ICO): POST /admin/uploads?purpose=…
final picked = await pickFile(allowedExtensions: imageUploadExtensions);
if (picked == null) return;                       // cancelled
final res = await ref.read(apiClientProvider).upload('/admin/uploads',
    bytes: picked.bytes, filename: picked.name, mimeType: picked.mimeType,
    query: {'purpose': 'logo'});
final String uploadId = res['id'] as String;      // store the id; res['url'] previews it
```

## Worked example

Real, compiling code, kept current by the analyzer:

| Pattern | File |
|---|---|
| Model with `Json` readers | `lib/features/audit/audit_models.dart` |
| Repository + `pagedListProvider` + `FutureProvider.family` | `lib/features/audit/audit_repository.dart` |
| List page: toolbar, filters, table, row tap | `lib/features/audit/audit_list_page.dart` |
| Detail page: `AsyncValueView`, main + side column, missing record | `lib/features/audit/audit_detail_page.dart` |
| Unpaged list, `Can`, create/edit form dialog, field errors, toast | `lib/features/_example/district_form_example.dart` (debug builds: `/_example/districts`) |
| Dialog form with client and server validation | `lib/features/auth/change_password_dialog.dart` |

The shape of a list screen:

```dart
class DraftsListPage extends ConsumerWidget {
  const DraftsListPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(draftsListProvider);
    final list = ref.read(draftsListProvider.notifier);
    return AdminPage(
      title: 'Drafts',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AdminListToolbar(
          searchHint: 'Search by applicant name or mobile',
          initialSearch: state.query.search,
          onSearch: list.setSearch,
          onClear: state.query.hasCriteria ? list.clearFilters : null,
          filters: adminLocationFilters(ref, state.query, list.setFilters, levels: 2),
        ),
        AdminPagedTable<DraftRow>(
          state: state,
          controller: list,
          what: 'drafts',
          emptyTitle: 'No drafts yet',
          emptyMessage: 'Registrations started but not submitted appear here.',
          onRowTap: (d) => context.go('/registrations/${d.id}'),
          columns: [
            AdminColumn.text(label: 'Applicant', flex: 3, value: (d) => d.name),
            AdminColumn.text(label: 'Started', width: 190, value: (d) => DmstFormat.dateTime(d.createdAt)),
          ],
        ),
      ]),
    );
  }
}
```

## Conventions

- State: Riverpod 2 (`flutter_riverpod`). Providers live next to the feature
  that owns them. Use `autoDispose` for screen data so a revisit reloads it.
- Models are hand-written classes with a `fromJson` factory using `Json.*`
  readers (null-tolerant). No code generation.
- Colours, radii, spacing and text styles come from `context.dmst`,
  `DmstRadius`, `DmstSpacing`, `DmstTypography`. No literal colours or sizes
  that the design system defines.
- Copy (doc 04): sentence case; buttons say what happens ("Approve
  registration", never "Submit" or "OK"); one primary button per view; an
  action keeps one name from button to dialog to confirmation; errors say what
  went wrong and what to do, without apology; empty states say what will
  appear and offer the next step; no eyebrow label above a page title; no
  decorative motion.
- Dates: `DmstFormat.dateTime(value)` → `12 Dec 2026, 4:30 PM` (always IST).
- Status: text plus colour, never colour alone. `enumLabel(status)` gives the
  wording, `statusTone(status)` the tone.
- Every icon-only button has a `tooltip`. Check each screen at 1024 px wide
  and with the sidebar collapsed.
- Tests: `flutter test` must pass; widget tests can reuse the fake backend
  pattern in `test/app_test.dart`.
