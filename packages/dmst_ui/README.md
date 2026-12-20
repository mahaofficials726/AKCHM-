# dmst_ui

DMST design system, "Midnight Sapphire": tokens, themes and components shared by
the Flutter Web admin portal and the member app. Spec: `docs/02-DESIGN-SYSTEM.md`
(visuals) and `docs/04-SCREEN-DESIGN-AND-COPY.md` (structure and copy).

This file is the API cheat-sheet. Signatures are generated from the source;
`super.key` is omitted. A gallery of every component lives in `example/`
(`cd example && flutter run -d chrome`).

```dart
import 'package:dmst_ui/dmst_ui.dart'; // also re-exports LucideIcons

MaterialApp(
  theme: DmstTheme.light(),          // DmstTheme.light({DmstBrand? brand, bool? webBody})
  darkTheme: DmstTheme.dark(),       // DmstTheme.dark({DmstBrand? brand, bool? webBody})
  home: const HomePage(),
);
// CMS brand colours: DmstTheme.light(brand: DmstBrand.fromHex(primary: '#101B3A', secondary: '#2864F0', accent: '#7558D8'))
```

## Rules that apply to every component

- **Never hard-code colours, radii, sizes or fonts.** Read colours from
  `context.dmst` and the rest from the token classes below. Everything works in
  light and dark.
- **Components are controlled.** They show the `value` you pass and report
  changes through a callback; call `setState` (or your state holder) yourself.
  A `null` change callback disables the control.
- **Server-driven lists.** `DmstDataTable` and `DmstPagination` never slice or
  sort data. `page` is **1-based**, matching the backend (`page`, `pageSize`).
- **Copy.** Built-in strings are sentence case and can all be overridden.
  Buttons and menu items say what happens ("Approve registration"), never
  "OK"/"Submit"/"Confirm". `confirmDmst` therefore requires `confirmLabel`.
  Error messages say what went wrong and what to do; `DmstErrorState.message`
  and `DmstEmptyState.title` are required for that reason.
- **Status is text plus colour**: use `DmstStatusChip`. **IDs** use
  `DmstIdBadge`.
- **Filter bars** use `dense: true` on `DmstDropdown`, `DmstSearchSelect` and
  `DmstDateField` (44 px, matches `DmstSearchField` and `DmstButtonSize.md`).
  Forms use the default 52 px.
- **Toasts** need a `Scaffold` above the `context` you pass.
- **Motion**: only the skeleton shimmer loops, and it stops under
  reduce-motion. In widget tests a visible skeleton (`DmstLoading`,
  `DmstShimmer`, a loading `DmstDataTable`, `DmstStatCard(loading: true)`,
  a loading `DmstNetworkImage`) never settles: use `tester.pump(duration)`,
  not `pumpAndSettle()`, while one is on screen.
- One primary (navy) `DmstButton` per view; use `.secondary`, `.tonal` or
  `.text` for the rest.

## Tokens and theme

| What | How |
|---|---|
| Colours | `final t = context.dmst;` then `t.navy`, `t.royal`, `t.electric`, `t.violet`, `t.cyan`, `t.primaryFill` / `t.onPrimaryFill`, `t.accentSoft`, `t.focusRing`, `t.link`, `t.background`, `t.surface`, `t.surfaceRaised`, `t.border`, `t.textPrimary`, `t.textSecondary`, `t.success` / `t.successSoft` (same for `warning`, `danger`, `info`, `neutral`), `t.sidebar`, `t.sidebarText`, `t.sidebarTextMuted`, `t.sidebarActive`, `t.disabledFill`, `t.disabledText`, `t.hover`, `t.skeleton`, `t.isDark`, `t.raisedShadow`, `t.onSoft(color)` |
| Tone | `enum DmstTone { success, warning, danger, info, neutral }` with `tone.color(t)`, `tone.soft(t)`, `tone.onSoft(t)`, `tone.icon` |
| Spacing | `DmstSpacing.xxs 4, xs 8, sm 12, md 16, lg 20, xl 24, xxl 32, xxxl 40, huge 48, giant 64`; `DmstSpacing.v(n)` / `DmstSpacing.h(n)` gaps; `context.pagePadding` |
| Radius | `DmstRadius.xs 6, sm 10, md 12, lg 16, xl 20, pill 999`; `DmstRadius.brXs` ... `brPill` (`BorderRadius`) |
| Type | `DmstTypography.display, headline, title1, title2, title3, body, bodyStrong, label, caption, overline, monoNum, id, button, buttonMedium` (no colour: add `.copyWith(color: t.textPrimary)`). `overline` is only for table headers and form-section eyebrows |
| Breakpoints | `context.isMobile` (<600), `isTablet` (<1024), `isDesktop`, `isWide` (>=600), `isNarrow`, `context.responsive(mobile:, tablet:, desktop:)`; `DmstBreakpoints.sidebar 264, sidebarRail 76, adminContentMax 1440` |
| Motion | `DmstMotion.fast/normal/slow`, `DmstMotion.curve`, `DmstMotion.of(context)` (zero under reduce-motion) |
| Shadow | flat by default; raised items use `t.raisedShadow` |
| Icons | `LucideIcons.x` (re-exported), 20 px in dense UI |

Shared value types:

```dart
DmstOption<T>({
  required T value,
  required String label,
  String? subtitle,
  IconData? icon,
  bool enabled = true,
})
```
`typedef DmstOptionLoader<T> = Future<List<DmstOption<T>>> Function(String query);`

---

## Tables

### DmstDataTable<T>

Admin table: sortable headers, row hover, row tap, selection with select-all,
skeleton rows, empty and error slots, sticky header, horizontal scroll, and
an integrated pagination footer.

```dart
DmstDataTable<T>({
  required List<DmstColumn<T>> columns,
  required List<T> rows,
  Object Function(T row)? rowId,
  DmstSort? sort,
  ValueChanged<DmstSort>? onSortChanged,
  ValueChanged<T>? onRowTap,
  bool selectable = false,
  Set<Object> selectedIds = const <Object>{},
  ValueChanged<Set<Object>>? onSelectionChanged,
  bool loading = false,
  int? skeletonRows,
  String? errorMessage,
  VoidCallback? onRetry,
  Widget? errorState,
  String emptyTitle = 'No records found',
  String? emptyMessage,
  Widget? emptyState,
  int page = 1,
  int pageSize = 20,
  int? total,
  ValueChanged<int>? onPageChanged,
  ValueChanged<int>? onPageSizeChanged,
  List<int> pageSizeOptions = const <int>[10, 20, 50, 100],
  Widget? toolbar,
  double rowHeight = 52,
  bool bordered = true,
})
DmstColumn<T>({
  required String label,
  required DmstCellBuilder<T> cell,
  String? sortKey,
  double? width,
  int flex = 1,
  double minWidth = 120,
  bool numeric = false,
  String? tooltip,
})
DmstColumn<T>.text({
  required String label,
  required String? Function(T row) text,
  String? sortKey,
  double? width,
  int flex = 1,
  double minWidth = 120,
  bool numeric = false,
  String? tooltip,
})
DmstSort(String key, {
  bool ascending = true,
})
```
`typedef DmstCellBuilder<T> = Widget Function(BuildContext context, T row);`

How state flows (the table owns none of it):

- `rows` is the **current page from the server**. Keep `sort`, `page`,
  `pageSize`, `total`, `selectedIds` in your screen state and refetch in the
  callbacks.
- **Sorting**: a column is sortable when it has a `sortKey` and the table has
  `onSortChanged`. Tapping a header calls `onSortChanged(DmstSort(key))`
  (ascending); tapping the sorted column again flips `ascending`. Map to the
  API as `sort: s.key, dir: s.ascending ? asc : desc`. `DmstSort` has value
  equality.
- **Paging**: the footer appears when both `total` and `onPageChanged` are
  set. `onPageChanged` receives the new 1-based page. `onPageSizeChanged` is
  optional (hides "Rows per page" when null); reset `page` to 1 in it and in
  `onSortChanged`.
- **Selection**: `selectable: true` adds the checkbox column. `selectedIds`
  holds `rowId(row)` values (defaults to the row object, so pass `rowId` for
  model classes without `==`). The header checkbox selects or clears the
  current page only; ids from other pages stay in the set. The footer shows
  "n selected".
- **States**, in priority order: `errorMessage != null` shows `errorState`
  or a default `DmstErrorState` with `onRetry`; `loading` with empty `rows`
  shows skeleton rows; `loading` with rows dims them (page change); empty
  `rows` shows `emptyState` or the default (`emptyTitle`, `emptyMessage`).
- **Sizing**: inside a bounded height (`Expanded`, `SizedBox`) the header is
  sticky and rows scroll; with unbounded height (inside a scroll view) the
  table shrink-wraps. Columns with `width` are fixed; the others share spare
  width by `flex` and never go below `minWidth`; when the sum does not fit,
  the table scrolls horizontally.
- Headers render in overline caps (pass sentence-case labels). `numeric: true`
  right-aligns and uses tabular figures (counts and amounts, not IDs). Cell
  text is one line with ellipsis. `toolbar` puts a `DmstFilterBar` inside the
  container; `bordered: false` drops the container when inside a `DmstCard`.


Usage:

```dart
DmstDataTable<Member>(
  toolbar: DmstFilterBar(search: DmstSearchField(onChanged: search)),
  columns: <DmstColumn<Member>>[
    DmstColumn<Member>(
      label: 'Member ID',
      width: 150,
      cell: (context, m) => DmstIdBadge(id: m.id),
    ),
    DmstColumn<Member>.text(label: 'Name', sortKey: 'name', flex: 2, text: (m) => m.name),
    DmstColumn<Member>(
      label: 'Status',
      minWidth: 180,
      cell: (context, m) => DmstStatusChip(m.status),
    ),
    DmstColumn<Member>.text(
      label: 'Members',
      sortKey: 'memberCount',
      numeric: true,
      width: 120,
      text: (m) => '${m.memberCount}',
    ),
  ],
  rows: rows,
  rowId: (m) => m.id,
  sort: sort,
  onSortChanged: (s) => reload(sort: s, page: 1),
  onRowTap: (m) => openMember(m),
  selectable: true,
  selectedIds: selected,
  onSelectionChanged: (ids) => setState(() => selected = ids),
  loading: loading,
  errorMessage: error,
  onRetry: reload,
  emptyTitle: 'No members match these filters',
  emptyMessage: 'Change the search or clear the filters.',
  page: page,
  pageSize: pageSize,
  total: total,
  onPageChanged: (p) => reload(page: p),
  onPageSizeChanged: (n) => reload(pageSize: n, page: 1),
)
```

### DmstPagination

Standalone footer for lists that are not a `DmstDataTable`. Shows
"21–40 of 134", "Rows per page", "Page 2 of 7", previous/next.
`DmstPagination.pageCount(total, pageSize)` gives the page count.

```dart
DmstPagination({
  required int page,
  required int pageSize,
  required int total,
  required ValueChanged<int>? onPageChanged,
  ValueChanged<int>? onPageSizeChanged,
  List<int> pageSizeOptions = const <int>[10, 20, 50, 100],
  Widget? leading,
})
```

Usage:

```dart
DmstPagination(
  page: page,
  pageSize: pageSize,
  total: total,
  onPageChanged: (p) => reload(page: p),
  onPageSizeChanged: (n) => reload(pageSize: n, page: 1),
)
```

### DmstFilterBar, DmstSearchField

Wrap row for a search field, filter controls and trailing actions; stacks on
narrow widths. `DmstSearchField.onChanged` is debounced (350 ms) and fires at
once when cleared.

```dart
DmstFilterBar({
  Widget? search,
  List<Widget> filters = const <Widget>[],
  List<Widget> actions = const <Widget>[],
  double searchWidth = 280,
  double filterWidth = 200,
})
DmstSearchField({
  TextEditingController? controller,
  String hint = 'Search',
  ValueChanged<String>? onChanged,
  ValueChanged<String>? onSubmitted,
  Duration debounce = const Duration(milliseconds: 350),
  bool autofocus = false,
  bool enabled = true,
})
```

Usage:

```dart
DmstFilterBar(
  search: DmstSearchField(hint: 'Search by name or ID', onChanged: search),
  filters: <Widget>[
    DmstDropdown<String>(
      dense: true,
      hint: 'All statuses',
      clearable: true,
      items: statusOptions,
      value: status,
      onChanged: (v) => setState(() => status = v),
    ),
    DmstDateField(dense: true, hint: 'Submitted from', value: from, onChanged: (d) => setState(() => from = d)),
  ],
  actions: <Widget>[
    DmstButton.secondary(label: 'Export to Excel', size: DmstButtonSize.md, onPressed: export),
  ],
)
```

---

## Page structure

### DmstPageHeader

```dart
DmstPageHeader({
  required String title,
  String? subtitle,
  List<DmstBreadcrumb> breadcrumbs = const <DmstBreadcrumb>[],
  List<Widget> actions = const <Widget>[],
  Widget? titleTrailing,
  VoidCallback? onBack,
})
DmstBreadcrumb(String label, {
  VoidCallback? onTap,
})
```

Usage:

```dart
DmstPageHeader(
  breadcrumbs: <DmstBreadcrumb>[
    DmstBreadcrumb('Registrations', onTap: goToList),
    const DmstBreadcrumb('R-00412'),
  ],
  title: 'Registration R-00412',
  subtitle: 'Submitted on 12 Dec 2026, 4:30 PM',
  titleTrailing: const DmstStatusChip('SUBMITTED'),
  onBack: goToList,
  actions: <Widget>[
    DmstButton.secondary(label: 'Request correction', size: DmstButtonSize.md, onPressed: requestCorrection),
    DmstButton(label: 'Approve registration', size: DmstButtonSize.md, onPressed: approve),
  ],
)
```

### DmstSectionHeader

Title with optional eyebrow (`overline`, long forms only) and a trailing text
action shown when `onAction` is set.

```dart
DmstSectionHeader({
  required String title,
  String? overline,
  String? subtitle,
  String actionLabel = 'See all',
  VoidCallback? onAction,
  Widget? trailing,
})
```

Usage:

```dart
DmstSectionHeader(title: 'Recent registrations', actionLabel: 'See all registrations', onAction: goToList)
```

### DmstTabs

Underline tabs. Controlled; render the tab content yourself.

```dart
DmstTabs({
  required List<DmstTab> tabs,
  required int index,
  required ValueChanged<int> onChanged,
})
DmstTab(String label, {
  IconData? icon,
  int? count,
})
```

Usage:

```dart
DmstTabs(
  tabs: const <DmstTab>[DmstTab('Details'), DmstTab('Members', count: 4), DmstTab('History')],
  index: tab,
  onChanged: (i) => setState(() => tab = i),
)
```

### DmstCard

Bordered card, radius 16, padding 16 (mobile) / 20. Not for wrapping tables.
`onTap` makes it tappable; no hover animation.

```dart
DmstCard({
  required Widget child,
  String? title,
  String? subtitle,
  Widget? action,
  EdgeInsetsGeometry? padding,
  VoidCallback? onTap,
  Color? color,
  String? semanticLabel,
})
```

Usage:

```dart
DmstCard(
  title: 'Family',
  subtitle: 'Head of family and contact details',
  action: DmstButton.text(label: 'Edit family', size: DmstButtonSize.sm, onPressed: editFamily),
  child: const DmstDescriptionList(items: <DmstKeyValue>[DmstKeyValue(label: 'District', value: 'Chennai')]),
)
```

### DmstStatCard

KPI tile. Give `onTap` to open the filtered list behind the number.

```dart
DmstStatCard({
  required String label,
  required String value,
  IconData? icon,
  DmstTone tone = DmstTone.info,
  String? delta,
  DmstTone deltaTone = DmstTone.neutral,
  String? subText,
  VoidCallback? onTap,
  bool loading = false,
})
```

Usage:

```dart
DmstStatCard(
  label: 'Awaiting approval',
  value: '128',
  icon: LucideIcons.circleCheck,
  tone: DmstTone.warning,
  delta: '+6',
  deltaTone: DmstTone.warning,
  subText: 'since yesterday',
  loading: loading,
  onTap: goToList,
)
```

### DmstKeyValue, DmstDescriptionList

Label-value rows for detail pages. Missing values render an en dash. The list
is a responsive grid of stacked pairs, or label-left rows with `inline: true`.

```dart
DmstDescriptionList({
  required List<DmstKeyValue> items,
  int columns = 2,
  bool inline = false,
})
DmstKeyValue({
  required String label,
  String? value,
  Widget? child,
  bool copyable = false,
  bool inline = false,
  double labelWidth = 180,
})
```

Usage:

```dart
const DmstDescriptionList(
  columns: 3,
  items: <DmstKeyValue>[
    DmstKeyValue(label: 'Head of family', value: 'Lakshmi Devi'),
    DmstKeyValue(label: 'Mobile number', value: '+91 98765 43210', copyable: true),
    DmstKeyValue(label: 'Family ID', child: DmstIdBadge(id: 'F-00231', label: 'Family ID')),
    DmstKeyValue(label: 'Status', child: DmstStatusChip('VERIFIED')),
  ],
)
```

### DmstListTile, DmstSettingsGroup

```dart
DmstSettingsGroup({
  required List<Widget> children,
  String? title,
  String? footer,
})
DmstListTile({
  required String title,
  String? subtitle,
  IconData? icon,
  Widget? leading,
  String? value,
  Widget? trailing,
  VoidCallback? onTap,
  bool? showChevron,
  bool destructive = false,
  bool enabled = true,
})
```

Usage:

```dart
DmstSettingsGroup(
  title: 'Account',
  children: <Widget>[
    DmstListTile(icon: LucideIcons.bell, title: 'Notifications', value: 'On', onTap: openNotifications),
    DmstListTile(icon: LucideIcons.logOut, title: 'Sign out', destructive: true, onTap: signOut),
  ],
)
```

### DmstStepper

Steps before `current` (0-based) are complete; `DmstStep(error: true)` marks
one as needing attention. Collapses to "Step 2 of 5" when narrow.

```dart
DmstStepper({
  required List<DmstStep> steps,
  required int current,
  ValueChanged<int>? onStepTap,
})
DmstStep(String label, {
  bool error = false,
})
```

Usage:

```dart
DmstStepper(
  steps: const <DmstStep>[DmstStep('Family details'), DmstStep('Members'), DmstStep('Documents'), DmstStep('Review')],
  current: step,
  onStepTap: (i) => setState(() => step = i),
)
```

---

## Status, identity, feedback

### DmstStatusChip

`DmstStatusChip(status)` maps a backend status (any case; `_`, `-`, space or
camelCase separators) to a tone and a sentence-case label.
`DmstStatusChip.describe(status)` returns the same `DmstStatusStyle(tone, label)`
for use elsewhere (e.g. filter option labels).

| Tone | Statuses |
|---|---|
| success | `VERIFIED`, `APPROVED`, `ACTIVE`, `COMPLETED`, `DONE`, `PUBLISHED`, `RESOLVED` |
| warning | `PENDING`, `CORRECTION_REQUESTED` ("Correction requested") |
| danger | `REJECTED`, `FAILED` |
| info | `SUBMITTED`, `RESUBMITTED`, `IN_PROGRESS` ("In progress"), `OPEN` |
| neutral | `DRAFT`, `INACTIVE`, `DISABLED`, `UNVERIFIED` ("Not verified"), `NOT_REQUIRED`, `NOT_STARTED`, `SKIPPED`, `ARCHIVED`, `CLOSED`, and any unknown value (humanised) |

```dart
DmstStatusChip(String status, {
  String? label,
  DmstTone? tone,
  IconData? icon,
})
DmstStatusChip.tone({
  required String label,
  required DmstTone tone,
  IconData? icon,
})
```

Usage:

```dart
Wrap(
  spacing: 8,
  children: <Widget>[
    DmstStatusChip(member.status),
    const DmstStatusChip('PENDING', label: 'Awaiting identity check'),
    const DmstStatusChip.tone(label: 'Head of family', tone: DmstTone.info),
  ],
)
```

### DmstIdBadge

Member ID / Family ID in tabular figures; tapping copies it and shows a
"<label> copied" toast.

```dart
DmstIdBadge({
  required String id,
  String? label,
  bool copyable = true,
  VoidCallback? onCopied,
})
```

Usage:

```dart
const DmstIdBadge(id: 'F-00231', label: 'Family ID')
```

### DmstBadge

```dart
DmstBadge(int count, {
  DmstTone tone = DmstTone.danger,
  bool soft = false,
  int max = 99,
  bool showZero = false,
  String? semanticLabel,
})
DmstBadge.dot({
  DmstTone tone = DmstTone.danger,
  String? semanticLabel,
})
```

Usage:

```dart
const Row(
  mainAxisSize: MainAxisSize.min,
  children: <Widget>[
    DmstBadge(12),
    DmstBadge(128, tone: DmstTone.info, soft: true),
    DmstBadge.dot(tone: DmstTone.success, semanticLabel: 'New'),
  ],
)
```

### DmstAvatar

Initials fallback; `DmstAvatar.initialsOf(name)`.

```dart
DmstAvatar({
  required String name,
  String? imageUrl,
  double size = 40,
})
```

Usage:

```dart
DmstAvatar(name: member.name, imageUrl: member.photoUrl, size: 32)
```

### DmstBanner

```dart
DmstBanner({
  required String message,
  String? title,
  DmstTone tone = DmstTone.info,
  IconData? icon,
  String? actionLabel,
  VoidCallback? onAction,
  VoidCallback? onDismiss,
})
```

Usage:

```dart
DmstBanner(
  tone: DmstTone.warning,
  title: 'Correction requested',
  message: 'The address proof is unreadable. Ask the family to upload a clearer copy.',
  actionLabel: 'Open correction',
  onAction: openCorrection,
  onDismiss: () => setState(() => showBanner = false),
)
```

### showDmstToast

Floating snackbar. `DmstToastKind` is an alias of `DmstTone`.

```dart
void showDmstToast(BuildContext context, String message, {
  DmstToastKind kind = DmstToastKind.info,
  String? actionLabel,
  VoidCallback? onAction,
  Duration duration = const Duration(seconds: 4),
})
```

Usage:

```dart
showDmstToast(context, 'Registration approved', kind: DmstToastKind.success);
showDmstToast(context, 'Member removed', actionLabel: 'Undo', onAction: undoRemove);
```

### confirmDmst, DmstDialog, showDmstDialog

`confirmDmst` always completes with a `DmstConfirmResult` (never null):
`confirmed` is false on cancel or dismiss. `requireReason: true` shows a
required reason field and keeps the confirm button disabled until
`reasonMinLength` characters are typed; `allowReason: true` shows it as
optional. The trimmed text comes back in `result.reason`. `destructive: true`
makes the confirm button danger-coloured and adds a warning icon.

```dart
Future<DmstConfirmResult> confirmDmst(BuildContext context, {
  required String title,
  required String confirmLabel,
  String? message,
  String cancelLabel = 'Cancel',
  bool destructive = false,
  bool requireReason = false,
  bool allowReason = false,
  String reasonLabel = 'Reason',
  String? reasonHint,
  int reasonMinLength = 1,
  int reasonMaxLength = 500,
  IconData? icon,
})
DmstConfirmResult({
  required bool confirmed,
  String? reason,
})
Future<T?> showDmstDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
})
DmstDialog({
  required String title,
  String? message,
  Widget? content,
  List<Widget> actions = const <Widget>[],
  IconData? icon,
  DmstTone tone = DmstTone.info,
  double maxWidth = 480,
  bool showClose = false,
})
```

Usage:

```dart
final DmstConfirmResult r = await confirmDmst(
  context,
  title: 'Reject registration R-00412 for Lakshmi Devi?',
  message: 'The family is told the reason.',
  confirmLabel: 'Reject registration',
  destructive: true,
  requireReason: true,
  reasonMinLength: 5,
);
if (!r.confirmed) return;
await rejectRegistration(reason: r.reason!);
if (context.mounted) showDmstToast(context, 'Registration rejected');
```

Usage:

```dart
final String? choice = await showDmstDialog<String>(
  context: context,
  builder: (context) => DmstDialog(
    title: 'Assign to an officer',
    content: officerPicker,
    showClose: true,
    actions: <Widget>[
      DmstButton(label: 'Assign registration', size: DmstButtonSize.md, onPressed: () => Navigator.of(context).pop('x')),
    ],
  ),
);
```

### DmstEmptyState, DmstErrorState

`compact: true` for use inside cards and tables. `actionLabel` and `onAction`
go together.

```dart
DmstEmptyState({
  required String title,
  String? message,
  IconData icon = LucideIcons.inbox,
  String? actionLabel,
  VoidCallback? onAction,
  IconData? actionIcon,
  bool compact = false,
})
DmstErrorState({
  required String message,
  String? title,
  VoidCallback? onRetry,
  String retryLabel = 'Try again',
  IconData icon = LucideIcons.circleAlert,
  bool compact = false,
})
```

Usage:

```dart
DmstEmptyState(
  title: 'No drafts yet',
  message: 'Registrations started but not submitted appear here.',
  actionLabel: 'Start registration',
  onAction: startRegistration,
)
```

Usage:

```dart
DmstErrorState(message: 'The registrations could not be loaded. Check your connection.', onRetry: reload)
```

### DmstLoading, DmstSkeleton, DmstShimmer, DmstSpinner

`enum DmstLoadingVariant { list, lines, cards }`. Compose custom skeletons
from `DmstSkeleton` blocks inside one `DmstShimmer`.

```dart
DmstLoading({
  DmstLoadingVariant variant = DmstLoadingVariant.list,
  int rows = 4,
  String semanticLabel = 'Loading',
  EdgeInsetsGeometry padding = EdgeInsets.zero,
})
DmstSkeleton({
  double? width,
  double height = 14,
  double radius = DmstRadius.xs,
})
DmstSkeleton.circle({
  double size = 40,
})
DmstShimmer({
  required Widget child,
})
DmstSpinner({
  double size = 24,
  String semanticLabel = 'Loading',
})
```

Usage:

```dart
loading ? const DmstLoading(variant: DmstLoadingVariant.lines, rows: 6) : content
```

Usage:

```dart
const DmstShimmer(
  child: Row(children: <Widget>[DmstSkeleton.circle(size: 32), SizedBox(width: 12), DmstSkeleton(width: 160)]),
)
```

---

## Form controls

All fields put the label above, and share `label`, `hint`, `helperText`,
`errorText`, `enabled`, `required` (asterisk), `optional` ("(optional)") and,
inside a `Form`, `validator`. Lay them out with `DmstFormSection`.

### DmstFormSection, DmstFormGrid, DmstFormSpan

Responsive grid: 1 column under 560 px of available width, at most 2 under
880 px, otherwise `columns` (1 to 4). Wrap a child in `DmstFormSpan(span: 2)`
or `DmstFormSpan.full` to span columns.

```dart
DmstFormSection({
  required List<Widget> children,
  String? title,
  String? description,
  int columns = 2,
  Widget? trailing,
})
DmstFormGrid({
  required List<Widget> children,
  int columns = 2,
  double spacing = DmstSpacing.md,
  double runSpacing = DmstSpacing.md,
})
DmstFormSpan({
  int span = 2,
  required Widget child,
})
DmstFormSpan.full({
  required Widget child,
})
```

Usage:

```dart
DmstFormSection(
  title: 'Head of family',
  description: 'As printed on the identity document.',
  columns: 3,
  children: <Widget>[
    DmstTextField(label: 'Full name', required: true, controller: nameController),
    const DmstPhoneField(required: true),
    DmstDateField(label: 'Date of birth', value: dob, onChanged: (d) => setState(() => dob = d)),
    DmstFormSpan.full(child: DmstTextArea(label: 'Notes', optional: true, controller: notesController)),
  ],
)
```

### DmstTextField, DmstPhoneField, DmstTextArea

`DmstTextField` handles multi-line through `minLines`/`maxLines`;
`DmstTextArea` is the preset (4 to 8 lines, counter when `maxLength` is set).

```dart
DmstTextField({
  TextEditingController? controller,
  String? initialValue,
  String? label,
  String? hint,
  String? helperText,
  String? errorText,
  String? prefixBox,
  IconData? prefixIcon,
  Widget? suffix,
  bool password = false,
  int? maxLength,
  bool showCounter = false,
  bool readOnly = false,
  bool enabled = true,
  bool required = false,
  bool optional = false,
  TextInputType? keyboardType,
  TextInputAction? textInputAction,
  TextCapitalization textCapitalization = TextCapitalization.none,
  List<TextInputFormatter>? inputFormatters,
  Iterable<String>? autofillHints,
  FormFieldValidator<String>? validator,
  AutovalidateMode? autovalidateMode,
  ValueChanged<String>? onChanged,
  ValueChanged<String>? onSubmitted,
  FormFieldSetter<String>? onSaved,
  VoidCallback? onTap,
  FocusNode? focusNode,
  bool autofocus = false,
  int? maxLines = 1,
  int? minLines,
  TextStyle? style,
})
DmstPhoneField({
  TextEditingController? controller,
  String? initialValue,
  String? label = 'Mobile number',
  String? hint = 'Enter mobile number',
  String countryCode = '+91',
  int maxDigits = 10,
  String? helperText,
  String? errorText,
  bool enabled = true,
  bool readOnly = false,
  bool required = false,
  FormFieldValidator<String>? validator,
  AutovalidateMode? autovalidateMode,
  ValueChanged<String>? onChanged,
  ValueChanged<String>? onSubmitted,
  TextInputAction? textInputAction,
  FocusNode? focusNode,
  bool autofocus = false,
})
DmstTextArea({
  TextEditingController? controller,
  String? initialValue,
  String? label,
  String? hint,
  String? helperText,
  String? errorText,
  int minLines = 4,
  int maxLines = 8,
  int? maxLength,
  bool readOnly = false,
  bool enabled = true,
  bool required = false,
  bool optional = false,
  FormFieldValidator<String>? validator,
  AutovalidateMode? autovalidateMode,
  ValueChanged<String>? onChanged,
  FormFieldSetter<String>? onSaved,
  FocusNode? focusNode,
  bool autofocus = false,
})
```

Usage:

```dart
Column(
  children: <Widget>[
    DmstTextField(label: 'Email', hint: 'name@example.org', keyboardType: TextInputType.emailAddress, errorText: emailError),
    const DmstTextField(label: 'Password', password: true),
    DmstPhoneField(controller: phoneController, required: true),
    DmstTextArea(label: 'Reason for correction', maxLength: 500, controller: notesController),
  ],
)
```

### DmstDropdown<T>

Single choice from a short fixed list. Overlay on wide layouts, bottom sheet
on narrow. `onChanged` receives null when cleared.

```dart
DmstDropdown<T>({
  required List<DmstOption<T>> items,
  required T? value,
  required ValueChanged<T?>? onChanged,
  String? label,
  String? hint = 'Select',
  String? helperText,
  String? errorText,
  bool enabled = true,
  bool required = false,
  bool optional = false,
  bool clearable = false,
  bool dense = false,
  IconData? prefixIcon,
  FormFieldValidator<T>? validator,
  AutovalidateMode? autovalidateMode,
})
```

Usage:

```dart
DmstDropdown<String>(
  label: 'District',
  hint: 'Select district',
  items: const <DmstOption<String>>[
    DmstOption<String>(value: 'CHN', label: 'Chennai'),
    DmstOption<String>(value: 'CBE', label: 'Coimbatore'),
  ],
  value: district,
  onChanged: (v) => setState(() => district = v),
  validator: (v) => v == null ? 'Select a district.' : null,
)
```

### DmstSearchSelect<T>

Searchable single choice. Give **either** `options` (filtered locally by label
and subtitle) **or** `loader` (async, debounced 300 ms; called with `''` when
opened). Shows loading, error-with-retry and empty states. With `loader`,
pass `valueLabel` for a value that came from the server so the field can show
its label; a value the user just picked is remembered automatically.
`onOptionSelected` reports the whole option (label included).

```dart
DmstSearchSelect<T>({
  required T? value,
  required ValueChanged<T?>? onChanged,
  List<DmstOption<T>>? options,
  DmstOptionLoader<T>? loader,
  String? valueLabel,
  ValueChanged<DmstOption<T>?>? onOptionSelected,
  String? label,
  String? hint = 'Select',
  String searchHint = 'Search',
  String emptyText = 'No matches found',
  String? helperText,
  String? errorText,
  bool enabled = true,
  bool required = false,
  bool optional = false,
  bool clearable = false,
  bool dense = false,
  IconData? prefixIcon,
  FormFieldValidator<T>? validator,
  AutovalidateMode? autovalidateMode,
})
```

Usage:

```dart
DmstSearchSelect<int>(
  label: 'Assigned officer',
  hint: 'Select officer',
  searchHint: 'Search officers',
  loader: (query) async => (await searchOfficers(query))
      .map((o) => DmstOption<int>(value: o.id, label: o.name, subtitle: o.district))
      .toList(),
  value: officerId,
  valueLabel: officerName,
  clearable: true,
  onChanged: (v) => setState(() => officerId = v),
  onOptionSelected: (o) => officerName = o?.label,
)
```

### DmstDateField

Opens the themed Material date picker. Shows "12 Dec 2026"
(`DmstDateField.format(date)`); override with `formatter`.

```dart
DmstDateField({
  required DateTime? value,
  required ValueChanged<DateTime?>? onChanged,
  String? label,
  String? hint = 'Select date',
  String? helperText,
  String? errorText,
  DateTime? firstDate,
  DateTime? lastDate,
  bool enabled = true,
  bool required = false,
  bool optional = false,
  bool clearable = false,
  bool dense = false,
  String Function(DateTime date)? formatter,
  FormFieldValidator<DateTime>? validator,
  AutovalidateMode? autovalidateMode,
})
```

Usage:

```dart
DmstDateField(
  label: 'Date of birth',
  value: dob,
  lastDate: DateTime.now(),
  clearable: true,
  onChanged: (d) => setState(() => dob = d),
)
```

### DmstCheckbox, DmstSwitch

Use `label` or `richLabel` (inline tappable links), not both.

```dart
DmstCheckbox({
  required bool value,
  required ValueChanged<bool>? onChanged,
  String? label,
  List<DmstTextSpan>? richLabel,
  String? subtitle,
  String? errorText,
  String? semanticLabel,
})
DmstSwitch({
  required bool value,
  required ValueChanged<bool>? onChanged,
  String? label,
  List<DmstTextSpan>? richLabel,
  String? subtitle,
  String? semanticLabel,
})
DmstRichText(List<DmstTextSpan> spans, {
  TextStyle? style,
  TextAlign textAlign = TextAlign.start,
  Color? linkColor,
})
DmstTextSpan(String text, {
  VoidCallback? onTap,
  bool bold = false,
})
DmstTextSpan.link(String text, {
  required VoidCallback onTap,
})
```

Usage:

```dart
DmstCheckbox(
  value: agree,
  richLabel: <DmstTextSpan>[
    const DmstTextSpan('I agree to the '),
    DmstTextSpan.link('Terms of membership', onTap: openTerms),
  ],
  errorText: agree ? null : 'Accept the terms to continue.',
  onChanged: (v) => setState(() => agree = v),
)
```

Usage:

```dart
DmstSwitch(
  value: alerts,
  label: 'Email alerts',
  subtitle: 'Send an email when a registration is assigned.',
  onChanged: (v) => setState(() => alerts = v),
)
```

### DmstRadioGroup<T>, DmstSegmented<T>

```dart
DmstRadioGroup<T>({
  required List<DmstOption<T>> options,
  required T? value,
  required ValueChanged<T>? onChanged,
  String? label,
  Axis direction = Axis.vertical,
  String? helperText,
  String? errorText,
  bool required = false,
  bool optional = false,
})
DmstSegmented<T>({
  required List<DmstOption<T>> segments,
  required T? value,
  required ValueChanged<T>? onChanged,
  String? label,
  bool expanded = false,
})
```

Usage:

```dart
DmstRadioGroup<String>(
  label: 'Gender',
  direction: Axis.horizontal,
  options: const <DmstOption<String>>[
    DmstOption<String>(value: 'F', label: 'Female'),
    DmstOption<String>(value: 'M', label: 'Male'),
  ],
  value: gender,
  onChanged: (v) => setState(() => gender = v),
)
```

Usage:

```dart
DmstSegmented<String>(
  segments: const <DmstOption<String>>[
    DmstOption<String>(value: 'all', label: 'All'),
    DmstOption<String>(value: 'mine', label: 'Assigned to me'),
  ],
  value: scope,
  onChanged: (v) => setState(() => scope = v),
)
```

### DmstFileUploadField

Display only: it shows the file name, progress and errors, and calls `onPick`.
The app opens its own file picker there and feeds the result back through
`fileName`, `fileInfo`, `progress` (0 to 1 while uploading, else null) and
`errorText`. Picking and removing are blocked while `progress` is set.
`onView` turns the file name into a link.

```dart
DmstFileUploadField({
  required VoidCallback? onPick,
  String? label,
  String? fileName,
  String? fileInfo,
  double? progress,
  String? errorText,
  String? helperText,
  String placeholder = 'No file chosen',
  String pickLabel = 'Choose file',
  String replaceLabel = 'Replace',
  VoidCallback? onRemove,
  VoidCallback? onView,
  bool enabled = true,
  bool required = false,
  bool optional = false,
})
```

Usage:

```dart
DmstFileUploadField(
  label: 'Address proof',
  helperText: 'PDF or JPG, up to 5 MB.',
  required: true,
  fileName: fileName,
  fileInfo: fileInfo,
  progress: uploadProgress,
  errorText: uploadError,
  onPick: pickAndUpload,
  onRemove: () => setState(() => fileName = null),
  onView: openFile,
)
```

---

## Buttons and menus

### DmstButton, DmstLink, DmstIconButton

`enum DmstButtonVariant { primary, secondary, tonal, text, danger, dangerOutline }`,
`enum DmstButtonSize { lg (52), md (44), sm (36) }`. `onPressed: null`
disables; `loading: true` shows a spinner and blocks taps. `dangerOutline`
has no named constructor: use `variant:`. `DmstIconButton` requires a
`tooltip` (it is the accessibility label).

```dart
DmstButton({
  required String label,
  required VoidCallback? onPressed,
  DmstButtonVariant variant = DmstButtonVariant.primary,
  DmstButtonSize size = DmstButtonSize.lg,
  IconData? icon,
  IconData? trailingIcon,
  bool loading = false,
  bool fullWidth = false,
  String? tooltip,
  FocusNode? focusNode,
  bool autofocus = false,
})
DmstButton.secondary({
  required String label,
  required VoidCallback? onPressed,
  DmstButtonSize size = DmstButtonSize.lg,
  IconData? icon,
  IconData? trailingIcon,
  bool loading = false,
  bool fullWidth = false,
  String? tooltip,
  FocusNode? focusNode,
  bool autofocus = false,
})
DmstLink(String text, {
  required VoidCallback? onTap,
  TextStyle? style,
})
DmstIconButton({
  required IconData icon,
  required String tooltip,
  required VoidCallback? onPressed,
  double size = 40,
  double iconSize = 20,
  Color? color,
  bool bordered = false,
})
```
`DmstButton.tonal`, `DmstButton.text` (default size `md`) and
`DmstButton.danger` take the same parameters as `DmstButton.secondary`.


Usage:

```dart
Wrap(
  spacing: 8,
  children: <Widget>[
    DmstButton(label: 'Save changes', loading: saving, onPressed: save),
    DmstButton.secondary(label: 'Cancel', onPressed: cancel),
    DmstButton(label: 'Remove member', variant: DmstButtonVariant.dangerOutline, size: DmstButtonSize.md, onPressed: remove),
    DmstLink('Forgot password?', onTap: forgot),
    DmstIconButton(icon: LucideIcons.pencil, tooltip: 'Edit member', onPressed: edit),
  ],
)
```

### DmstMenuButton<T>

Popup menu: icon-only by default (row actions), or an outlined button when
`label` is given. Give row menus a specific `tooltip`.

```dart
DmstMenuButton<T>({
  required List<DmstMenuItem<T>> items,
  required ValueChanged<T> onSelected,
  String tooltip = 'More actions',
  IconData icon = LucideIcons.ellipsisVertical,
  String? label,
  bool enabled = true,
})
DmstMenuItem<T>({
  required T value,
  required String label,
  IconData? icon,
  bool destructive = false,
  bool enabled = true,
  bool dividerBefore = false,
})
```

Usage:

```dart
DmstMenuButton<String>(
  tooltip: 'Actions for ${member.id}',
  items: const <DmstMenuItem<String>>[
    DmstMenuItem<String>(value: 'open', label: 'Open member', icon: LucideIcons.eye),
    DmstMenuItem<String>(value: 'remove', label: 'Remove member', destructive: true, dividerBefore: true),
  ],
  onSelected: (action) => handle(action, member),
)
```

---

## Content

### DmstMarkdown

CMS content. Raw HTML is stripped (`DmstMarkdown.stripHtml`), links reach
`onTapLink` only for http, https, mailto and tel, images load only over
http(s).

```dart
DmstMarkdown(String data, {
  ValueChanged<Uri>? onTapLink,
  bool selectable = false,
})
```

Usage:

```dart
DmstMarkdown(page.body, onTapLink: openUri)
```

### DmstNetworkImage

Cached image with a skeleton placeholder and an icon fallback for a null,
empty or failing URL.

```dart
DmstNetworkImage({
  required String? url,
  double? width,
  double? height,
  BoxFit fit = BoxFit.cover,
  BorderRadius borderRadius = DmstRadius.brMd,
  String? semanticLabel,
  IconData fallbackIcon = LucideIcons.imageOff,
  Map<String, String>? httpHeaders,
})
```

Usage:

```dart
DmstNetworkImage(url: member.photoUrl, width: 160, height: 100, semanticLabel: 'Photo of ${member.name}')
```

### Lower-level pieces

`DmstFieldLabel` / `DmstLabeled` (label above any custom field) and
`DmstStateLayout` (the centred layout behind the empty and error states) are
exported for building custom controls in the same style.

```dart
DmstLabeled({
  required String? label,
  required Widget child,
  bool required = false,
  bool optional = false,
  bool enabled = true,
})
DmstFieldLabel(String label, {
  bool required = false,
  bool optional = false,
  bool enabled = true,
})
DmstStateLayout({
  required IconData icon,
  required Color iconColor,
  required Color iconFill,
  String? title,
  String? message,
  Widget? action,
  bool compact = false,
})
```
