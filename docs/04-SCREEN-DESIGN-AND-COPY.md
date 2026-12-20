# 04 — Screen design and copy rules (admin portal)

`02-DESIGN-SYSTEM.md` is the client-approved visual direction: palette, fonts,
radii, components and layout come from there and are not up for redesign. This
document covers what that spec leaves open. Where the two disagree, 02 wins.

The subject is a membership registry: families and members apply, officers
verify, approve and onboard them. The people using the admin are registration
and approval officers working through queues all day. Every screen's job is to
let them find a record, understand its state and act on it quickly.

## Structure

- Structure is information. A border, divider, number or label must tell the
  officer something. Number things only when they are a real sequence (the
  registration steps, the approval workflow, the onboarding checklist).
- Do not chop every page into identical cards. Tables sit directly on the page
  surface inside one bordered container. Detail pages use a main column and a
  narrower side column, not a grid of equal cards.
- Do not put a label above content that already explains itself. A page title
  does not need an eyebrow above it. Use the `overline` style only where 02
  specifies it (table headers, section eyebrows in long forms).
- Spend emphasis in one place per screen: the dashboard's work queue, a
  record's status and next action, a form's primary button. Everything else
  stays quiet. One primary (navy) button per view.
- KPI tiles are for numbers an officer acts on (pending verification, awaiting
  approval, corrections due). Each one links to the filtered list behind it.
  No decorative totals, no gradient washes.
- Left-align text and numbers-as-identifiers; right-align numeric amounts and
  counts in tables. Keep paragraph text under about 80 characters per line.
- Violet and cyan stay rare, per 02. Never use every accent on one screen.

## Motion

- Motion answers an action: a drawer opening, a row saving, a status changing.
  150–250 ms ease-out, per 02.
- No entrance animations on sections, no hover effects on every card, no
  looping decoration. Respect reduce-motion.

## Copy

- Name things as officers know them: "Registrations", "Families", "Approvals",
  "Corrections". Never surface system terms (IDs of enums, "payload", "entity",
  "config", route names).
- Sentence case everywhere: titles, buttons, column headers, menu items.
- Buttons say what happens: "Approve registration", "Request correction",
  "Save changes", "Export to Excel". Never "Submit", "OK" or "Confirm" alone.
- An action keeps one name through the flow. A button "Publish" opens a dialog
  titled "Publish this page?" and ends with the toast "Page published".
- Errors state what went wrong and what to do, in the product's voice. No
  apology, no "Oops", no "Something went wrong" when the cause is known.
  Example: "This mobile number is already registered to family F-00231. Open
  that family or use a different number."
- Empty states invite the next action. "No drafts yet. Registrations started
  but not submitted appear here." plus the relevant button when the user has
  permission.
- Destructive and irreversible actions name the record in the confirmation:
  "Reject registration R-00412 for Lakshmi Devi?" and require the reason where
  the API requires one.
- Status is always text plus colour (02 section 9). Use the same status words
  the member sees in the app.
- No filler: no "Welcome to…", no "Easily manage…", no marketing tone. One job
  per sentence, plain verbs.
- Do not join meta strings with middle dots, do not append arrows to links or
  buttons, do not use a monospace font for data labels (02 specifies Inter
  tabular figures for IDs and numbers).
- Dates read "12 Dec 2026, 4:30 PM". Member and Family IDs always use the ID
  badge so they can be copied.

## Self-check before a screen is done

1. Can an officer tell the record's state and the next action in two seconds?
2. Is there exactly one primary action, named for what it does?
3. Do loading, empty, error and no-permission states each say something useful?
4. Does it work at 1024 px wide and with the sidebar collapsed, with visible
   keyboard focus on every control?
5. Remove one thing that is only decoration.
