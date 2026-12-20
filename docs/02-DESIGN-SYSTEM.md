# 02 — Design System: Midnight Sapphire

One design system serves both the member Android app and the Flutter Web admin
portal. It is implemented once, in `packages/dmst_ui`, and both apps import it.
Nothing in either app may hard-code a colour, radius, font size or spacing value
that this package defines.

## 1. Reference screen (approved by the client)

The client supplied a login screen as the visual reference. Every screen should
read as part of the same product:

- White page, generous side padding (24 px), content centred in a column.
- **Logo tile:** 72×72 Midnight Navy rounded square (radius 18) with a white,
  thin-stroke "users" outline icon. In production the tile shows the CMS logo;
  the icon tile is the fallback when no logo is published.
- **Title** "Welcome Back": Manrope ExtraBold, 26 px, primary text colour.
  **Subtitle** "Sign in to continue.": 14 px, secondary text colour.
- **Field labels sit above fields**, 13 px SemiBold, primary text colour.
- **Inputs:** white fill, 1 px border `#E4EAF3`, radius 12, height 52, 16 px
  horizontal padding, placeholder in secondary text colour. Focus: 1.5 px Royal
  Blue border plus a soft blue focus ring.
- **Mobile field:** a separate "+91" prefix box (same border and radius, 64 px
  wide) followed by the number field, 8 px apart.
- **Password field:** trailing eye icon toggles visibility.
- **Checkbox:** navy fill with rounded corners (radius 5); inline links are
  underlined, SemiBold, primary text colour.
- **Primary button:** full width, height 52, radius 12, Midnight Navy fill,
  white Manrope Bold 16 px label.
- **Text links** ("Forgot Password?", "Create an account"): underlined, navy,
  SemiBold.
- **Divider with "OR"**: hairline border colour with a centred 12 px caption.
- **Secondary button** ("Continue with Google"): full width, height 52,
  radius 12, white fill, 1 px navy border, navy label.

## 2. Colour tokens

### Brand palette (fixed)

| Token | Hex | Use |
|---|---|---|
| `navy` Midnight Navy | `#101B3A` | Navigation surfaces, primary buttons, logo tile, sidebar |
| `royal` Royal Blue | `#2864F0` | Interactive accent: focus, selected tab, progress, toggles, links in body copy, chart series 1 |
| `electric` Electric Blue | `#397BFF` | Hover/pressed states of blue elements; primary button fill in dark mode |
| `violet` Premium Violet | `#7558D8` | Secondary accent only: chart series 2, rare highlight badges |
| `cyan` Soft Cyan | `#43C6D9` | Selective highlight only: "new" dots, info accents, chart series 3 |
| `background` | `#F5F7FC` | App/page background |
| `surface` | `#FFFFFF` | Cards, inputs, sheets, tables |
| `textPrimary` | `#17233C` | Headings and body |
| `textSecondary` | `#68748A` | Supporting text, placeholders, captions |
| `border` | `#E4EAF3` | Hairlines, input and card borders |

Rule: navy for navigation and primary actions (per the reference screen), blue
for interaction feedback, cyan and violet sparingly. Never put every accent on
one screen.

### Semantic colours

| Token | Light | Dark | Use |
|---|---|---|---|
| `success` | `#16865A` | `#3CCB8C` | Approved, verified, completed |
| `warning` | `#B7791F` | `#F0B54A` | Pending, correction requested |
| `danger` | `#D23F3F` | `#F06A6A` | Rejected, errors, destructive actions |
| `info` | `#2864F0` | `#6E9BFF` | Submitted, informational |
| `neutral` | `#68748A` | `#9AA6BF` | Draft, not started |

Each semantic colour also has a `…Soft` background tint (the colour at 10–12 %
opacity over the surface) used by status chips and banners.

### Dark theme

| Token | Hex |
|---|---|
| background | `#0B1226` |
| surface | `#121B33` |
| surfaceRaised | `#18233F` |
| border | `#26324F` |
| textPrimary | `#E8ECF5` |
| textSecondary | `#9AA6BF` |
| primary button fill | `#397BFF` (Electric Blue; navy would vanish) |
| sidebar | `#0E1630` |

Brand colours configured in the CMS (primary, secondary, accent) override
`navy`, `royal` and `violet` at runtime through `DmstTheme.build(brand:)`. The
override must keep WCAG AA contrast for text on buttons; the theme builder
picks white or navy label text by luminance.

## 3. Typography

Bundled fonts (no runtime download): **Manrope** 500/600/700/800 for display
and headings, **Inter** 400/500/600/700 for body, labels, tables and numbers.

| Style | Font | Size / line | Weight | Use |
|---|---|---|---|---|
| display | Manrope | 32 / 40 | 800 | Splash, hero numbers |
| headline | Manrope | 26 / 34 | 800 | Screen titles ("Welcome Back") |
| title1 | Manrope | 20 / 28 | 700 | Section titles, page titles in admin |
| title2 | Manrope | 17 / 24 | 700 | Card titles |
| title3 | Inter | 15 / 22 | 600 | List item titles |
| body | Inter | 15 / 22 (mobile), 14 / 21 (web) | 400 | Body copy |
| bodyStrong | Inter | same | 600 | Emphasis |
| label | Inter | 13 / 18 | 600 | Field labels, buttons small |
| caption | Inter | 12 / 16 | 500 | Meta text, helper text |
| overline | Inter | 11 / 14, +0.8 tracking, caps | 700 | Section eyebrows, table headers |
| mono-num | Inter with tabular figures | — | 600 | IDs, KPI numbers, table numbers |

Member ID and Family ID always render with tabular figures and slight
letter-spacing (0.3) so they are easy to read aloud.

## 4. Spacing, radius, elevation

- **Spacing scale (4-pt):** 4, 8, 12, 16, 20, 24, 32, 40, 48, 64. Screen side
  padding 20–24 on mobile; admin content padding 28 on desktop, 16 on narrow.
- **Radius:** `xs 6` (chips, checkbox 5), `sm 10`, `md 12` (inputs, buttons),
  `lg 16` (cards), `xl 20` (bottom sheets, hero cards), `pill 999`.
- **Elevation:** flat by default. Cards use a 1 px border, not shadow. Raised
  items (menus, dialogs, sticky bars) use one soft shadow:
  `0 8 24 rgba(16,27,58,0.08)`. No glassmorphism, no heavy gradients. The only
  gradient allowed is the splash/hero navy→royal at a shallow angle.

## 5. Icons

Thin-stroke outline icons (Lucide family, `lucide_icons_flutter`), 20 px in
dense UI, 22–24 px in navigation. One icon family across the product. Filled
variants only for the selected bottom-navigation tab.

## 6. Components (all in `dmst_ui`)

| Component | Variants / notes |
|---|---|
| `DmstButton` | primary (navy fill), secondary (outline), tonal (blue soft fill), text, danger, danger-outline; sizes lg 52 / md 44 / sm 36; loading state replaces label with spinner and blocks taps; optional leading icon; full-width flag |
| `DmstTextField` | label above, hint, helper, error text, prefix box (e.g. "+91"), trailing action, password visibility toggle, character counter, read-only, disabled |
| `DmstDropdown` / `DmstSearchSelect` | label above; searchable bottom sheet on mobile, overlay on web; empty and loading states |
| `DmstDateField` | opens Material date picker themed to the system |
| `DmstCheckbox`, `DmstSwitch`, `DmstRadioGroup`, `DmstSegmented` | navy/blue themed, rich-text labels with tappable links |
| `DmstCard` | border card, radius 16, padding 16/20; header with title, optional action |
| `DmstStatCard` | KPI: label, big number, delta or sub-text, icon chip, tap target |
| `DmstStatusChip` | maps status → semantic colour + label; never colour alone (always text) |
| `DmstIdBadge` | Member ID / Family ID with copy action |
| `DmstSectionHeader` | overline + title + optional "See all" |
| `DmstEmptyState`, `DmstErrorState`, `DmstLoading` (skeleton shimmer) | every list and page uses these |
| `DmstBanner` | inline info/success/warning/danger message with optional action |
| `DmstToast` | `showDmstToast(context, message, kind)` — floating snackbar |
| `DmstDialog` | `confirmDmst(...)` for confirmations; destructive variant requires typed reason when configured |
| `DmstDataTable` | admin tables: sortable headers, row hover, pagination footer, selection, loading skeleton rows, empty state, sticky header, horizontal scroll on narrow widths |
| `DmstStepper` | registration wizard progress (numbered steps, current/complete/error) |
| `DmstListTile` / `DmstSettingsGroup` | profile and settings lists |
| `DmstAvatar` | initials fallback, image when available |
| `DmstMarkdown` | safe Markdown renderer (no HTML) for CMS content |
| `DmstNetworkImage` | cached, with placeholder and error fallback |
| `DmstPageHeader` (web) | breadcrumbs, title, subtitle, actions |

## 7. Layout

- **Member app:** max content width 560 on tablets; bottom navigation with four
  items (Home, Services, Registration, Profile), 64 px tall, selected item in
  navy with a soft blue pill behind the icon.
- **Admin web:** navy sidebar 264 px (collapsible to 76 px icon rail), white top
  bar 64 px with search, notifications and profile menu; breadcrumbs under the
  top bar; content max width 1440. Below 1024 px the sidebar becomes a drawer.

## 8. Motion

Purposeful only: 150–250 ms ease-out for state changes, a 600 ms logo fade/scale
on splash, page transitions from the platform defaults. Respect the platform
"reduce motion" setting.

## 9. Accessibility

- Text contrast ≥ 4.5:1 (AA); large text ≥ 3:1.
- Touch targets ≥ 48×48 on mobile.
- Every icon-only button has a tooltip/semantic label.
- Status is never conveyed by colour alone.
- Supports system text scaling up to 1.3× without clipping.
