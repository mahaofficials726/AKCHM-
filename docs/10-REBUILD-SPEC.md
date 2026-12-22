# 10 — Admin panel rebuild: Next.js + NestJS (authoritative spec)

The client's "Admin panel — final approved development requirements" (14 Dec
2026) replace earlier admin scope. The user chose to rebuild on the approved
stack. This file is the single contract for every agent working on the rebuild.

## Stack and layout

| Part | Path | Tech | Dev port |
|---|---|---|---|
| API server | `DMST/server` | NestJS 11 + TypeScript, Prisma 6, PostgreSQL | 4100 |
| Admin web | `DMST/web` | Next.js (App Router) + React + TypeScript, Tailwind CSS | 3100 |
| Database | PostgreSQL on localhost:5432, NEW database `dmst_v2` | | |

- The old Fastify `DMST/backend`, Flutter `DMST/apps/admin` and `DMST/packages/*`
  are retired but MUST NOT be deleted or edited. The old `dmst` database is left
  untouched. Read `DMST/backend` freely and port its working logic (auth,
  sessions, refresh rotation, ID generation, review state machine, Aadhaar
  hashing, audit, exports) instead of reinventing it.
- Copy `DMST/backend/prisma/schema.prisma` to `DMST/server/prisma/schema.prisma`
  as the starting point, then change it as below. Credentials: reuse the
  Postgres user/password from `DMST/backend/.env`, database name `dmst_v2`.

## The 22 registration fields (client proposal, section 3.1)

| # | Field | Storage / rules |
|---|---|---|
| 1 | Sl No. | `Member.serialNo` Int, unique, auto-assigned from a sequence on creation (application time) |
| 2 | Name | `fullName`, required |
| 3 | Father / Husband name | `fatherOrHusbandName`, required |
| 4 | Phone No. | `mobile`, 10-digit Indian mobile (6–9 start), required for head, optional for others; not unique |
| 5 | Aadhaar No. | 12 digits + Verhoeff check. Store keyed hash (dup detection + exact search) + last 4 + AES-256-GCM encrypted full value. Full value shown only with `*.viewSensitive` |
| 6 | Gender | master option GENDER: Male / Female / Other |
| 7 | Caste | master option CASTE: Channa Dasar, Holeya Dasar, Mala Dasari, Holeya Dasari |
| 8 | Native place | district, taluk, gram panchayat, village (cascading, location master) |
| 9 | Present residential place | district, taluk, gram panchayat, village (cascading) |
| 10 | Unique ID | `memberCode`, format `DIST-TALU-0000-00` e.g. `BENG-ANEK-0001-01`. Issued ONLY when the application is approved (requirement 3). Before that the record shows its application number |
| 11 | DOB / Age | `dateOfBirth` required; age always computed, never stored |
| 12 | Gotra / Bedagu | free text |
| 13 | Qualification | master option EDUCATION (dropdown, with "Other" + text) |
| 14 | Job | master option OCCUPATION: Govt, Public Sector, Private Sector, Agriculturist, Retired, Others |
| 15 | Marital status | Married / Unmarried |
| 16 | Date of marriage | date, required only when Married, cleared otherwise |
| 17 | Agriculture land | boolean |
| 18 | Own site | boolean |
| 19 | Own building | boolean |
| 20 | RD No. | text |
| 21 | Postal address | text |
| 22 | Remarks | text |

Plus non-numbered: family link, relationship to family head, isHead, photo (optional upload).

## Decisions taken (flag in final report; client can change)

- **Unique ID basis:** the family's PRESENT residential district and taluk (proposal leaves it open). District and taluk carry a 4-letter `code`. Family serial is sequential per taluk (4 digits, no duplicates, transaction-safe); member number is per family (2 digits) and never reused. IDs never change once issued.
- **Family ID** = `DIST-TALU-0000` issued when the family's first member is approved. Family serial number = the 4-digit part.
- **Approval flow:** statuses `DRAFT` → `PENDING` → `APPROVED` | `REJECTED` | `CORRECTION_REQUESTED` (→ resubmit → `PENDING`). Every transition is a row in approval history with reviewer, date, reason.
- **Direct approval:** an admin registration by a user holding `registrations.directApproval` is created already approved (history records it). Everyone else's goes to Approvals.
- **Member authorized status** (requirement 4, "change authorized status"): `ACTIVE` / `INACTIVE` on approved members; archive is a separate soft-delete flag (`archivedAt`). Archived members are hidden from lists unless a filter asks for them.
- **One registration service:** admin and the future Android app call the same NestJS service and tables. `channel` = ADMIN | APP. No separate admin structure.
- **Settings scope** is exactly: logo, social links (platform, URL, enabled, order), footer text, postal address. Stored in PostgreSQL; served publicly at `GET /api/v1/public/organization` for web and mobile.
- **Location master** (districts, taluks, GPs, villages) is required by fields 8–9 and proposal 5.5. It lives inside Settings as a second tab "Locations" — the only addition to Settings. Seed all 31 Karnataka districts with their taluks (real names, 4-letter codes); GPs/villages: seed a realistic set for 3–4 taluks and allow add/import.
- **Old modules** (CMS, notification templates, onboarding, support) are not in the approved sidebar and are not rebuilt.

## API conventions (both agents MUST follow exactly)

- Base path `/api/v1`. JSON. Dates ISO-8601; date-only fields `YYYY-MM-DD`.
- Auth: `POST /api/v1/auth/login {email,password}` → `{accessToken, refreshToken, expiresIn, user}`; `POST /auth/refresh {refreshToken}` (rotating, old token revoked) → same shape; `POST /auth/logout {refreshToken}`; `GET /auth/me` → `user`. Access token = JWT, 15 min, sent as `Authorization: Bearer`. The web app keeps tokens in httpOnly cookies set by Next.js route handlers (BFF), never in localStorage.
- `user` = `{id, name, email, role:{id,key,name}, isSuperAdmin, permissions: string[]}`.
- Lists: query `page` (1-based), `pageSize` (default 20, max 200), `q`, `sort`, `dir` (`asc|desc`), plus filters. Response `{items, total, page, pageSize}` — always this shape, every list.
- Errors: HTTP status + `{error:{code, message, details?}}`; validation → 422 with `details.fields: {fieldName: message}` using the plain DTO field names above.
- Exports: `GET …/export?format=xlsx|csv|pdf&<same filters>` streams a file with `Content-Disposition`; every export checks the module's `export` permission and writes an audit log row. Aadhaar never appears in exports unless the caller has `viewSensitive` AND passes `includeSensitive=true`.

## Permissions (backend-enforced; the frontend only mirrors)

Code = `<module>.<action>`.
- Modules (sidebar order): `dashboard`, `approvals`, `members`, `registrations`, `families`, `reports`, `roles`, `settings`.
- Actions: `create`, `read`, `update`, `delete`, `approve`, `reject`, `export`, `archive`, `directApproval`, `viewSensitive`. All 80 codes exist and are grantable in the matrix; each endpoint declares the exact code(s) it needs (document which actions are meaningful per module, e.g. approvals.approve, approvals.reject, approvals.update = return for correction, members.archive, registrations.directApproval, members.viewSensitive / families.viewSensitive / reports.viewSensitive for Aadhaar).
- A NestJS guard + `@RequirePermission()` decorator on every route; no route without one except auth and public.
- Delegation rule: a user can grant only codes they themselves hold. The Super Admin role (isSystem, key SUPER_ADMIN) cannot be edited or deleted, and the last active super admin cannot be disabled or demoted.
- Permission changes take effect on the next token refresh (≤15 min) and immediately for new logins; the role editor says so. Every role/permission/admin change writes an audit log with before/after.
- Seeded roles: Super Admin (all), Administrator (all except roles.delete and roles of super admin), Registration Officer (registrations CRUD, approvals read/approve/reject/update, members read/update, families read), Data Entry Operator (registrations create/read/update, members read, families read — no approve), Viewer (read on dashboard, members, families, reports).

## Sidebar (exact order, exact labels)

1 Dashboard · 2 Approvals · 3 Member Management · 4 Registrations · 5 Family Management · 6 Reports · 7 Roles & Permissions · 8 Settings

## Design

Professional blue-and-white SaaS admin (requirement 10). Reuse the approved
DMST palette from `docs/02-DESIGN-SYSTEM.md` (navy `#101B3A`, royal `#2864F0`,
background `#F5F7FC`, Manrope headings, Inter body) and the copy rules in
`docs/04-SCREEN-DESIGN-AND-COPY.md`. Reusable table, search/filter bar,
confirm dialog, skeletons, empty states, error states, toasts, accessible
controls. Every button must work against the real API — no mock data in the UI.
