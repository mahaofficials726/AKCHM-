# DMST Admin API

Reference for every `/api/v1/admin/*` endpoint and the file routes the admin portal uses.
Written from the route code in `backend/src/routes/admin/*.ts` and checked against a running
server: every example response below was captured from the smoke test on 2026-12-12 (long
arrays trimmed, tokens replaced by `<token>`).

- [1. Running the backend](#1-running-the-backend)
- [2. Conventions](#2-conventions)
- [3. Errors](#3-errors)
- [4. Authentication](#4-authentication)
- [5. Permissions](#5-permissions)
- [6. Enums and status values](#6-enums-and-status-values)
- [7. Dashboard](#7-dashboard)
- [8. Registrations, families, members, drafts, search](#8-registrations-families-members-drafts-search)
- [9. Approvals](#9-approvals)
- [10. Onboardings](#10-onboardings)
- [11. Reports](#11-reports)
- [12. Master configuration](#12-master-configuration)
- [13. Settings & CMS](#13-settings--cms)
- [14. Notifications and support](#14-notifications-and-support)
- [15. Roles and administrators](#15-roles-and-administrators)
- [16. Audit log](#16-audit-log)
- [17. Files](#17-files)
- [18. Demo accounts and data](#18-demo-accounts-and-data)
- [19. Things to know](#19-things-to-know)

---

## 1. Running the backend

```bash
cd backend
npm install            # also runs prisma generate
npx prisma db push     # create/update the schema in DATABASE_URL
npm run db:seed        # reference data + super admin (idempotent)
npm run db:demo        # demo data (idempotent)
npm run dev            # http://localhost:4000  (PORT in .env)
npm test               # vitest, against TEST_DATABASE_URL (created on first run)
```

| | |
|---|---|
| Base URL (dev) | `http://localhost:4000` |
| Admin API prefix | `/api/v1/admin` |
| Health check | `GET /health` → `{"ok":true,"time":"…"}` |
| CORS | `CORS_ORIGINS="*"` in dev: any origin is reflected. Methods `GET, POST, PUT, PATCH, DELETE, OPTIONS`. Request headers are reflected (so `Authorization` and `Content-Type` pass preflight). `ETag` and `Content-Disposition` are exposed to scripts. No cookies are used. |

CORS was verified from `Origin: http://localhost:53124` for: preflight of JSON `POST`/`PATCH`, an
authenticated `GET`, a report download (the `Content-Disposition` header is readable), the
multipart upload, and an image `GET` from `/files/…` (`Cross-Origin-Resource-Policy: cross-origin`).
Error responses (401 etc.) carry the CORS headers too.

---

## 2. Conventions

**Requests.** JSON bodies with `Content-Type: application/json` (except the upload, which is
`multipart/form-data`). Body-less `POST`s (approve, publish, welcome…) may be sent with no body,
with `{}`, or with a JSON content type and an empty body — all three work. Maximum JSON body 2 MB.

**Auth header.** `Authorization: Bearer <accessToken>` on everything except `POST /auth/login`,
`POST /auth/refresh` and `GET /files/...`.

**IDs** are opaque strings (cuid, e.g. `cmxjvkeil00k7tougbby960jc`). Families and members are
addressed by their human codes: Family ID `DMST-MDY-SRP-0001`, Member ID `DMST-MDY-SRP-0001-03`,
Registration ID `REG-2026-000031`, support ticket `SR-000001`. Codes in paths are case-insensitive.

**Timestamps** are ISO-8601 UTC strings (`2026-12-11T00:48:15.059Z`). Dates of birth and report
dates are `YYYY-MM-DD` strings.

**Pagination.** `page` (1-based, default 1) and `pageSize`. Three response shapes exist — the client
must not assume `pages` is present:

| Shape | Used by | `pageSize` default / max |
|---|---|---|
| `{ items, total, page, pageSize }` | `/registrations`, `/approvals`, `/families`, `/drafts`, `/onboardings` (+`counts`), `/cms/policies/:id/acknowledgements` | 20 / 100 (acknowledgements 25 / 100) |
| `{ items, page, pageSize, total, pages }` | `/administrators`, `/audit`, `/notifications/outbox`, `/notifications/support` | 20 / 200 |
| report object with `rows`, `total`, `page`, `pageSize` | `/reports/:type` | 25 / 500 |
| `{ items }` (not paginated) | all `/masters/*` lists, `/roles`, `/cms/*` lists, `/notifications/templates`, `/reports` | — |

An out-of-range `pageSize` or `page` is a 422, not clamped.

**Common filters** ("location filter"), accepted by the dashboard, registrations, approvals,
families, onboardings and reports:

| Param | Meaning |
|---|---|
| `from`, `to` | `YYYY-MM-DD`, inclusive, in the server's local time zone (whole days). Which timestamp they apply to is stated per endpoint. |
| `districtId`, `talukId`, `gramPanchayatId`, `villageId` | IDs from the masters lists; combine freely (AND). |

**Search** is `q` (case-insensitive "contains"). **Sorting** exists only on `/registrations` and
`/approvals` (`sort`, `dir`); every other list has a fixed order, stated per endpoint.

**PUT/PATCH semantics.** Required fields are required on every `PUT`. Optional nullable fields that
are *omitted* keep their stored value; send `null` to clear them. Exceptions are called out
(e.g. announcement `expiresAt`).

**Contact masking.** Without the `registrations.viewContact` permission, mobiles come back as
`••••••2303` and emails as `ra•••••@example.com`. Aadhaar is never returned in full by any
endpoint — only `XXXX XXXX 7857`. Report exports are masked unless `includeContact=true`.

---

## 3. Errors

Every error — including unknown routes — has this envelope:

```json
{ "error": { "code": "VALIDATION_FAILED", "message": "Please correct the highlighted fields.", "details": { "fields": { "email": "Enter a valid email.", "password": "Enter your password." } } } }
```

`message` is written for the end user and can be shown as is. `details` is optional.
`details.fields` maps a field path to a message for inline form errors.

| HTTP | `code` | When |
|---|---|---|
| 400 | `BAD_REQUEST` | Business rule on the input. May carry `details.fields`. Example: `{"error":{"code":"BAD_REQUEST","message":"Give a reason of at least 10 characters.","details":{"fields":{"reason":"Required (10+ characters)."}}}}` |
| 400 | `FST_ERR_CTP_INVALID_JSON_BODY` | Body is not valid JSON. |
| 401 | `UNAUTHORIZED` | Missing/invalid/expired access token, revoked session, disabled administrator. → refresh, then sign in again. |
| 401 | `INVALID_CREDENTIALS` | Wrong email or password at login. |
| 403 | `FORBIDDEN` | Signed in but the permission is missing. `{"error":{"code":"FORBIDDEN","message":"You do not have permission to do this."}}` |
| 403 | `ACCOUNT_DISABLED` | Login of a disabled administrator. |
| 404 | `NOT_FOUND` | Record or route not found. `{"error":{"code":"NOT_FOUND","message":"Family not found."}}` |
| 406 | `FST_INVALID_MULTIPART_CONTENT_TYPE` | Upload sent without multipart. |
| 409 | `CONFLICT` | State conflict or uniqueness. May carry `details.fields`. `{"error":{"code":"CONFLICT","message":"An approved registration cannot be approved."}}` |
| 409 | `IN_USE` | Deleting/relinking something referenced by other records. |
| 413 | `FST_REQ_FILE_TOO_LARGE` / `FST_ERR_CTP_BODY_TOO_LARGE` | Upload over 5 MB / JSON over 2 MB. |
| 422 | `VALIDATION_FAILED` | Schema or field validation. Always has `details.fields`. |
| 429 | `RATE_LIMITED` | Route rate limit. |
| 429 | `OTP_COOLDOWN` | A code was requested for the same number less than 30 seconds ago. |
| 500 | `INTERNAL` | Unexpected. |

**Field paths.** Schema errors use the path inside the body (`member.fullName`, `family.pincode`,
`items.0.label`); a body-level error uses `_`. Business-rule validation of a registration uses the
bare member/family key (`genderId`, `relationshipId`, `districtId`). A form should match on the last
path segment. Real example of the second kind:

```json
{"error":{"code":"VALIDATION_FAILED","message":"Please correct the highlighted fields.","details":{"fields":{"genderId":"Gender is required.","relationshipId":"Relationship to head of family is required.","dateOfBirth":"Enter a valid date of birth.","aadhaar":"This is not a valid Aadhaar number."}}}}
```

---

## 4. Authentication

Stateless access token (JWT, HS256) + rotating opaque refresh token bound to a server-side session.

| | |
|---|---|
| Access token lifetime | 15 minutes (`expiresIn: 900` seconds) |
| Refresh token lifetime | 7 days, sliding: every refresh extends it by 7 days |
| Refresh rotation | Each refresh returns a **new** refresh token; the old one is dead immediately (re-use → 401). Store the new one every time. |
| Revocation | The session is checked on every request, so logout, a disabled account, or a password change elsewhere takes effect at once (next call → 401). |

Client flow: on 401 `UNAUTHORIZED` from any endpoint → call refresh once → retry; if refresh
returns 401 → go to the sign-in screen. Do not run two refreshes in parallel (the second would use a
spent token).

### POST `/auth/login`
No auth. Rate limit: 10 attempts / 15 min per IP in production (300 in development).

Body: `{ "email": string, "password": string }`

```json
{"accessToken":"<token>","refreshToken":"<token>","expiresIn":900,
 "admin":{"id":"cmxjvcx7e0007touc5zug3pvo","name":"Super Admin","email":"superadmin@dmst.local","isSuperAdmin":true,"role":"Super Admin",
          "permissions":["approvals.approve","approvals.identity","… 35 more"]}}
```

Errors: 401 `INVALID_CREDENTIALS`, 403 `ACCOUNT_DISABLED`, 422 `VALIDATION_FAILED`
(`{"fields":{"email":"Enter a valid email.","password":"Enter your password."}}`).

### POST `/auth/refresh`
No auth header needed. Rate limit 60 / 15 min. Body: `{ "refreshToken": string }`.
Response: same shape as login (new `accessToken`, new `refreshToken`, `expiresIn`, `admin`).
Error: 401 `{"error":{"code":"UNAUTHORIZED","message":"Your session has ended. Please sign in again."}}`.

### POST `/auth/logout`
Auth required. No body. Revokes the current session (both tokens stop working). → `{"ok":true}`

### GET `/me`
Any signed-in administrator. Same object as `admin` in the login response:

```json
{"id":"cmxjvk8e90009toug38vn7inb","name":"Padma Iyengar","email":"reports@dmst.local","isSuperAdmin":false,"role":"Report Viewer",
 "permissions":["dashboard.view","reports.export","reports.view"]}
```

- `permissions` is a **sorted flat array of permission codes** — the effective set. Use it to show/hide
  menu items and buttons: `permissions.contains("approvals.approve")`.
- A super admin (`isSuperAdmin: true`) always receives all 37 codes; `role` is then `"Super Admin"`.
- `role` is the role's display **name** (or `null` when no role is assigned), not its key.
- Permissions are re-read from the database on every request, so a role change applies on the next
  call; re-fetch `/me` after a refresh to update the UI.

### POST `/me/change-password`
Body: `{ "currentPassword": string, "newPassword": string }`. New password: 8–128 characters with at
least one letter and one digit. Signs out every *other* session of this administrator. → `{"ok":true}`.
Wrong current password: 400 `{"error":{"code":"BAD_REQUEST","message":"Your current password is incorrect.","details":{"fields":{"currentPassword":"Incorrect password."}}}}`.

---

## 5. Permissions

37 codes, defined in `backend/src/lib/permissions.ts`. The "group" is the label used on the Roles
screen.

| Code | Group | Meaning |
|---|---|---|
| `dashboard.view` | Dashboard | View dashboard |
| `registrations.view` | Registrations | View registrations, families, members, global search |
| `registrations.create` | Registrations | Register members on behalf of applicants |
| `registrations.edit` | Registrations | Edit registration details |
| `registrations.viewContact` | Registrations | See full mobile numbers and emails (otherwise masked) |
| `registrations.viewDrafts` | Registrations | View unsubmitted drafts |
| `approvals.view` | Approvals | View approval queues |
| `approvals.verify` | Approvals | Mark records as verified; officer-assisted mobile verification |
| `approvals.approve` | Approvals | Approve registrations |
| `approvals.reject` | Approvals | Reject registrations |
| `approvals.requestCorrection` | Approvals | Request corrections |
| `approvals.note` | Approvals | Add internal review notes |
| `approvals.identity` | Approvals | Record identity verification outcome |
| `onboarding.view` | Onboardings | View onboarding |
| `onboarding.manage` | Onboardings | Update checklist, send welcome, create account access |
| `reports.view` | Reports | View reports |
| `reports.export` | Reports | Export reports |
| `reports.exportSensitive` | Reports | Include contact details in exports |
| `masters.view` | Master Configuration | View master data |
| `masters.manage` | Master Configuration | Create, edit and archive master data |
| `masters.idConfig` | Master Configuration | Change identification format |
| `masters.fields` | Master Configuration | Change registration field settings |
| `masters.workflow` | Master Configuration | Change workflow and verification settings |
| `cms.view` | Settings & CMS | View content and settings |
| `cms.edit` | Settings & CMS | Edit content drafts, pages, announcements; upload images |
| `cms.publish` | Settings & CMS | Publish documents, pages, announcements, services |
| `cms.branding` | Settings & CMS | Needed *in addition* to edit/publish for the `branding` document |
| `cms.services` | Settings & CMS | Manage services and service categories |
| `cms.policies` | Settings & CMS | Edit legal policies |
| `cms.policiesPublish` | Settings & CMS | Publish, archive and restore legal policies |
| `notifications.view` | Notifications | View templates, outbox and support requests |
| `notifications.templates` | Notifications | Edit notification templates |
| `notifications.send` | Notifications | Reserved — no endpoint uses it yet |
| `notifications.support` | Notifications | Respond to support requests |
| `roles.view` | Roles & Permissions | View roles and administrators |
| `roles.manage` | Roles & Permissions | Manage roles, permissions and administrators |
| `audit.view` | Audit Logs | View audit logs |

Default (system) roles created by the seed:

| Role key | Name | Permissions |
|---|---|---|
| `SUPER_ADMIN` | Super Admin | all |
| `ORG_ADMIN` | Organization Administrator | all except `roles.manage`, `masters.idConfig`, `cms.policiesPublish` |
| `APPROVAL_OFFICER` | Approval Officer | `dashboard.view`, `registrations.view`, `registrations.viewContact`, `approvals.view`, `approvals.verify`, `approvals.approve`, `approvals.reject`, `approvals.requestCorrection`, `approvals.note`, `approvals.identity`, `reports.view` |
| `REGISTRATION_OFFICER` | Registration Officer | `dashboard.view`, `registrations.view`, `registrations.create`, `registrations.edit`, `registrations.viewContact`, `registrations.viewDrafts`, `approvals.view`, `approvals.note` |
| `ONBOARDING_OFFICER` | Onboarding Officer | `dashboard.view`, `registrations.view`, `registrations.viewContact`, `onboarding.view`, `onboarding.manage`, `notifications.view` |
| `REPORT_VIEWER` | Report Viewer | `dashboard.view`, `reports.view`, `reports.export` |

---

## 6. Enums and status values

**Registration `status`** (the review state machine)

| Value | Meaning | Allowed next actions |
|---|---|---|
| `SUBMITTED` | Waiting for review. | verify, approve, reject, request-correction |
| `VERIFIED` | An officer checked the details; waiting for the final decision. | approve, reject, request-correction |
| `CORRECTION_REQUESTED` | Sent back to the member; `correctionReason` says why. The member edits and resubmits in the app → `SUBMITTED`. | reject |
| `APPROVED` | Final. Member becomes `ACTIVE`, onboarding checklist is created. | — |
| `REJECTED` | Final. `rejectionReason` says why. Member becomes `REJECTED` (not counted in the family, Aadhaar free to reuse, record not editable). | — |

There is no `DRAFT` registration status: unsubmitted work lives in **drafts** (`GET /drafts`), which
belong to a member account and have no registration number yet. "Onboarded" is not a registration
status either — it is `member.onboardingStatus = COMPLETED` on an approved member.

Rules enforced by the server:
- verify and approve need `member.contactVerification = VERIFIED` while workflow
  `requireContactVerification` is on (409 otherwise);
- approve needs `member.identityVerification = VERIFIED` while workflow `identityVerificationEnabled` is on;
- four-eyes: an officer cannot verify/approve/reject a registration they entered themselves (403), unless
  super admin. `canDecide` in the detail tells the UI;
- request-correction works only for registrations submitted from the app (409 for officer-entered ones — edit instead);
- reject and request-correction need a reason of 10+ characters.

**Registration `type`**: `NEW_FAMILY` (creates the family; the member is the head) · `EXISTING_FAMILY` (adds a member to a family).
**`channel`**: `APP` (member account) · `ADMIN` (officer-entered).

**List `view`** (`/registrations`): `all` · `new` (SUBMITTED in the last 7 days) · `incomplete`
(CORRECTION_REQUESTED, or SUBMITTED/VERIFIED with an unverified mobile) · `families` (type NEW_FAMILY) · `members` (type EXISTING_FAMILY).

**Approval `queue`** (`/approvals`): `pending` (SUBMITTED and, when contact verification is required, mobile verified) ·
`contact` (SUBMITTED/VERIFIED with unverified mobile) · `correction` · `verified` · `approved` · `rejected`.

**Member `lifecycle`**: `PENDING` (registration undecided) · `ACTIVE` (approved) · `REJECTED` · `INACTIVE` (reserved; nothing sets it yet).
**`contactVerification`**: `UNVERIFIED` · `VERIFIED` (OTP confirmed the mobile is reachable — not identity).
**`identityVerification`**: `NOT_REQUIRED` · `PENDING` · `VERIFIED` · `FAILED`.
**`onboardingStatus`**: `NOT_STARTED` · `IN_PROGRESS` · `COMPLETED` (every step DONE or SKIPPED) · `FAILED` (any step FAILED).

**Onboarding checklist keys** (fixed, in order): `ACCOUNT_ACCESS` "Account access" · `WELCOME_SENT` "Welcome communication" ·
`FIRST_LOGIN` "First sign-in" · `PROFILE_COMPLETED` "Profile completed" · `POLICIES_ACKNOWLEDGED` "Terms & privacy acknowledged".
**Item `status`**: `PENDING` · `DONE` · `FAILED` · `SKIPPED`. The server promotes `PENDING → DONE` automatically when it
detects the condition (each time the detail is opened); manual `FAILED`/`SKIPPED` are never overwritten.

**Review history `action`**: `SUBMITTED` · `RESUBMITTED` · `EDITED` · `CONTACT_VERIFIED` · `IDENTITY_UPDATED` · `VERIFIED` ·
`APPROVED` · `REJECTED` · `CORRECTION_REQUESTED` · `NOTE` (`internal: true`, never shown to members).

**Registration warning `code`** (`warnings[]`, informational, shown to the reviewer): `POSSIBLE_DUPLICATE` (same name + date of
birth in another family; `refs` = member codes) · `MOBILE_IN_OTHER_FAMILY` (`refs` = member codes) · `SHARED_MOBILE_HIGH_USE` ·
`FAMILY_LINK_UNVERIFIED` (submitted by an account not linked to the family).

**Content `status`** (pages, announcements, services, policies, policy versions): `DRAFT` · `PUBLISHED` · `ARCHIVED`.
**Service `actionType`**: `NONE` · `URL` (https only) · `PHONE` · `EMAIL` · `REGISTRATION`.
**Support ticket `status`**: `OPEN` · `IN_PROGRESS` · `RESOLVED` · `CLOSED`.
**Support ticket `category`**: `GENERAL` · `REGISTRATION` · `ACCOUNT` · `TECHNICAL` · `DATA_CORRECTION` · `PRIVACY` · `OTHER`.
**Administrator `status`**: `ACTIVE` · `DISABLED`.
**Family link `role`** (`accounts[].role` / `access`): `OWNER` · `MANAGER` (+ `SELF` in onboarding detail for the member's own account).
**ID numbering scope** (`familyScope`): `GLOBAL` · `DISTRICT` · `TALUK`.
**Outbox `channel`**: `sms` · `email` · `push`; **`status`**: `SENT` · `FAILED`; `provider` is `console` until a gateway is wired.
**Audit `actorType`**: `ADMIN` · `MEMBER` · `SYSTEM`.
**Master category keys** (system): `GENDER`, `RELATIONSHIP`, `MARITAL_STATUS`, `EDUCATION`, `OCCUPATION`, `CASTE_CATEGORY`, `GOTRA`, `LAND_HOLDING`, `PROPERTY_OWNERSHIP`.
Active options of the 22-field register (old options are deactivated, not deleted, so older records keep their labels):
`CASTE_CATEGORY` (label "Caste") `CHANNA_DASAR` · `BOLEYA_DASAR` · `MALA_DASARI` · `HOLEYA_DASARI`; `OCCUPATION` (label "Job") `GOVT` · `PUBLIC_SECTOR` ·
`PRIVATE_SECTOR` · `AGRICULTURIST` · `RETIRED` · `OTHERS`; `MARITAL_STATUS` `MARRIED` · `UNMARRIED`; `EDUCATION` is labelled "Qualification".
`GOTRA`, `LAND_HOLDING`, `PROPERTY_OWNERSHIP` stay but their fields are hidden (Gotra / Bedagu is free text; land, site and building are Y/N).
**CMS document keys**: `organization` · `branding` · `home` · `footer`.

---

## 7. Dashboard

### GET `/alerts`
Any signed-in administrator (no permission). Counts for the badges in the navigation.

```json
{"review":6,"contact":4,"correction":4,"verified":3,"onboardingPending":9,"openTickets":3}
```
`review` = pending queue, `contact` = mobile not verified, `correction` = sent back, `verified` = awaiting final
decision, `onboardingPending` = approved members not COMPLETED (incl. FAILED), `openTickets` = OPEN + IN_PROGRESS.

### GET `/dashboard` — `dashboard.view`
Query: location filter. `districtId…villageId` restrict everything except `recentAdminActivity` and
`pendingActions`. `from`/`to` (on `submittedAt`) restrict `pendingApprovals`, `approvedRegistrations`,
`rejectedRegistrations`, `latestRegistrations` and the `growth` series; `todayRegistrations`,
`monthlyRegistrations`, member/family totals ignore them. Default growth range: last 30 days.

```json
{"filters":{"from":"2026-11-13","to":"2026-12-12","districtId":null,"talukId":null},
 "kpis":{"totalMembers":14,"totalFamilies":6,"todayRegistrations":3,"monthlyRegistrations":20,"pendingApprovals":13,
         "approvedRegistrations":14,"rejectedRegistrations":4,"onboardingCompleted":5,"onboardingPending":9},
 "growth":[{"date":"2026-11-13","count":0},"… one entry per day, 30 in total …",{"date":"2026-12-12","count":3}],
 "byDistrict":[{"id":"cmxjvcxy5003rtoucgwuvg2jh","name":"Mysuru","count":6},"… 2 more"],
 "byTaluk":[{"id":"cmxjvcy8i004wtouccbk9h26g","name":"Maddur","district":"Mandya","count":4},"… 4 more"],
 "latestRegistrations":[{"id":"cmxjvp1mo001vto6wspb5442q","regNo":"REG-2026-000035","memberName":"Naveen Shivanna","memberCode":"DMST-MDY-MDR-0003-03","familyCode":"DMST-MDY-MDR-0003","location":"Maddur, Mandya","status":"REJECTED","submittedAt":"2026-12-12T03:52:01.152Z"},"… 5 more"],
 "latestApprovalActivity":[{"id":"cmxjvpcfj003hto6wya9kvpva","registrationId":"cmxjvke2400ixtougsj81uj0n","regNo":"REG-2026-000026","memberName":"Shantha Nagaraj","action":"CORRECTION_REQUESTED","by":"Super Admin","reason":"Please add the mobile number of the member.","at":"2026-12-12T03:52:15.152Z"},"… 5 more"],
 "pendingActions":{"review":6,"contact":4,"correction":4,"verified":3,"onboardingPending":9,"openTickets":3},
 "recentAdminActivity":[{"id":"cmxjvwfct0010tofs58bsxhw2","actor":"Super Admin","action":"master.workflow","summary":"Updated workflow settings","at":"2026-12-12T03:57:45.533Z"},"… 7 more"]}
```
- `totalMembers` = ACTIVE members; `totalFamilies` = families with at least one ACTIVE member; `pendingApprovals` = SUBMITTED + VERIFIED.
- `growth`: registrations submitted per local calendar day, zero-filled, at most 730 points. `byDistrict`/`byTaluk`: ACTIVE members, top 15.
- Lists: `latestRegistrations` 6, `latestApprovalActivity` 6 (VERIFIED/APPROVED/REJECTED/CORRECTION_REQUESTED), `recentAdminActivity` 8.
- `pendingActions` is the same object as `/alerts`.

Error: `GET /dashboard?from=12-11-2026` → 422 `{"fields":{"from":"Invalid"}}`.

---

## 8. Registrations, families, members, drafts, search

### GET `/registrations` — `registrations.view`

| Query | Values | Default |
|---|---|---|
| `from`, `to` | on `submittedAt` | — |
| `districtId`, `talukId`, `gramPanchayatId`, `villageId` | family location | — |
| `q` | matches Registration ID, member name, Member ID, Family ID; with 4+ digits also the mobile | — |
| `status` | `SUBMITTED` `CORRECTION_REQUESTED` `VERIFIED` `APPROVED` `REJECTED` | — |
| `type` | `NEW_FAMILY` `EXISTING_FAMILY` | — |
| `channel` | `APP` `ADMIN` | — |
| `view` | `all` `new` `incomplete` `families` `members` | `all` |
| `queue` | `pending` `contact` `correction` `verified` `approved` `rejected` | — |
| `page`, `pageSize` | max 100 | 1, 20 |
| `sort` | `submittedAt` `regNo` `memberName` `status` `updatedAt` | `submittedAt` |
| `dir` | `asc` `desc` | `desc` |

All filters combine with AND. An unknown enum value is a 422.

```json
{"items":[{"id":"cmxjvkeil00k7tougbby960jc","regNo":"REG-2026-000031","familyCode":"DMST-MDY-SRP-0001","memberCode":"DMST-MDY-SRP-0001-03",
           "memberName":"Meghana Rao","isHead":false,"mobile":null,
           "location":{"district":"Mandya","taluk":"Srirangapatna","village":"Belagola"},
           "submittedAt":"2026-12-11T00:48:15.059Z","updatedAt":"2026-12-11T00:48:15.059Z","status":"SUBMITTED","type":"EXISTING_FAMILY","channel":"APP",
           "contactVerification":"VERIFIED","identityVerification":"NOT_REQUIRED","warningCount":0},
          "… 19 more"],
 "total":32,"page":1,"pageSize":20}
```
`mobile` is `null` when the member has none, masked without `registrations.viewContact`. `location.village` may be `null`.

### GET `/registrations/counts` — `registrations.view`
Query: location filter. Totals for the view tabs. `drafts` is always the global draft count.
```json
{"all":35,"new":9,"incomplete":8,"families":14,"members":21,"drafts":3}
```

### GET `/registrations/:id` — `registrations.view`
(`GET /approvals/:id` returns the identical object and needs `approvals.view`.)

```json
{"id":"cmxjvkeil00k7tougbby960jc","regNo":"REG-2026-000031","status":"SUBMITTED","type":"EXISTING_FAMILY","channel":"APP",
 "submittedAt":"2026-12-11T00:48:15.059Z","updatedAt":"2026-12-11T00:48:15.059Z","decidedAt":null,
 "correctionReason":null,"rejectionReason":null,"warnings":[],
 "submittedBy":{"kind":"MEMBER_ACCOUNT","name":"Savitha Rao","mobile":"9845012304"},
 "member":{"id":"cmxjvkeii00k5toug92b6el41","memberCode":"DMST-MDY-SRP-0001-03","memberNumber":3,"familyCode":"DMST-MDY-SRP-0001",
   "isHead":false,"isAccountHolder":false,"fullName":"Meghana Rao",
   "gender":"Female","genderId":"cmxjvcx8e000btoucrwxwby13","dateOfBirth":"2006-09-15",
   "relationship":"Daughter","relationshipId":"cmxjvcx93000jtoucbvf3dqjp","fatherOrGuardianName":"Anand Rao",
   "maritalStatus":"Single","maritalStatusId":"cmxjvcxe80013touc1bznbb5s","education":"Graduate","educationId":"cmxjvcxgs001ntoucf0keml6x",
   "occupation":"Student","occupationId":"cmxjvcxjb0027toucecho1xg8","casteCategory":"OBC","casteCategoryId":"cmxjvcxm6002htouc6fw3caif",
   "gotra":"Gautama","gotraId":"cmxjvcxnt002xtouce4rvg93s","landHolding":null,"landHoldingId":null,"propertyOwnership":null,"propertyOwnershipId":null,
   "mobile":null,"email":null,"aadhaar":"XXXX XXXX 7857","extra":{"demoKey":"p15"},
   "lifecycle":"PENDING","contactVerification":"VERIFIED","identityVerification":"NOT_REQUIRED","onboardingStatus":"NOT_STARTED",
   "location":{"district":"Mandya","taluk":"Srirangapatna","gramPanchayat":"Belagola","village":"Belagola","addressLine":"88, Canal Road","pincode":"571606"},
   "createdAt":"2026-12-11T00:48:15.059Z"},
 "family":{"familyCode":"DMST-MDY-SRP-0001","createdAt":"2026-11-16T20:48:15.059Z",
   "members":[{"memberCode":"DMST-MDY-SRP-0001-01","fullName":"Savitha Rao","isHead":true,"relationship":null,"lifecycle":"ACTIVE","registrationId":"cmxjvkbfe008ftouga12scl0x","registrationStatus":"APPROVED"},"… 2 more"]},
 "history":[{"id":"cmxjvkeim00k9touggptao2cy","action":"SUBMITTED","by":"Savitha Rao","at":"2026-12-11T00:48:15.059Z","reason":null,"internal":false,"fromStatus":null,"toStatus":"SUBMITTED","changes":null}],
 "workflow":{"requireContactVerification":true,"identityVerificationEnabled":false},
 "canDecide":true}
```
- `submittedBy` is `{kind:"MEMBER_ACCOUNT", name, mobile}` or `{kind:"ADMIN", name}`.
- The **member object** ("MemberDto") is the same everywhere it appears (family detail, member detail, onboarding detail). Every
  dropdown field comes as a label (`gender`) and an option id (`genderId`). `aadhaar` is masked or `null`. `extra` is free-form or `null`.
  It also carries the 22-field register:
  `"serialNo":12` (Sl No, issued in creation order) · `"age":45` (whole years today) ·
  `"nativeDistrictId"`, `"nativeTalukId"`, `"nativeGramPanchayatId"`, `"nativeVillageId"` (ids or null) ·
  `"nativePlace":{"district":"Mysuru","taluk":"Hunsur","gramPanchayat":"Bilikere","village":"Bilikere"}` (names or null) ·
  `"gotraBedagu":"Kashyapa"` · `"dateOfMarriage":"2005-06-10"|null` · `"agricultureLand":true|false|null` · `"ownSite"` · `"ownBuilding"` (same) ·
  `"rdNumber"` · `"postalAddress"` · `"remarks"` (string or null). `location` is the **present** place (the family's); `nativePlace` is the member's own.
  Members registered before the upgrade have these as `null`.
- `history` is newest first. `changes` (on `EDITED`/`RESUBMITTED`) is `{field: {from, to}}`; for `mobile`, `email`, `aadhaarLast4`
  the values are replaced by `"(previous)"`/`"(updated)"`. Dropdown changes carry option ids. Real example:
  ```json
  {"action":"RESUBMITTED","by":"Prakash Shetty","at":"2026-12-03T13:48:15.059Z","reason":null,"internal":false,"fromStatus":"CORRECTION_REQUESTED","toStatus":"SUBMITTED",
   "changes":{"fullName":{"to":"Raghavendra Bhat","from":"Raghavendra Bhatt"},"dateOfBirth":{"to":"1976-01-15","from":"1975-01-15"}}}
  ```
- `warnings` example: `[{"code":"POSSIBLE_DUPLICATE","refs":["DMST-MYS-HNS-0001-03"],"message":"A member with the same name and date of birth exists in another family."},{"code":"MOBILE_IN_OTHER_FAMILY","refs":["DMST-MYS-HNS-0001-01"],"message":"This mobile number is also recorded in another family."}]`
- `workflow` tells the UI which gates are on; `canDecide` is `false` when the signed-in officer entered the record.

### GET `/registrations/:id/history` — `registrations.view`
Raw review actions, newest first: `{"items":[{"id":"…","registrationId":"…","action":"SUBMITTED","adminId":null,"actorLabel":"Savitha Rao","reason":null,"internal":false,"fromStatus":null,"toStatus":"SUBMITTED","changes":null,"createdAt":"2026-12-11T00:48:15.059Z"}]}`.
(The `history` array in the detail has the same data with friendlier keys; prefer that.)

### POST `/registrations` — `registrations.create`
Officer-assisted registration. Two modes:

```jsonc
// New family: the member becomes the head.
{ "mode": "NEW_FAMILY", "declaration": true,
  "family": { "districtId": "…", "talukId": "…", "gramPanchayatId": "…|null", "villageId": "…|null", "addressLine": "…|null", "pincode": "571428|null" },
  "member": { /* member input */ } }

// Add to an existing family.
{ "mode": "EXISTING_FAMILY", "declaration": true, "familyCode": "DMST-MDY-MDR-0003", "member": { /* member input */ } }
```

**Member input** (used here and in `PATCH /registrations/:id`):

| Field | Type | Notes |
|---|---|---|
| `fullName` | string, 2–120 | letters, spaces, `.` `'` `-` only. Required. |
| `genderId` | option id (GENDER) | Required (locked field). |
| `dateOfBirth` | `YYYY-MM-DD` | Required; not in the future; age ≤ 120; ≥ workflow `minimumAgeYears`. |
| `relationshipId` | option id (RELATIONSHIP) | Required by default except for the head of a new family. |
| `fatherOrGuardianName` | string / `""` / null | "Father / Husband name"; same character rule as the name; required by default |
| `maritalStatusId`, `educationId`, `occupationId`, `casteCategoryId`, `gotraId`, `landHoldingId`, `propertyOwnershipId` | option id / null | must be an active option of the matching category; Caste is required by default; gotra/land/property are hidden by default |
| `nativeDistrictId`, `nativeTalukId` | id | Native place. Required (locked). Active district; taluk must be in that district. |
| `nativeGramPanchayatId`, `nativeVillageId` | id / null | GP must be in the native taluk; village must be in the GP (a village needs a GP). |
| `dateOfMarriage` | `YYYY-MM-DD` / `""` / null | Required when the marital status option has code `MARRIED`; not in the future, not before `dateOfBirth`. Forced to null for any other status. |
| `gotraBedagu` | string ≤ 120 / null | free text |
| `agricultureLand`, `ownSite`, `ownBuilding` | boolean / null | Y/N; `false` counts as answered |
| `rdNumber` | string ≤ 60 / null | |
| `postalAddress` | string ≤ 500 / null | |
| `remarks` | string ≤ 1000 / null | |
| `mobile` | 10-digit Indian mobile (6–9 first; `+91`/spaces/hyphens accepted) / `""` / null | not unique — families share phones |
| `email` | email / `""` / null | lower-cased |
| `aadhaar` | 12 digits (spaces/hyphens accepted) / null | must pass the Verhoeff check; must not already belong to a non-rejected member. Never stored or returned in full. |
| `isSelf` | boolean | only meaningful for app submissions; omit |
| `extra` | `{string: string}` / null | optional free-form |

Which optional fields are required/visible comes from `GET /masters/fields` (`required`, `visible`, `locked`); a hidden
field is silently dropped. `declaration` must be literally `true`. `pincode` is 6 digits not starting with 0.
The location must be an active district → taluk (in that district) → gram panchayat (in that taluk) → village (in that GP).
The family location is the member's **present** residential place; the native place is sent in the member input.
Errors from these checks use the bare input key (`{"fields":{"nativeTalukId":"…","dateOfMarriage":"…"}}`); format errors caught
by the schema use the nested path (`"member.dateOfMarriage"`).

Response:
```json
{"registrationId":"cmxjvp0cl001hto6wbo3zmuct","regNo":"REG-2026-000033","memberCode":"DMST-MDY-MDR-0003-01","familyCode":"DMST-MDY-MDR-0003","memberNumber":1,"warnings":[]}
```
An officer-entered registration starts `SUBMITTED` with `contactVerification: "UNVERIFIED"` — it appears in the `contact` queue
until the mobile is verified (section 9).

Errors: 422 `VALIDATION_FAILED` (`{"fields":{"member.fullName":"Enter at least 2 characters."}}` or the bare-key form shown in
section 3) · 409 `{"error":{"code":"CONFLICT","message":"This person is already registered in this family.","details":{"fields":{"fullName":"Already a member of this family."}}}}` ·
409 Aadhaar already registered (`fields.aadhaar`) · 409 family full (`maxMembersPerFamily`) · 404 `Family not found.`

### PATCH `/registrations/:id` — `registrations.edit`
Body: `{ "member": { /* full member input, not a partial */ }, "reason": "5–500 chars" }`.
Replaces the member's details, records an `EDITED` history entry with the diff, re-runs duplicate checks (updates `warnings`).
Changing the mobile resets `contactVerification` to `UNVERIFIED`. Omitting `aadhaar` keeps the stored one. Rejected registrations
cannot be edited (409). Family location cannot be changed through the API. Returns the full registration detail.

History entry produced: `{"action":"EDITED","by":"Super Admin","reason":"Occupation added at the counter","changes":{"occupationId":{"to":"cmxjvcxhn001ttoucugld5x1l","from":null}}}`.

### GET `/families` — `registrations.view`
Query: location filter (`from`/`to` on family `createdAt`), `q` (Family ID or any member name), `page`, `pageSize` (max 100). Newest first.
```json
{"items":[{"familyCode":"DMST-MDY-MDR-0003","headName":"Shivanna Gowda","headMobile":"9812345670","district":"Mandya","taluk":"Maddur","village":"Besagarahalli",
           "memberCount":3,"activeCount":0,"createdAt":"2026-12-12T03:51:59.474Z"},"… 13 more"],
 "total":14,"page":1,"pageSize":20}
```
`memberCount` excludes rejected members; `activeCount` = approved members.

### GET `/families/:code` — `registrations.view`
```json
{"familyCode":"DMST-MDY-MDR-0003","idConfigVersion":2,
 "location":{"district":"Mandya","taluk":"Maddur","gramPanchayat":"Besagarahalli","village":"Besagarahalli","addressLine":"3rd Cross, Gandhi Road","pincode":"571428"},
 "createdAt":"2026-12-12T03:51:59.474Z",
 "accounts":[],
 "members":[{ "…MemberDto…": "", "registrationId":"cmxjvp0cl001hto6wbo3zmuct","registrationStatus":"SUBMITTED","regNo":"REG-2026-000033"},"… 2 more"]}
```
`accounts` = member accounts linked to the family: `[{ "name", "mobile", "role": "OWNER"|"MANAGER" }]`. `members` are MemberDto objects
(section 8, registration detail) plus `registrationId`, `registrationStatus`, `regNo`, ordered by member number, rejected ones included.

### GET `/members/:code` — `registrations.view`
MemberDto plus `registrationId`, `registrationStatus`.

### GET `/drafts` — `registrations.viewDrafts`
Unsubmitted registrations saved in the member app. Query: `page`, `pageSize`. Most recently edited first.
```json
{"items":[{"id":"cmxjvkeld00kttouggfc72i0k","mode":"NEW_FAMILY","familyCode":null,"step":1,"memberName":"Kiran Kumar","accountName":"Kiran Kumar","accountMobile":"9845012308",
           "createdAt":"2026-12-10T03:48:15.059Z","updatedAt":"2026-12-11T03:48:15.059Z","stale":false},"… 2 more"],
 "total":3,"page":1,"pageSize":20}
```
`stale` = not touched for workflow `incompleteAfterDays` days. Drafts are read-only for administrators.

### GET `/search?q=` — `registrations.view`
Top-bar search. `q` 2–100 characters (422 below 2). Up to 6 registrations (by Registration ID, name, Member ID) and 4 families (by Family ID).
Example for `q=HNS` (registrations trimmed):
```json
{"registrations":[{"id":"cmxjvkeh200k0tougap42f1dh","regNo":"REG-2026-000030","memberName":"Arjun Ramesh","memberCode":"DMST-MYS-TNP-0001-02","status":"SUBMITTED"},"… 4 more"],
 "families":[{"familyCode":"DMST-MYS-HNS-0001","location":"Hunsur, Mysuru"},{"familyCode":"DMST-MYS-HNS-0002","location":"Hunsur, Mysuru"}]}
```
Either array may be empty.
```json
{"registrations":[],"families":[]}
```

---

## 9. Approvals

### GET `/approvals` — `approvals.view`
Same query and response as `GET /registrations`, with two different defaults: `queue` defaults to `pending`, and `dir` defaults to
`asc` (oldest first) unless `dir` is sent.

### GET `/approvals/counts` — `approvals.view`
No filters.
```json
{"pending":6,"contact":4,"correction":4,"verified":3,"approved":14,"rejected":4}
```

### GET `/approvals/:id` — `approvals.view`
Registration detail (section 8).

### Actions
All return the updated **registration detail**. Body is optional where marked.

| Endpoint | Permission | Body | Allowed from | Effect |
|---|---|---|---|---|
| POST `/approvals/:id/verify` | `approvals.verify` | `{ "note"?: string ≤1000 }` | SUBMITTED | → VERIFIED |
| POST `/approvals/:id/approve` | `approvals.approve` | `{ "note"?: string ≤1000 }` | SUBMITTED, VERIFIED | → APPROVED; member ACTIVE; onboarding checklist created; submitter notified |
| POST `/approvals/:id/reject` | `approvals.reject` | `{ "reason": string 10–1000 }` | SUBMITTED, VERIFIED, CORRECTION_REQUESTED | → REJECTED; member REJECTED; submitter notified |
| POST `/approvals/:id/request-correction` | `approvals.requestCorrection` | `{ "reason": string 10–1000 }` | SUBMITTED, VERIFIED (app submissions only) | → CORRECTION_REQUESTED; submitter notified |
| POST `/approvals/:id/note` | `approvals.note` | `{ "note": string 1–2000 }` | any | adds an internal `NOTE` to the history |
| POST `/approvals/:id/identity` | `approvals.identity` | `{ "status": "VERIFIED"\|"FAILED"\|"PENDING", "note": string 5–1000 }` | any, only while workflow `identityVerificationEnabled` | sets `member.identityVerification`; history `IDENTITY_UPDATED` |

History after verify → note → approve on an officer-entered registration (real):
```json
[{"action":"APPROVED","by":"Super Admin","at":"2026-12-12T03:52:10.316Z","reason":"Approved at the counter.","internal":false,"fromStatus":"VERIFIED","toStatus":"APPROVED","changes":null},
 {"action":"NOTE","by":"Super Admin","at":"2026-12-12T03:52:09.708Z","reason":"Applicant will bring the land record next week.","internal":true,"fromStatus":null,"toStatus":null,"changes":null},
 {"action":"VERIFIED","by":"Super Admin","at":"2026-12-12T03:52:09.399Z","reason":"Ration card checked at the counter.","internal":false,"fromStatus":"SUBMITTED","toStatus":"VERIFIED","changes":null},
 {"action":"CONTACT_VERIFIED","by":"Super Admin","at":"2026-12-12T03:52:09.092Z","reason":"Mobile verified by OTP (officer-assisted)","internal":false,"fromStatus":null,"toStatus":null,"changes":null},
 {"action":"EDITED","…":"…"},{"action":"SUBMITTED","…":"…"}]
```

Errors (real):
- 409 `{"error":{"code":"CONFLICT","message":"Contact details are not verified yet. Verify the mobile number first."}}` (verify)
- 409 `Contact details are not verified. Approval needs a verified mobile number.` (approve)
- 409 `Identity verification is enabled and has not been completed for this member.` (approve)
- 409 `Identity verification is not enabled in workflow settings.` (identity)
- 409 `An approved registration cannot be approved.` / `… cannot be sent back.` etc. (wrong state)
- 409 `This registration was entered by an officer; correct it directly with Edit instead.` (request-correction)
- 403 `You entered this registration, so another officer must decide it.` (four-eyes)
- 400 `Give a reason of at least 10 characters.` / `Describe what needs correcting (10+ characters).` with `fields.reason`
- 422 `{"fields":{"note":"Write a note."}}`

### Officer-assisted mobile verification — `approvals.verify`

1. **POST `/approvals/:id/contact/request`** (no body; route limit 10 / 15 min). Sends a 6-digit code by SMS to the member's mobile.
   ```json
   {"otp":{"challengeId":"cmxjvp6zl0022to6wrf7z586b","expiresInSeconds":600,"devCode":"696385"}}
   ```
   `devCode` is present **only in development** (`OTP_DEV_ECHO=true`, never in production) — do not rely on it in the UI
   beyond a dev convenience. Errors: 429 `OTP_COOLDOWN` (30 s per number), 400 `This member has no mobile number. Edit the registration to add one.`
2. **POST `/approvals/:id/contact/confirm`** body `{ "code": "696385" }` (exactly 6 digits). Sets `contactVerification: "VERIFIED"`,
   adds `CONTACT_VERIFIED` to the history, returns the registration detail.
   Errors: 400 `The code you entered is incorrect.` · 400 `This code has expired. Request a new one.` (10 minutes) · 400 `Too many attempts. Request a new code.` (5 tries).

---

## 10. Onboardings

Only approved (`ACTIVE`) members appear here. `:memberId` is the member's **id** (`member.id`), not the Member ID code.

### GET `/onboardings` — `onboarding.view`
Query: `districtId`, `talukId`, `gramPanchayatId`, `villageId`, `q` (name, Member ID, Family ID),
`status` (`NOT_STARTED` `IN_PROGRESS` `COMPLETED` `FAILED`), `view` (`all` | `awaiting` = NOT_STARTED+IN_PROGRESS | `completed` | `failed`),
`page`, `pageSize` (max 100). `from`/`to` are accepted but ignored. Most recently updated first.
```json
{"items":[{"memberId":"cmxjvp0c7001fto6waaixqau9","memberCode":"DMST-MDY-MDR-0003-01","familyCode":"DMST-MDY-MDR-0003","fullName":"Shivanna Gowda",
           "location":"Maddur, Mandya","status":"IN_PROGRESS","done":4,"totalSteps":5,"approvedAt":"2026-12-12T03:52:10.292Z","updatedAt":"2026-12-12T04:01:39.011Z"},"… 13 more"],
 "total":14,"page":1,"pageSize":20,
 "counts":{"COMPLETED":5,"FAILED":1,"IN_PROGRESS":8}}
```
`counts` covers all approved members regardless of filters; a status with zero members is **absent** from the object. `done` counts DONE + SKIPPED.

### GET `/onboardings/:memberId` — `onboarding.view`
Opening the detail re-evaluates the automatic steps first.
```json
{"member":{"…MemberDto…":""},
 "registrationId":"cmxjvp0cl001hto6wbo3zmuct","approvedAt":"2026-12-12T03:52:10.292Z",
 "items":[{"key":"ACCOUNT_ACCESS","label":"Account access","status":"DONE","note":null,"completedAt":"2026-12-12T03:52:18.936Z","updatedAt":"2026-12-12T03:52:18.937Z"},
          {"key":"WELCOME_SENT","label":"Welcome communication","status":"DONE","note":null,"completedAt":"2026-12-12T03:52:19.627Z","updatedAt":"2026-12-12T03:52:19.628Z"},
          {"key":"FIRST_LOGIN","label":"First sign-in","status":"SKIPPED","note":"Shown the app at the counter.","completedAt":null,"updatedAt":"2026-12-12T03:52:19.973Z"},
          "… PROFILE_COMPLETED, POLICIES_ACKNOWLEDGED"],
 "accounts":[{"name":"Shivanna Gowda","mobile":"9812345670","access":"SELF","lastLoginAt":null}],
 "familyProgress":[{"id":"cmxjvp0c7001fto6waaixqau9","memberCode":"DMST-MDY-MDR-0003-01","fullName":"Shivanna Gowda","onboardingStatus":"IN_PROGRESS","isHead":true},"… 1 more"]}
```
`items` always has the five keys in order. `accounts[].access` is `SELF` (the member's own login), `OWNER` or `MANAGER` (a family login).
`familyProgress` lists the approved members of the same family (`id` = memberId).
Automatic steps: `ACCOUNT_ACCESS` (the member or the family has a login), `FIRST_LOGIN` (one of those logins has signed in),
`POLICIES_ACKNOWLEDGED` (current version of every must-acknowledge policy accepted), `PROFILE_COMPLETED` (required fields filled).
`WELCOME_SENT` is set by the welcome action.

### GET `/onboardings/families/:code` — `onboarding.view`
```json
{"familyCode":"DMST-MDY-MDR-0003","members":[{"memberId":"cmxjvp0c7001fto6waaixqau9","memberCode":"DMST-MDY-MDR-0003-01","fullName":"Shivanna Gowda","status":"IN_PROGRESS",
  "items":[{"key":"ACCOUNT_ACCESS","status":"PENDING"},{"key":"WELCOME_SENT","status":"PENDING"},"… 3 more"]},"… 1 more"]}
```

### POST `/onboardings/:memberId/items/:key` — `onboarding.manage`
Body: `{ "status": "PENDING"|"DONE"|"FAILED"|"SKIPPED", "note"?: string ≤500 }`. `note` is required for `FAILED` and `SKIPPED`
(400 `{"fields":{"note":"Required."}}`). Omitting `note` clears the stored note. Unknown key → 404 `Checklist item not found.`;
member not approved → 404 `Approved member not found.` Returns the onboarding detail.

### POST `/onboardings/:memberId/welcome` — `onboarding.manage`
No body. Sends the `ONBOARDING_WELCOME` template to the member's account and every family account (or to the member's own
mobile/email when no account exists), marks `WELCOME_SENT` DONE. Returns the onboarding detail.
409 `This member has no account and no mobile number. Create account access first.`

### POST `/onboardings/:memberId/account` — `onboarding.manage`
No body. Gives the member app access: creates a member account on the member's mobile (the member sets a password with
"Forgot password"), or — when an account already uses that mobile — links that account to the family. Returns the onboarding
detail plus `"message"`: `"Created account ••••••5670 for DMST-MDY-MDR-0003-01"` or `"Linked existing account ••••••2301 to family …"`.
Errors: 409 `This member already has their own account.` · 400 `Add a mobile number to the member record first.`

---

## 11. Reports

### GET `/reports` — `reports.view`
The catalogue (static).
```json
{"items":[{"type":"members","title":"Total member report","group":"Members"},{"type":"families","title":"Family report","group":"Members"},
 {"type":"district","title":"District-wise report","group":"Location"},{"type":"taluk","title":"Taluk-wise report","group":"Location"},
 {"type":"gram-panchayat","title":"Gram Panchayat-wise report","group":"Location"},{"type":"village","title":"Village-wise report","group":"Location"},
 {"type":"gender","title":"Gender-wise report","group":"Demographics"},{"type":"occupation","title":"Occupation-wise report","group":"Demographics"},
 {"type":"education","title":"Education-wise report","group":"Demographics"},{"type":"registrations","title":"Registration report","group":"Workflow"},
 {"type":"approvals","title":"Approval report","group":"Workflow"},{"type":"rejections","title":"Rejection report","group":"Workflow"},
 {"type":"onboarding","title":"Onboarding report","group":"Workflow"}]}
```

### GET `/reports/:type` — `reports.view`
Query: location filter, `q`, `page`, `pageSize` (default 25, max 500). Unknown type → 404 `Report not found.`

Every report has the same envelope, so one screen can render all of them:

| Key | |
|---|---|
| `type`, `title` | |
| `summary` | `[{label, value}]` — headline numbers (value is a number or string) |
| `chart` | `null` or `{ "kind": "bar"\|"pie"\|"line", "series": [{label, value}] }` |
| `columns` | `[{key, label, numeric?}]` — table columns in order; `numeric: true` → right-align |
| `rows` | objects keyed by `columns[].key` (may contain extra keys — ignore them) |
| `total`, `page`, `pageSize` | |

**Row reports** (paginated):

| Type | Rows | `from`/`to` applies to | `q` matches | Order |
|---|---|---|---|---|
| `members` | approved members | member created | name, Member ID | Member ID |
| `families` | families with ≥1 approved member | family created | Family ID | Family ID |
| `registrations` | all registrations | submitted | name, Member ID | newest submitted |
| `approvals` | APPROVED registrations | decided | name, Member ID | newest decided |
| `rejections` | REJECTED registrations | decided | name, Member ID | newest decided |
| `onboarding` | approved members | member updated | name, Member ID | recently updated |

**Grouped reports** (`district`, `taluk`, `gram-panchayat`, `village`, `gender`, `occupation`, `education`): count approved members per
group; `from`/`to` apply to member creation; `q`, `page`, `pageSize` are ignored (all groups are returned, `page: 1`, `pageSize` = number of groups).

```json
{"type":"members","title":"Total member report",
 "summary":[{"label":"Approved members","value":14},{"label":"Families","value":6}],
 "chart":null,
 "columns":[{"key":"memberCode","label":"Member ID"},{"key":"familyCode","label":"Family ID"},{"key":"fullName","label":"Name"},{"key":"gender","label":"Gender"},
            {"key":"dateOfBirth","label":"Date of birth"},{"key":"education","label":"Education"},{"key":"occupation","label":"Occupation"},{"key":"mobile","label":"Mobile"},
            {"key":"district","label":"District"},{"key":"taluk","label":"Taluk"},{"key":"village","label":"Village"}],
 "rows":[{"memberCode":"DMST-MDY-MDR-0001-01","familyCode":"DMST-MDY-MDR-0001","fullName":"Manjunath Hegde","gender":"Male","dateOfBirth":"1971-07-19",
          "education":"Post-graduate","occupation":"Agricultural labour","mobile":"9845012303","district":"Mandya","taluk":"Maddur","village":"Koppa"},"… 4 more"],
 "total":14,"page":1,"pageSize":5}
```
```json
{"type":"district","title":"District-wise members",
 "summary":[{"label":"Approved members","value":14},{"label":"District groups","value":3},{"label":"Largest group","value":"Mandya"}],
 "chart":{"kind":"bar","series":[{"label":"Mandya","value":6},{"label":"Mysuru","value":6},{"label":"Tumakuru","value":2}]},
 "columns":[{"key":"label","label":"District"},{"key":"members","label":"Members","numeric":true},{"key":"families","label":"Families","numeric":true},{"key":"share","label":"Share","numeric":true}],
 "rows":[{"label":"Mandya","members":6,"families":3,"share":"42.9%"},{"label":"Mysuru","members":6,"families":2,"share":"42.9%"},"… 1 more"],
 "total":3,"page":1,"pageSize":3}
```
Other column sets: `families` → familyCode, head, mobile, members, district, taluk, village, createdAt · `registrations` → regNo,
memberCode, familyCode, fullName, district, taluk, submittedAt, status (+ `decidedAt`, `decidedBy` for approvals/rejections, + `reason`
for rejections) · `onboarding` → memberCode, fullName, status, progress (`"4/5"`), district, taluk. Always read `columns` rather than hard-coding.
The `registrations` report has a pie chart by status; `onboarding` a pie by onboarding status; `gender` a pie; the other grouped reports a bar chart (top 12).
Date cells in report rows are UTC calendar dates.

### GET `/reports/:type/export` — `reports.export`

| Query | |
|---|---|
| `format` | **required**: `csv` \| `xlsx` \| `pdf` |
| `includeContact` | `true` \| `false` (default). `true` needs `reports.exportSensitive` (403 `You may not export contact details.`) |
| location filter, `q` | as for the report |

Exports **all** matching rows (up to 50,000), ignoring `page`/`pageSize`. Mobiles are masked unless `includeContact=true`, even for
administrators who see them on screen. Aadhaar is never exported. Every export is written to the audit log.

Response is a file, not JSON:

| format | `Content-Type` | Notes |
|---|---|---|
| `csv` | `text/csv; charset=utf-8` | UTF-8 with BOM, CRLF lines, header row = column labels |
| `xlsx` | `application/vnd.openxmlformats-officedocument.spreadsheetml.sheet` | title, generated line, blank, header, rows |
| `pdf` | `application/pdf` | A4; landscape when more than 6 columns |

`Content-Disposition: attachment; filename="members-report-2026-12-12.xlsx"` (readable from a browser: it is in
`Access-Control-Expose-Headers`). In Flutter web, fetch the bytes with the `Authorization` header (a plain link cannot send it)
and save them as a blob. First lines of a real CSV export:
```
Member ID,Family ID,Name,Gender,Date of birth,Education,Occupation,Mobile,District,Taluk,Village
DMST-MDY-MDR-0001-01,DMST-MDY-MDR-0001,Manjunath Hegde,Male,1971-07-19,Post-graduate,Agricultural labour,••••••2303,Mandya,Maddur,Koppa
```
Missing `format` → 422 `{"fields":{"format":"Required"}}`.

---

## 12. Master configuration

All lists here return `{ "items": [...] }` without pagination.

### Locations

All 31 Karnataka districts and 237 taluks are seeded from `backend/prisma/data/karnataka.ts` with unique 4-letter codes
(district codes unique; taluk codes unique within the district), e.g. Bengaluru Urban `BENG` / Anekal `ANEK`, Bengaluru Rural `BENR`,
Mysuru `MYSU` / Hunsur `HUNS`. The list was compiled without an official source; check it against the Revenue Department list.
Gram panchayats and villages come from the CSV import below.

List query for all four: `q` (name contains), `includeInactive` (`true` default | `false`), plus the parent filter shown.

| Endpoint | Permission | Notes |
|---|---|---|
| GET `/masters/districts` | `masters.view` | order: sortOrder, name |
| POST `/masters/districts` | `masters.manage` | `{ name (2–100), code (2–6 letters/digits, upper-cased), sortOrder? }` |
| PUT `/masters/districts/:id` | `masters.manage` | `{ name, code, sortOrder?, isActive }` |
| GET `/masters/taluks?districtId=` | `masters.view` | order: district name, sortOrder, name |
| POST `/masters/taluks` | `masters.manage` | `{ districtId, name, code, sortOrder? }` — code unique within the district |
| PUT `/masters/taluks/:id` | `masters.manage` | `{ name, code, sortOrder?, isActive }` (district cannot change) |
| GET `/masters/gram-panchayats?talukId=` | `masters.view` | max 1000 rows |
| POST `/masters/gram-panchayats` | `masters.manage` | `{ talukId, name, code? (≤10) , sortOrder? }` — name unique within the taluk |
| PUT `/masters/gram-panchayats/:id` | `masters.manage` | `{ name, code?, sortOrder?, isActive }` |
| GET `/masters/villages?gramPanchayatId=` | `masters.view` | max 1000 rows |
| POST `/masters/villages` | `masters.manage` | `{ gramPanchayatId, name, pincode? (6 digits), sortOrder? }` — name unique within the GP |
| PUT `/masters/villages/:id` | `masters.manage` | `{ name, pincode?, sortOrder?, isActive }` |

There is no delete: set `isActive: false` (inactive entries disappear from the registration form but stay on existing records).
A district/taluk `code` cannot change once families exist under it (409, `fields.code`), because it is part of issued Family IDs.

List items:
```json
// districts
{"id":"cmxjvcxy5003rtoucgwuvg2jh","name":"Mysuru","code":"MYS","isActive":true,"sortOrder":0,"taluks":3,"families":5}
// taluks
{"id":"cmxjvcy8i004wtouccbk9h26g","name":"Maddur","code":"MDR","isActive":true,"sortOrder":0,"districtId":"cmxjvcy8e004utouctyvx9xg1","district":"Mandya","gramPanchayats":2,"families":2}
// gram panchayats
{"id":"cmxjvcy8k004ytouc0g18qwkq","name":"Besagarahalli","code":null,"isActive":true,"sortOrder":0,"talukId":"cmxjvcy8i004wtouccbk9h26g","taluk":"Maddur","district":"Mandya","villages":2,"families":1}
// villages
{"id":"cmxjvcy8r0052toucd40ad68b","name":"Koppa","pincode":"571425","isActive":true,"sortOrder":1,"gramPanchayatId":"cmxjvcy8k004ytouc0g18qwkq","gramPanchayat":"Besagarahalli","taluk":"Maddur","families":1}
```
Create/update return the bare record (no counts):
`{"id":"cmxjvomge0006to6w4bkdw6mk","name":"Chamarajanagar","code":"CNR","isActive":true,"sortOrder":4,"createdAt":"2026-12-12T03:51:41.487Z","updatedAt":"2026-12-12T03:51:41.487Z"}`.
Errors: 409 `This district code is already used.` (`fields.code`), 409 `CONFLICT` "A record with these details already exists." (duplicate GP/village name), 404, 422.

### POST `/masters/locations/import` — `masters.manage`
Bulk import from CSV text (not a file upload). Body: `{ "csv": string, "dryRun": boolean (default true) }`.
First line must be exactly `district,districtCode,taluk,talukCode,gramPanchayat,village,pincode`; one row per village; gram panchayat,
village and pincode may be empty. Existing rows are matched (district by code, taluk by code, GP and village by name) and skipped.
No quoting support — values must not contain commas.

```json
// dryRun (or any validation error): nothing is written
{"dryRun":true,"rows":3,"errors":[],"stats":{"districts":0,"taluks":0,"gramPanchayats":0,"villages":0}}
// dryRun:false
{"dryRun":false,"rows":3,"errors":[],"stats":{"districts":1,"taluks":2,"gramPanchayats":1,"villages":2}}
```
`errors` is `[{ "line": 2, "message": "…" }]`; when it is non-empty the response is a dry run even if `dryRun:false` was sent.
Bad header → 400 `The first line must be: district,districtcode,taluk,talukcode,grampanchayat,village,pincode`.

### Dropdown lists (master categories and options)

| Endpoint | Permission | |
|---|---|---|
| GET `/masters/categories` | `masters.view` | `{"items":[{"key":"GENDER","label":"Gender","description":"Gender of the member.","isSystem":true,"optionCount":3},…]}` |
| POST `/masters/categories` | `masters.manage` | `{ key (A–Z, 0–9, _; 3–31 chars; upper-cased), label, description? }` → `{"key":"BLOOD_GROUP","label":"Blood group","description":"Blood group of the member.","isSystem":false,"sortOrder":100}` |
| GET `/masters/categories/:key/options` | `masters.view` | see below |
| POST `/masters/categories/:key/options` | `masters.manage` | `{ label (1–100), code (A–Z 0–9 _, upper-cased, unique in the list), sortOrder? }` |
| PUT `/masters/options/:id` | `masters.manage` | `{ label, sortOrder?, isActive }` (code is immutable) |
| DELETE `/masters/options/:id` | `masters.manage` | `{"ok":true}`; 409 `This option is used by member records. Deactivate it instead.` |

```json
{"category":{"key":"GENDER","label":"Gender","description":"Gender of the member.","isSystem":true,"sortOrder":10},
 "items":[{"id":"cmxjvcx800009toucfbnwxqo0","categoryKey":"GENDER","code":"MALE","label":"Male","isActive":true,"sortOrder":10,
           "createdAt":"2026-12-12T03:42:35.568Z","updatedAt":"2026-12-12T03:42:35.568Z","usedBy":18},"… 2 more"]}
```
`usedBy` = number of member records using the option (0 → deletable). Categories cannot be renamed or deleted through the API.
The nine system categories feed the registration form fields of the same name; a custom category is stored but no form field uses it.

### Identification format

- **GET `/masters/id-config`** — `masters.view`
  ```json
  {"active":{"id":"…","version":3,"orgPrefix":"","familyTemplate":"{DIST}-{TALUK}-{SEQ}","memberTemplate":"{FAMILY}-{MSEQ}",
             "familyScope":"TALUK","familySeqWidth":4,"memberSeqWidth":2,"isActive":true,"createdById":null,"createdAt":"2026-12-19T11:04:30.142Z"},
   "history":[{"…same fields…":"","version":3,"familiesIssued":0},{"version":2,"isActive":false,"familiesIssued":1,"…":"…"},{"version":1,"…":"…"}],
   "example":{"family":"BENG-ANEK-0001","member":"BENG-ANEK-0001-01"}}
  ```
  The active format (v3 on the dev DB, v1 on a fresh seed) issues `<DIST>-<TALUK>-<4-digit family no. in the taluk>-<2-digit member no.>`
  using the 4-letter codes of the family's **present** district and taluk, e.g. Bengaluru Urban (`BENG`) / Anekal (`ANEK`) → `BENG-ANEK-0001-01`.
  IDs issued under v1/v2 (`DMST-MYS-HNS-0001-01`) are unchanged. The family number continues the taluk's existing sequence.
- **POST `/masters/id-config/preview`** — `masters.view`. Body: the format (below). → `{"family":"BENG-ANEK-0001","member":"BENG-ANEK-0001-01","secondFamily":"BENG-ANEK-0002"}`
- **POST `/masters/id-config`** — `masters.idConfig`. Body: the format + `"confirm": true`. Creates a new version and makes it active;
  IDs already issued never change. Returns the new config row.

Format body:

| Field | Rule |
|---|---|
| `orgPrefix` | 0–8 capital letters/digits |
| `familyTemplate` | 5–60 chars; tokens `{ORG}` `{DIST}` `{TALUK}` `{SEQ}`; must contain `{SEQ}`; `{DIST}` required for scope DISTRICT/TALUK, `{TALUK}` for TALUK; only letters, digits, `-` `/` `_` between tokens |
| `memberTemplate` | 5–60 chars; must contain `{FAMILY}` and `{MSEQ}`; no other tokens |
| `familyScope` | `GLOBAL` \| `DISTRICT` \| `TALUK` — where the family sequence restarts |
| `familySeqWidth` | integer 3–8 (zero padding) |
| `memberSeqWidth` | integer 1–4 |

Errors (422): `{"fields":{"familyTemplate":"District or taluk numbering needs {DIST} in the format, or IDs would collide.","memberTemplate":"The member format must contain {FAMILY} and {MSEQ}."}}`,
`{"fields":{"confirm":"Confirm that existing IDs stay unchanged."}}`.

### Registration field settings

- **GET `/masters/fields`** — `masters.view`. 33 fields, ordered by `section` then `sortOrder`.
  ```json
  {"items":[{"fieldKey":"mobile","label":"Mobile number","section":"contact","visible":true,"required":false,"locked":false,"helpText":"A family may share one number.","sortOrder":130},"… 32 more"]}
  ```
  Sections: `location` = present place (districtId "Present district", talukId, gramPanchayatId, villageId, addressLine, pincode),
  `native` (nativeDistrictId, nativeTalukId, nativeGramPanchayatId, nativeVillageId), `personal` (fullName, genderId, dateOfBirth,
  relationshipId, fatherOrGuardianName "Father / Husband name", maritalStatusId, dateOfMarriage), `contact` (mobile, email, postalAddress),
  `identity` (aadhaar), `other` (educationId "Qualification", occupationId "Job", casteCategoryId "Caste", gotraBedagu "Gotra / Bedagu",
  agricultureLand, ownSite, ownBuilding, rdNumber "RD No.", remarks; gotraId, landHoldingId, propertyOwnershipId hidden by default).
  `locked: true` (districtId, talukId, nativeDistrictId, nativeTalukId, fullName, genderId, dateOfBirth) = always visible and required;
  the toggles must be disabled in the UI. `dateOfMarriage` is required only for a member whose marital status is Married.
- **PUT `/masters/fields`** — `masters.fields`. Body: `{ "items": [{ "fieldKey", "label" (2–60), "visible", "required", "helpText"?: string|null }] }`.
  Send only the rows that changed, or all. For locked fields `visible`/`required` are ignored; `required` is stored as `false` when `visible` is false;
  omitting `helpText` clears it. Unknown key → 400 `Unknown field nope.` Returns the full list.

### Workflow & verification

- **GET `/masters/workflow`** — `masters.view`
  ```json
  {"otpEnabled":true,"requireContactVerification":true,"identityVerificationEnabled":false,"allowMemberSelfRegistration":true,
   "maxMembersPerFamily":20,"sharedMobileWarnThreshold":6,"draftRetentionDays":90,"incompleteAfterDays":7,"minimumAgeYears":0}
  ```
- **PUT `/masters/workflow`** — `masters.workflow`. Body: the **whole** object (every key required; 422 otherwise). Returns it.

| Key | Type / range | Effect |
|---|---|---|
| `otpEnabled` | bool | new member accounts must confirm their mobile by OTP |
| `requireContactVerification` | bool | verify/approve need a verified mobile; defines the `pending` queue |
| `identityVerificationEnabled` | bool | approve needs identity VERIFIED; enables `/approvals/:id/identity`; new registrations start with identity `PENDING` |
| `allowMemberSelfRegistration` | bool | app registrations open/closed (officer entry always works) |
| `maxMembersPerFamily` | 1–100 | |
| `sharedMobileWarnThreshold` | 2–50 | members on one mobile before `SHARED_MOBILE_HIGH_USE` |
| `draftRetentionDays` | 1–365 | |
| `incompleteAfterDays` | 1–90 | draft `stale` flag |
| `minimumAgeYears` | 0–100 | |

---

## 13. Settings & CMS

### POST `/uploads?purpose=` — `cms.edit`
`multipart/form-data` with one file part (any field name; `file` recommended). `purpose` (query, ≤40 chars, default `content`) is a free label,
e.g. `logo`, `banner`, `service`, `announcement`. Allowed: PNG, JPEG, WebP, ICO — the declared type is checked against the file's bytes; SVG is
refused. Max 5 MB.

```json
{"id":"cmxjvprnk004mto6wa6lscwlg","url":"http://localhost:4000/files/cmxjvprnk004mto6wa6lscwlg/497790947d.png","mime":"image/png","size":70,"width":1,"height":1}
```
`width`/`height` are filled for PNG only (`null` otherwise). Store the `id` in an `…Id` field (`logoId`, `imageId`, `bannerImageId`…); the API
returns a matching `…Url` when reading. Errors: 400 `Use a PNG, JPG, WebP or ICO image.` · 400 `The file content does not match its type.` ·
400 `Choose a file to upload.` · 413 `FST_REQ_FILE_TOO_LARGE` · 406 when the request is not multipart.

### Singleton documents: `organization`, `branding`, `home`, `footer`

Editors save a **draft**; **publish** copies the draft to what the apps receive, bumps the version and keeps a revision.

| Endpoint | Permission | |
|---|---|---|
| GET `/cms/documents` | `cms.view` | status of the four documents |
| GET `/cms/documents/:key` | `cms.view` | draft, preview, published |
| PUT `/cms/documents/:key` | `cms.edit` (+ `cms.branding` for `branding`) | body = the whole document; saves the draft |
| POST `/cms/documents/:key/publish` | `cms.publish` (+ `cms.branding` for `branding`) | no body → `{"key":"branding","publishedVersion":2}` |
| GET `/cms/documents/:key/revisions` | `cms.view` | last 50 published versions |
| POST `/cms/documents/:key/revisions/:version/restore` | `cms.edit` (+ `cms.branding`) | copies that version into the draft (still needs publish) → `{"ok":true}` |

```json
// GET /cms/documents
{"items":[{"key":"organization","publishedVersion":1,"publishedAt":"2026-12-12T03:42:37.293Z","updatedAt":"2026-12-12T03:42:37.299Z","hasUnpublishedChanges":false},
          {"key":"branding","publishedVersion":1,"publishedAt":"2026-12-12T03:42:37.312Z","updatedAt":"2026-12-12T03:52:39.741Z","hasUnpublishedChanges":true},"… home, footer"]}

// GET /cms/documents/branding
{"key":"branding",
 "draft":{"logoId":null,"appName":"DMST","tagline":"One community. One register.","faviconId":null,"logoDarkId":null,"accentColor":null,"logoLightId":null,
          "primaryColor":"#101B3A","splashImageId":null,"secondaryColor":"#2864F0","organizationName":"DMST Community Trust"},
 "preview":{"logoId":null,"logoUrl":null,"appName":"DMST","…":"same as draft, with a …Url next to every …Id"},
 "published":{"…":"last published document, or null"},
 "publishedVersion":1,"publishedAt":"2026-12-12T03:42:37.312Z","updatedAt":"2026-12-12T03:42:37.315Z","hasUnpublishedChanges":false}

// PUT /cms/documents/branding  →
{"key":"branding","draft":{"appName":"DMST","organizationName":"DMST Community Trust","tagline":"One community. One register. One card.","logoId":"cmxjvprnk004mto6wa6lscwlg","…":"…"},
 "preview":{"logoId":"cmxjvprnk004mto6wa6lscwlg","logoUrl":"http://localhost:4000/files/cmxjvprnk004mto6wa6lscwlg/497790947d.png","…":"…"}}

// GET /cms/documents/branding/revisions
{"items":[{"id":"cmxjvpw90004qto6w4tltd1dw","version":2,"publishedAt":"2026-12-12T03:52:40.835Z","publishedBy":"Super Admin","data":{"…document…":""}},
          {"id":"cmxjvcykj006stouchp53gp6l","version":1,"publishedAt":"2026-12-12T03:42:37.315Z","publishedBy":null,"data":{"…":"…"}}]}
```
Key order inside `draft`/`published` is not stable (stored as JSON). Unknown key → 404 `Content not found.`; unknown version → 404 `Revision not found.`
Validation errors are 422 with paths such as `primaryColor`, `address.postalCode`, `social.0.url`.

**Document schemas** (every field optional unless marked; strings default to `""`, file ids to `null`):

- `organization`: `name`* (2–120), `shortName` (≤40), `shortIntro` (≤400), `aboutUs` (Markdown ≤20000), `address` `{line1, line2, cityOrVillage, taluk,
  district, state, country, postalCode (6 digits or "")}`, `contactPhone`, `supportPhone` (≤20), `email` (email or ""), `website`, `mapUrl`
  (http/https URL or ""), `officeHours` (≤120), `social` `[{platform, url}]` (≤10; platform ∈ facebook, instagram, x, youtube, linkedin, whatsapp, telegram, website).
- `branding`: `appName`* (2–40), `organizationName`* (2–120), `tagline` (≤120), `logoId`, `logoLightId`, `logoDarkId`, `splashImageId`, `faviconId`,
  `primaryColor` (`#RRGGBB`, default `#101B3A`), `secondaryColor` (default `#2864F0`), `accentColor` (`#RRGGBB` or null).
- `home`: `welcomeMessage` (≤120), `hero` `{heading (≤120), description (≤400), bannerImageId, cta {label (≤40), destination, url}}`, `aboutPreview` (≤600),
  `vision` `{title (≤60), body (≤1200), imageId}`, `mission` `{title, body, points[] (≤8 × ≤200)}`, `featuredServiceIds` (≤2 service ids),
  `announcementsCount` (0–10, default 3), `quickActions` `[{label (≤30), icon (≤40), destination, url}]` (≤8),
  `sections` `[{key, visible}]` with key ∈ identity, quickActions, about, featuredServices, vision, mission, announcements, footer (array order = display order).
  `destination` ∈ registration, services, profile, family, member-card, notifications, support, about, url.
- `footer`: `organizationName`, `logoId`, `description` (≤400), `address` (≤300), `contactNumber`, `email`, `website`, `social` (as above), `copyright` (≤160),
  `usefulLinks` `[{label (≤40), url}]` (≤10), `showPolicyLinks` (bool), `visibility` `{about, contact, links, policies, social}` (bools),
  `layout` (`stacked` | `columns`).

All Markdown fields are sanitised on save: raw HTML tags and `javascript:`/`data:` links are removed.

### CMS pages

| Endpoint | Permission | |
|---|---|---|
| GET `/cms/pages` | `cms.view` | all pages by title |
| GET `/cms/pages/:id` | `cms.view` | |
| POST `/cms/pages` | `cms.edit` | `{ title (2–120), slug, summary? (≤300), body (Markdown ≤50000) }` |
| PUT `/cms/pages/:id` | `cms.edit` | same body; saves the draft only |
| POST `/cms/pages/:id/publish` | `cms.publish` | copies draft → published, status PUBLISHED |
| POST `/cms/pages/:id/unpublish` | `cms.publish` | status DRAFT (published text kept) |

`slug`: lowercase letters, digits and single hyphens, ≤80, unique (409 on duplicate). All return the page:
```json
{"id":"cmxjvpyni0050to6wnbsan7xk","slug":"membership-rules","title":"Membership rules","summary":"Who can become a member and how.",
 "draftBody":"## Rules\n\nAny family of the community may register through the app or at the office.",
 "publishedBody":"## Rules\n\nAny family of the community may register through the app or at the office.","publishedTitle":"Membership rules",
 "status":"PUBLISHED","publishedAt":"2026-12-12T03:52:45.093Z","updatedAt":"2026-12-12T03:52:45.094Z","createdAt":"2026-12-12T03:52:43.951Z"}
```
Note the request field is `body` but the stored fields are `draftBody` / `publishedBody`. "Unpublished changes" = `draftBody != publishedBody`.
The seed creates the page `about-us`. There is no delete.

### Announcements

| Endpoint | Permission | |
|---|---|---|
| GET `/cms/announcements` | `cms.view` | all, ordered by status (DRAFT, PUBLISHED, ARCHIVED) then newest; each with `imageUrl` |
| POST `/cms/announcements` | `cms.edit` | creates a DRAFT |
| PUT `/cms/announcements/:id` | `cms.edit` | |
| POST `/cms/announcements/:id/status` | `cms.publish` | `{ "status": "DRAFT"\|"PUBLISHED"\|"ARCHIVED" }` |

Body: `{ title (3–140), body (Markdown 3–5000), imageId?: string|null, pinned?: bool (default false), expiresAt?: ISO datetime with offset | null }`.
On `PUT`, omitting `expiresAt` **clears** it and omitting `pinned` resets it to `false`; omitting `imageId` keeps the image.
```json
{"id":"cmxjvq0tn0056to6wn7oymrwt","title":"Blood donation camp this Sunday","body":"A blood donation camp will be held at the office on Sunday from 9 am to 1 pm.",
 "imageId":"cmxjvprnk004mto6wa6lscwlg","pinned":true,"status":"PUBLISHED","publishedAt":"2026-12-12T03:52:47.943Z","expiresAt":null,
 "createdAt":"2026-12-12T03:52:46.764Z","updatedAt":"2026-12-12T03:52:47.944Z"}
```
`publishedAt` is set the first time it is published and kept afterwards. No delete — archive instead.

### Service categories

| Endpoint | Permission | |
|---|---|---|
| GET `/cms/service-categories` | `cms.view` | `{"items":[{"id":"cmxjvken900letougbcucgir2","name":"Education","slug":"education","icon":"school","sortOrder":0,"isActive":true,"serviceCount":2},…]}` |
| POST `/cms/service-categories` | `cms.services` | `{ name (2–60), slug?, icon? (≤40), sortOrder?, isActive? }` — slug generated from the name when omitted |
| PUT `/cms/service-categories/:id` | `cms.services` | same body (omitted `sortOrder` → 0, `isActive` → true) |
| DELETE `/cms/service-categories/:id` | `cms.services` | `{"ok":true}`; 409 `Move or archive this category's services first, or deactivate it.` |

### Services

| Endpoint | Permission | |
|---|---|---|
| GET `/cms/services` | `cms.view` | query `q` (title), `status`, `categoryId`; ordered by sortOrder, title |
| GET `/cms/services/:id` | `cms.view` | full record + `faqs[]`, `category`, `imageUrl` |
| POST `/cms/services` | `cms.services` | creates a DRAFT |
| PUT `/cms/services/:id` | `cms.services` | FAQs are replaced by the array sent |
| POST `/cms/services/:id/status` | `cms.services` **and** `cms.publish` | `{ "status": "DRAFT"\|"PUBLISHED"\|"ARCHIVED" }`; leaving PUBLISHED clears `isFeatured` |
| POST `/cms/services/reorder` | `cms.services` | `{ "ids": [serviceId, …] }` → `sortOrder` = position → `{"ok":true}` |

List item:
```json
{"id":"cmxjvkenx00litoug5s0a04wa","slug":"education-scholarship","title":"Education scholarship","category":"Education","categoryId":"cmxjvken900letougbcucgir2",
 "status":"PUBLISHED","isFeatured":true,"sortOrder":0,"imageUrl":null,"faqCount":2,"updatedAt":"2026-12-12T03:48:24.765Z","publishedAt":"2026-12-02T03:48:15.059Z"}
```
Detail:
```json
{"id":"cmxjvkenx00litoug5s0a04wa","slug":"education-scholarship","title":"Education scholarship","categoryId":"cmxjvken900letougbcucgir2",
 "shortDescription":"Merit scholarship for students of member families who passed SSLC or PUC this year.",
 "description":"## About the scholarship\n\nEvery year the Trust awards scholarships to students of member families on the basis of marks.",
 "imageId":null,"icon":"school",
 "benefits":["₹5,000 for SSLC students scoring 85% or more","₹10,000 for PUC students scoring 85% or more"],
 "eligibility":["The student is an approved member","Family registered for at least six months"],
 "documents":["Marks card","Bank passbook (first page)","Member ID"],
 "instructions":"Submit the documents at the office or hand them to your taluk volunteer.",
 "contactName":"Education desk","contactPhone":"+91 821 400 0102","contactEmail":"education@dmst.local",
 "actionLabel":"Call the education desk","actionType":"PHONE","actionTarget":"+91 821 400 0102",
 "isFeatured":true,"sortOrder":0,"status":"PUBLISHED","publishedAt":"2026-12-02T03:48:15.059Z","createdAt":"2026-12-12T03:48:24.765Z","updatedAt":"2026-12-12T03:48:24.765Z",
 "faqs":[{"id":"cmxjvkenx00ljtouggffaob1p","serviceId":"cmxjvkenx00litoug5s0a04wa","question":"When is the last date?","answer":"Applications close on 31 July every year.","sortOrder":0},"… 1 more"],
 "category":{"id":"cmxjvken900letougbcucgir2","name":"Education","slug":"education","icon":"school","sortOrder":0,"isActive":true},
 "imageUrl":null}
```
Create/update body:

| Field | Rule |
|---|---|
| `title`* | 3–120 |
| `slug` | optional; generated from the title when omitted; unique |
| `categoryId` | id / null |
| `shortDescription`* | 10–240 |
| `description` | Markdown ≤30000 (default "") |
| `imageId`, `icon` (≤40) | optional / null |
| `benefits`, `eligibility`, `documents` | arrays of strings (≤30 × ≤300), default `[]` |
| `instructions` | Markdown ≤20000 / null |
| `contactName` (≤100), `contactPhone` (≤20), `contactEmail` | optional / null |
| `actionType` | `NONE` (default) \| `URL` \| `PHONE` \| `EMAIL` \| `REGISTRATION` |
| `actionLabel` | ≤40; required unless `actionType` is `NONE` |
| `actionTarget` | `URL`: must start with `https://` · `PHONE`: phone number · `EMAIL`: email · `REGISTRATION`: ignored (stored null) |
| `isFeatured` | bool (default false) |
| `sortOrder` | int (default 0) |
| `faqs` | `[{ question (3–300), answer (1–3000) }]` (≤30), default `[]` |

Create/update/status return the service row without `faqs`/`category`. Validation example (422):
`{"fields":{"title":"String must contain at least 3 character(s)","shortDescription":"Write at least 10 characters.","actionLabel":"Give the button a label.","actionTarget":"Use a link starting with https://"}}`.
On `PUT`, send `actionLabel: null` / `actionTarget: null` explicitly when switching to `NONE` (omitted values are kept).

### Legal policies

A policy page has numbered **versions**. Only a DRAFT version is editable; publishing makes it the current version and archives the previous one.

| Endpoint | Permission | |
|---|---|---|
| GET `/cms/policies` | `cms.view` | list with current version and acknowledgement count |
| GET `/cms/policies/:id` | `cms.view` | page + all versions (newest first) with full text |
| POST `/cms/policies` | `cms.policies` | creates the page (DRAFT) with an empty draft version 1 |
| PUT `/cms/policies/:id` | `cms.policies` | settings only |
| POST `/cms/policies/:id/versions` | `cms.policies` | starts a new draft version copied from the current text; 409 `A draft version already exists. Edit it instead.` |
| PUT `/cms/policy-versions/:versionId` | `cms.policies` | edits a draft version; 409 for published/archived versions |
| POST `/cms/policy-versions/:versionId/publish` | `cms.policiesPublish` | → `{"ok":true}`; 400 `The policy text is too short to publish.` (< 50 chars); 409 if not a draft |
| POST `/cms/policies/:id/archive` | `cms.policiesPublish` | page status ARCHIVED (history and acknowledgements kept) |
| POST `/cms/policies/:id/restore` | `cms.policiesPublish` | back to PUBLISHED (or DRAFT if never published) |
| GET `/cms/policies/:id/acknowledgements` | `cms.view` | query `versionId?`, `page`, `pageSize` (default 25, max 100) |

Page settings body (POST/PUT): `{ title (3–120), slug, requiresAcknowledgement? (false), reacknowledgeOnNewVersion? (true), showInFooter? (true), sortOrder? (0) }`.
Version body: `{ title (3–120), content (Markdown ≤100000), changeSummary?: string ≤500 | null, effectiveDate?: "YYYY-MM-DD" | null }`.

```json
// GET /cms/policies — item
{"id":"cmxjvcyli006wtoucixvbtudj","slug":"terms-and-conditions","title":"Terms & Conditions","status":"PUBLISHED","requiresAcknowledgement":true,
 "reacknowledgeOnNewVersion":true,"showInFooter":true,"sortOrder":10,
 "currentVersion":{"id":"cmxjvcylm006ytouc2ipk56as","version":1,"publishedAt":"2026-12-12T03:42:37.351Z","effectiveDate":"2026-12-12T03:42:37.351Z"},
 "hasDraft":false,"versionCount":1,"acknowledgements":3,"updatedAt":"2026-12-12T03:42:37.361Z"}

// GET /cms/policies/:id
{"id":"cmxjvcyli006wtoucixvbtudj","slug":"terms-and-conditions","title":"Terms & Conditions","requiresAcknowledgement":true,"reacknowledgeOnNewVersion":true,
 "showInFooter":true,"status":"PUBLISHED","sortOrder":10,"currentVersionId":"cmxjvcylm006ytouc2ipk56as","createdAt":"…","updatedAt":"…",
 "versions":[{"id":"cmxjvcylm006ytouc2ipk56as","policyId":"cmxjvcyli006wtoucixvbtudj","version":1,"title":"Terms & Conditions","content":"## 1. Acceptance\n\nBy creating an account…",
              "changeSummary":"First version.","status":"PUBLISHED","effectiveDate":"2026-12-12T03:42:37.351Z","publishedAt":"2026-12-12T03:42:37.351Z",
              "createdAt":"…","updatedAt":"…","acknowledgements":3}]}

// POST /cms/policies/:id/versions
{"id":"cmxjvqb6s005uto6wginopp0a","policyId":"cmxjvq933005nto6w56gsk69v","version":2,"title":"Code of Conduct","content":"## Conduct\n\nMembers treat one another…",
 "changeSummary":null,"status":"DRAFT","effectiveDate":null,"publishedAt":null,"createdAt":"2026-12-12T03:53:00.197Z","updatedAt":"2026-12-12T03:53:00.197Z"}

// GET /cms/policies/:id/acknowledgements
{"items":[{"id":"cmxjvk9ex000otougbxfkopxy","accountName":"Prakash Shetty","mobileLast4":"2305","version":1,"acknowledgedAt":"2026-12-12T03:48:17.961Z","ip":"127.0.0.1"},"… 2 more"],
 "total":3,"page":1,"pageSize":25}
```
`currentVersion` is `null` until the first publish. `effectiveDate` defaults to the publish time. Publishing also sets the page `title` to the version's title.
The seed creates `terms-and-conditions` and `privacy-policy` (both must be acknowledged) and `refund-policy`.

---

## 14. Notifications and support

### GET `/notifications/templates` — `notifications.view`
```json
{"items":[{"key":"CORRECTION_REQUESTED","name":"Correction requested","description":"Sent when an officer sends a registration back for correction.",
           "variables":["name","regNo","reason","orgName"],
           "smsEnabled":true,"smsBody":"{{orgName}}: registration {{regNo}} for {{name}} needs a correction: {{reason}}. Open the app to update and resubmit.",
           "emailEnabled":false,"emailSubject":null,"emailBody":null,
           "pushEnabled":true,"pushTitle":"Correction needed","pushBody":"{{regNo}} for {{name}}: {{reason}}","updatedAt":"2026-12-12T03:42:37.281Z"},"… 5 more"]}
```
Template keys (fixed; templates cannot be created or deleted): `OTP`, `REGISTRATION_CONFIRMATION`, `REGISTRATION_APPROVED`, `REGISTRATION_REJECTED`,
`CORRECTION_REQUESTED`, `ONBOARDING_WELCOME`. Placeholders are `{{name}}`; `variables` lists what each template may use.

### PUT `/notifications/templates/:key` — `notifications.templates`
Body (all listed keys required unless marked): `{ name (2–120), description?: string|null, variables: string[], smsEnabled, smsBody?: string|null,
emailEnabled, emailSubject?: string|null, emailBody?: string|null, pushEnabled, pushTitle?: string|null, pushBody?: string|null }`.
Returns the template. Unknown key → 404.

### GET `/notifications/outbox` — `notifications.view`
Every SMS/email/push the system produced, newest first. Query: `page`, `pageSize` (max 200), `channel` (`sms`|`email`|`push`), `status` (`SENT`|`FAILED`).
```json
{"items":[{"id":"cmxjvpfvn003pto6wwnqopsxt","channel":"sms","recipient":"••••••5670","templateKey":"ONBOARDING_WELCOME","subject":null,
           "body":"Welcome to DMST Community Trust, Shivanna Gowda! Your Member ID is DMST-MDY-MDR-0003-01 (Family DMST-MDY-MDR-0003). Sign in to the app to see your member card and services.",
           "status":"SENT","provider":"console","error":null,"createdAt":"2026-12-12T03:52:19.619Z"},"… 4 more"],
 "page":1,"pageSize":5,"total":130,"pages":26}
```
Recipients are always masked; OTP codes are redacted (`••••••`) in `body`. For push rows `recipient` is the literal `"account"`.
Nothing is really sent in development: the `console` provider logs the message.

### GET `/notifications/support` — `notifications.view`
Support requests raised from the member app, newest first. Query: `page`, `pageSize`, `status`.
```json
{"items":[{"id":"cmxjvkelt00kztoug3n2hhbhp","ticketNo":"SR-000001","accountId":"cmxjvk91e000ktoug6y4u6pj3","category":"DATA_CORRECTION",
           "subject":"Wrong date of birth for my son","message":"My son Sanjay's year of birth was entered as 2003. It should be 2004. How do I change it?",
           "status":"OPEN","adminReply":null,"createdAt":"2026-12-11T03:48:15.059Z","updatedAt":"2026-12-12T03:48:24.689Z",
           "account":{"id":"cmxjvk91e000ktoug6y4u6pj3","displayName":"Manjunath Hegde","mobile":"9845012303","email":null}},"… 5 more"],
 "page":1,"pageSize":20,"total":6,"pages":1}
```
Note: `account.mobile`/`email` are **not** masked here, whatever the permissions.

### PATCH `/notifications/support/:id` — `notifications.support`
Body: `{ "status": "OPEN"|"IN_PROGRESS"|"RESOLVED"|"CLOSED", "adminReply"?: string ≤5000 | null }`. `status` is required; omitting `adminReply` keeps it.
Returns the ticket without `account`. There is one reply field, not a thread.

---

## 15. Roles and administrators

### GET `/roles` — `roles.view`
```json
{"items":[{"id":"cmxjvcwuo0002toucdb0tnmat","key":"APPROVAL_OFFICER","name":"Approval Officer","description":"Reviews and decides registrations.","isSystem":true,
           "createdAt":"2026-12-12T03:42:35.089Z","updatedAt":"2026-12-12T03:42:42.897Z",
           "permissions":["dashboard.view","registrations.view","… 9 more"],"adminCount":1},"… 6 more"]}
```
Ordered by name. There is no "list permissions" endpoint: the catalogue is the table in section 5 (the super admin's `/me` also returns all codes).

| Endpoint | Permission | |
|---|---|---|
| POST `/roles` | `roles.manage` | `{ key (A–Z 0–9 _, 3–40, upper-cased, unique), name, description?: string|null, permissions: string[] }` |
| PUT `/roles/:id` | `roles.manage` | `{ name, description?, permissions }` — `permissions` **replaces** the whole set |
| DELETE `/roles/:id` | `roles.manage` | `{"ok":true}` |

`name` uses the person-name rule (letters, spaces, `.` `'` `-`; no digits or `&`). Unknown permission code → 422.
Returns `{"id":"…","key":"FIELD_VOLUNTEER","name":"Field Volunteer","description":"…","isSystem":false,"createdAt":"…","updatedAt":"…","permissions":["dashboard.view","registrations.view","registrations.create"]}`.
Errors: 409 `This role key is already used.` · 409 `The Super Admin role cannot be edited.` · 409 `This role is system-managed or assigned to administrators.`
(delete of a system role or a role in use). Other system roles can be edited but not deleted.

### GET `/administrators` — `roles.view`
Query: `page`, `pageSize` (max 200). Ordered by name.
```json
{"items":[{"id":"cmxjvk7k80001tougemhpvduc","name":"Anitha Krishnamurthy","email":"orgadmin@dmst.local","phone":"9900010001","isSuperAdmin":false,"status":"ACTIVE",
           "role":{"id":"cmxjvcws00001toucalkadw3h","key":"ORG_ADMIN","name":"Organization Administrator"},"lastLoginAt":null,"createdAt":"2026-12-12T03:48:15.558Z"},"… 6 more"],
 "page":1,"pageSize":20,"total":7,"pages":1}
```

### POST `/administrators` — `roles.manage`
Body: `{ name, email, phone?: string ≤30 | null, password (8–128, a letter and a digit), roleId }`. Email is lower-cased.
→ `{"id":"cmxjvqikm0067to6w0l6gdyzg","name":"Ravi Shankar","email":"volunteer@dmst.local","phone":"9900010006","status":"ACTIVE","role":{"id":"…","key":"FIELD_VOLUNTEER","name":"Field Volunteer"}}`
Errors: 409 `An administrator with this email already exists.` · 404 `Role not found.` · 422.

### PATCH `/administrators/:id` — `roles.manage`
Partial. Body: any of `{ name, phone, status: "ACTIVE"|"DISABLED", roleId: string|null, password }`. Email cannot be changed. `password` resets it (no current password needed).
→ `{"id":"…","name":"Ravi Shankar","email":"volunteer@dmst.local","phone":"9900010007","status":"DISABLED","isSuperAdmin":false,"role":{…}}`.
409 `The Super Admin account cannot be disabled.` A disabled administrator is signed out at once. There is no delete and no way to grant super admin through the API.

---

## 16. Audit log

### GET `/audit` — `audit.view`
Newest first. Query:

| Param | |
|---|---|
| `page`, `pageSize` | max 200 |
| `q` | summary contains |
| `actorType` | `ADMIN` \| `MEMBER` \| `SYSTEM` |
| `action` | action contains (e.g. `approval` matches `approval.approve`, `approval.reject`…) |
| `entityType` | exact (e.g. `Registration`, `Member`, `AdminUser`, `Role`, `District`, `MasterOption`, `ContentDocument`, `Service`, `PolicyVersion`, `Report`, `SupportTicket`) |
| `from`, `to` | `YYYY-MM-DD` (whole local days) or a full ISO timestamp |

```json
{"items":[{"id":"cmxjvpape003bto6woo5telij","actorType":"ADMIN","actorId":"cmxjvcx7e0007touc5zug3pvo","actorName":"Super Admin","action":"approval.approve",
           "entityType":"Registration","entityId":"cmxjvp1as001oto6wn64ggq5z","summary":"Approved REG-2026-000034 (DMST-MDY-MDR-0003-02)",
           "before":null,"after":null,"ip":"127.0.0.1","createdAt":"2026-12-12T03:52:12.914Z"}],
 "page":1,"pageSize":1,"total":14,"pages":14}
```
`before`/`after` are free-form JSON snapshots (or `null`) whose shape depends on the action — render them as a generic key/value or JSON view.
Action names in use: `admin.login`, `admin.loginFailed`, `admin.logout`, `admin.changePassword`, `admin.create`, `admin.update`, `role.create|update|delete`,
`registration.submit|edit|resubmit`, `approval.verify|approve|reject|correction|note|identity|contactVerified`, `onboarding.item|welcome|account`,
`report.export`, `master.create|update|delete|import|idConfig|fields|workflow`, `cms.upload|saveDraft|publish|restore`, `cms.page.*`, `cms.announcement.*`,
`cms.category.*`, `cms.service.*`, `policy.*`, `notification.template.update`, `support.update`, `account.register`.

### GET `/audit/:id` — `audit.view`
`{"item":{…same object…}}`. An unknown id answers **200** `{"item":null}` (not 404).

---

## 17. Files

### GET `/files/:id/:name`
Public, no auth. `:id` is the upload id; `:name` is ignored by the server (it is `<hash>.<ext>` so a replaced image gets a new URL). Always use the `url` /
`…Url` value the API returns rather than building it. Headers: the stored `Content-Type` (`image/png`…), `Cache-Control: public, max-age=31536000, immutable`,
`Cross-Origin-Resource-Policy: cross-origin` — usable directly in `Image.network`. Unknown id → 404 `File not found.`
URLs are absolute and start with `PUBLIC_BASE_URL` from `backend/.env`.

Uploading is `POST /api/v1/admin/uploads` (section 13). Report downloads are `GET /api/v1/admin/reports/:type/export` (section 11).

---

## 18. Demo accounts and data

### Administrators

All use the password in `SUPERADMIN_PASSWORD` of `backend/.env` — currently the `.env.example` default, **`ChangeMe@2026`**.

| Email | Name | Role | Good for testing |
|---|---|---|---|
| `superadmin@dmst.local` | Super Admin | Super Admin (`isSuperAdmin`) | everything |
| `orgadmin@dmst.local` | Anitha Krishnamurthy | Organization Administrator | everything except roles management, ID format, publishing policies |
| `approvals@dmst.local` | Suresh Babu | Approval Officer | approval queues and actions; no create/edit; decided most demo registrations |
| `registration@dmst.local` | Deepa Narayan | Registration Officer | create/edit; entered the officer-entered demo families, so `canDecide` is false for her on those |
| `onboarding@dmst.local` | Vinay Prasad | Onboarding Officer | onboarding screens; sees contact details; no approvals menu |
| `reports@dmst.local` | Padma Iyengar | Report Viewer | dashboard + reports only; contact masked; 403 everywhere else |
| `volunteer@dmst.local` | Ravi Shankar | Field Volunteer (custom role) | **disabled** — login returns 403 `ACCOUNT_DISABLED` (created by the smoke test, not by `db:demo`) |

### Member accounts (for the member app; password `Member@2026`)

`9845012301` Ramesh Gowda · `9845012302` Lakshmi Devi · `9845012303` Manjunath Hegde · `9845012304` Savitha Rao · `9845012305` Prakash Shetty ·
`9845012306` Nagaraj Naik · `9845012307` Shobha Patil · `9845012308` Kiran Kumar (drafts only).

### What `npm run db:seed` creates
37 permissions, 6 system roles, the super admin, 9 dropdown lists (63 options), 21 registration field settings, ID format v1
(`DMST-<DIST>-<TALUK>-0001` / `…-01`, numbered per taluk), workflow settings, 4 districts (Mysuru MYS, Mandya MDY, Hassan HSN, Tumakuru TMK) with 9 taluks,
14 gram panchayats and 29 villages, 6 notification templates, the four CMS documents (published v1; organisation name "DMST Community Trust" is a placeholder),
the `about-us` page and three policies.

### What `npm run db:demo` creates
5 administrators, 8 member accounts, 13 families / 32 registrations (through the real submit/verify/approve/reject/correction/resubmit services, back-dated over
the last 40 days), 3 drafts, 6 support requests, 4 announcements, 3 service categories, 5 services, 2 failed outbox rows.
Registrations by status after `db:demo`: SUBMITTED 11 (7 in the pending queue, one of them resubmitted after a correction; 4 with an unverified mobile), VERIFIED 3,
CORRECTION_REQUESTED 3, APPROVED 12, REJECTED 3. Onboarding of the 12 approved members: COMPLETED 5, IN_PROGRESS 6 (one with skipped steps), FAILED 1.

Useful records: `REG-2026-000030` (Arjun Ramesh — two warnings), `REG-2026-000032` (Suresh Gowda — `FAMILY_LINK_UNVERIFIED`), `REG-2026-000016`
(Raghavendra Bhat — correction + resubmission with a diff), family `DMST-MYS-HNS-0001` (5 members, mixed statuses).

### State of the development database right now
The smoke test ran its mutations against the same database, so it holds a little more than the two scripts create: family `DMST-MDY-MDR-0003`
(Shivanna Gowda approved with app account, Parvathi approved, Naveen rejected), Shantha Nagaraj sent back for correction, districts Chamarajanagara (CNR) and
Kodagu (KDG), dropdown list `BLOOD_GROUP`, ID format v2 (identical to v1), page `membership-rules`, one more announcement, service category "Livelihood & skills",
service "Self-help group loans", policy `code-of-conduct` (v1 published, v2 draft), role `FIELD_VOLUNTEER`, branding v4 with a 1×1 px test logo.
Current totals: 35 registrations (SUBMITTED 10, VERIFIED 3, CORRECTION_REQUESTED 4, APPROVED 14, REJECTED 4), 14 families.
To return to the pristine demo state: drop and recreate the database, then `npx prisma db push && npm run db:seed && npm run db:demo`.

---

## 19. Things to know

- **No delete** for registrations, families, members, locations, pages, announcements, services, policies, administrators. Use status/`isActive`.
- **Draft is not a registration status.** The "Drafts" tab is `GET /drafts` (read-only); its count is `registrations/counts.drafts`.
- **NOT_STARTED onboarding** is practically never seen: approving a member immediately completes `PROFILE_COMPLETED`, so members start at `IN_PROGRESS`.
- `GET /approvals/:id` and `GET /registrations/:id` are the same payload behind different permissions — call the one matching the screen so an officer with only
  one of the permissions is not blocked.
- `POST /cms/services/:id/status` needs two permissions (`cms.services` and `cms.publish`); documents need `cms.branding` in addition for `branding`.
  `PUT`/`publish`/`restore` of documents answer 403 (not 404) for a missing permission.
- `notifications.send` exists in the catalogue but no endpoint uses it; there is no "send push to all members" endpoint. Members see published announcements in the app.
- `/notifications/support` returns unmasked account mobiles regardless of `registrations.viewContact`.
- `GET /audit/:id` returns 200 `{"item":null}` for an unknown id.
- Validation field paths are prefixed (`member.fullName`) for schema errors and bare (`genderId`) for registration business rules — match on the last segment.
- Date filters use the **server's** local time zone for day boundaries; report date cells are UTC dates. On a server running in IST a registration
  submitted between 00:00 and 05:30 shows the previous day in report rows.
- Unknown query parameters are ignored; unknown body keys are ignored (stripped).
- Login is rate-limited to 10 attempts per 15 minutes per IP in production.
