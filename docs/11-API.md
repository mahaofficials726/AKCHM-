# 11 — DMST Admin API (NestJS, `DMST/server`) — reference

Status: **v1.1 (live, all routes implemented, 27 e2e tests passing)**. Implements `10-REBUILD-SPEC.md`. Base URL `http://localhost:4100/api/v1`.
Everything here is what the server actually does; if you find a mismatch, the code wins and this file gets fixed.

**Run:** `cd DMST/server && npm install && npx prisma migrate deploy && npm run seed && npm run seed:test && npm run build && npm start` (port 4100, CORS `http://localhost:3100`). Tests: `npm test` (uses `dmst_v2_test`). Route smoke: `npm run smoke`.

**Logins (dev):** `superadmin@dmst.local` / `ChangeMe@2026` (Super Admin, from `.env`). Test accounts from `npm run seed:test`, password `Test@12345`: `admin@dmst.local` (Administrator), `officer@dmst.local` (Registration Officer), `deo@dmst.local` (Data Entry Operator), `viewer@dmst.local` (Viewer). Test families/members have `isTestData: true` and remarks starting `TEST DATA` (filter `isTestData=false` to hide them).

Unknown body/query keys are silently stripped (not rejected).

## 0. Conventions

- JSON in/out. Dates: ISO-8601 timestamps; date-only fields `YYYY-MM-DD`.
- Auth: `Authorization: Bearer <accessToken>` (JWT HS256, 15 min). Refresh rotates (old refresh token is revoked).
- Lists: `?page=1&pageSize=20&q=&sort=&dir=asc|desc` + filters → `{ items, total, page, pageSize }` (pageSize max 200). Some lists add extra keys (`groups`, `columns`) but always keep those four.
- Errors: `{ "error": { "code", "message", "details"? } }`.
  | HTTP | code | notes |
  |---|---|---|
  | 400 | `BAD_REQUEST` | |
  | 401 | `UNAUTHORIZED` / `INVALID_CREDENTIALS` | |
  | 403 | `FORBIDDEN` / `ACCOUNT_DISABLED` | `details.required: string[]` lists the missing permission codes |
  | 404 | `NOT_FOUND` | |
  | 409 | `CONFLICT` | e.g. duplicate Aadhaar, wrong status for transition; may carry `details.fields` |
  | 413/415 | `FILE_TOO_LARGE` / `UNSUPPORTED_FILE` | uploads |
  | 422 | `VALIDATION_FAILED` | `details.fields: { fieldName: message }`; nested member errors use `members.0.fullName` |
  | 429 | `RATE_LIMITED` | login: 10 / 15 min per IP (prod), 100 in dev |
- Exports: `GET …/export?format=xlsx|csv|pdf&<same filters as the list>` → file stream with `Content-Disposition: attachment; filename="…"`. Each export checks `<module>.export` and writes an audit row. Aadhaar appears only when caller holds `<module>.viewSensitive` AND passes `includeSensitive=true`.
- Booleans in query strings: `true` / `false`.
- Every non-auth, non-public route is guarded by `@RequirePermission(code…)` (ALL listed codes needed) or `@RequireAnyPermission(code…)` (ANY one). Super Admin role holds every code.

## 1. Permissions

Code = `<module>.<action>`; 8 modules × 10 actions = 80 codes, all grantable.
Modules: `dashboard, approvals, members, registrations, families, reports, roles, settings`.
Actions: `create, read, update, delete, approve, reject, export, archive, directApproval, viewSensitive`.

Meaningful codes (others exist, are grantable, and are simply not checked by any endpoint):

| Module | Checked codes |
|---|---|
| dashboard | `read` |
| approvals | `read` (queue, detail, history), `approve`, `reject`, `update` (= return for correction) |
| members | `read`, `update` (edit, authorized status), `archive` (archive/unarchive), `export`, `viewSensitive` (full Aadhaar in detail/export) |
| registrations | `create` (new registration, drafts, uploads), `read` (history, drafts, family search), `update` (edit drafts, resubmit a CORRECTION_REQUESTED application), `delete` (delete draft), `directApproval` |
| families | `read`, `update` (family address/location), `export`, `viewSensitive` (Aadhaar filter + column) |
| reports | `read` (catalogue + query), `export`, `viewSensitive` (Aadhaar column) |
| roles | `read` (roles, permissions catalogue, administrators, audit log), `create` (role / administrator), `update` (role meta, matrix, admin edit/disable/reset/role change), `delete` (custom role) |
| settings | `read`, `create` (social link, location, CSV import), `update` (logo, footer, address, links, locations), `delete` (social link, location deactivate/delete) |

Lookups (`/lookups/*`, dropdown data) need ANY `*.read` code.

Seeded roles (key → grants):
- `SUPER_ADMIN` Super Admin — all 80. System role: cannot be edited or deleted.
- `ADMINISTRATOR` Administrator — all except `roles.delete`. Cannot touch the Super Admin role or super-admin accounts.
- `REGISTRATION_OFFICER` — registrations create/read/update/delete, approvals read/approve/reject/update, members read/update, families read, dashboard read.
- `DATA_ENTRY_OPERATOR` — registrations create/read/update, members read, families read, dashboard read. No approve.
- `VIEWER` — dashboard.read, members.read, families.read, reports.read.

(dashboard.read was added to Officer/DEO so their landing page works — documented decision.)

Delegation rule: when saving a role matrix, every code being **added or removed** must be held by the caller. When assigning a role to an administrator, the caller must hold every code of that role. Only a super admin may assign the Super Admin role or edit a super-admin account. The last active super admin cannot be disabled or moved off the role. Permission changes apply on next token refresh (≤15 min) / next login.

## 2. Auth (no permission; rate-limited login)

### POST /auth/login
`{ "email": "superadmin@dmst.local", "password": "…" }` →
```json
{ "accessToken": "eyJ…", "refreshToken": "f3K…", "expiresIn": 900,
  "user": { "id": "c…", "name": "Super Admin", "email": "superadmin@dmst.local",
            "role": { "id": "c…", "key": "SUPER_ADMIN", "name": "Super Admin" },
            "isSuperAdmin": true, "permissions": ["approvals.approve", "…"] } }
```
401 `INVALID_CREDENTIALS`, 403 `ACCOUNT_DISABLED`, 429.

### POST /auth/refresh `{ refreshToken }` → same shape (new refresh token; old one dead). 401 if revoked/expired (7 days).
### POST /auth/logout `{ refreshToken }` → `{ ok: true }` (bearer optional).
### GET /auth/me (bearer) → `user`.
### POST /auth/change-password (bearer) `{ currentPassword, newPassword }` (min 8, letter+digit) → `{ ok: true }`; other sessions revoked.

## 3. Lookups (ANY *.read)

- `GET /lookups/options` → `{ GENDER: [{id, code, label}], CASTE: [...], EDUCATION: [...], OCCUPATION: [...], MARITAL_STATUS: [...], RELATIONSHIP: [...] }`
  - GENDER: MALE Male, FEMALE Female, OTHER Other
  - CASTE: CHANNA_DASAR Channa Dasar, BOLEYA_DASAR Boleya Dasar, MALA_DASARI Mala Dasari, HOLEYA_DASARI Holeya Dasari
  - EDUCATION: NONE No formal education, PRIMARY, HIGH_SCHOOL (SSLC), PUC, DIPLOMA (Diploma / ITI), GRADUATE, POST_GRADUATE, DOCTORATE, OTHER ("Other" → send `educationOther` text)
  - OCCUPATION: GOVT Govt, PUBLIC_SECTOR Public Sector, PRIVATE_SECTOR Private Sector, AGRICULTURIST Agriculturist, RETIRED Retired, OTHERS Others
  - MARITAL_STATUS: MARRIED Married, UNMARRIED Unmarried
  - RELATIONSHIP: SELF Self (head), SPOUSE, SON, DAUGHTER, FATHER, MOTHER, BROTHER, SISTER, DAUGHTER_IN_LAW, SON_IN_LAW, GRANDSON, GRANDDAUGHTER, OTHER
- `GET /lookups/districts` → `[{id, name, code}]` (active only, plain array)
- `GET /lookups/taluks?districtId=` → `[{id, name, code, districtId}]`
- `GET /lookups/gram-panchayats?talukId=` → `[{id, name, talukId}]`
- `GET /lookups/villages?gramPanchayatId=` → `[{id, name, pincode, gramPanchayatId}]`

## 4. Member object (the 22 fields)

### Input (`MemberInput`, used by registrations, drafts, member edit, resubmit)
| # | field | type / rule |
|---|---|---|
| 2 | `fullName` | string 2–120, required |
| 3 | `fatherOrHusbandName` | string 2–120, required |
| 4 | `mobile` | `^[6-9]\d{9}$`; required for the head, optional otherwise |
| 5 | `aadhaar` | 12 digits (spaces/dashes ignored), Verhoeff-valid, optional; unique among non-rejected members (409) |
| 6 | `genderId` | MasterOption id (GENDER), required |
| 7 | `casteId` | MasterOption id (CASTE), required |
| 8 | `nativeDistrictId`, `nativeTalukId`, `nativeGramPanchayatId`, `nativeVillageId` | cascading; district+taluk required, GP/village optional but must belong to parent |
| 9 | `presentDistrictId`, `presentTalukId`, `presentGramPanchayatId`, `presentVillageId` | same |
| 11 | `dateOfBirth` | `YYYY-MM-DD`, required, not future, age ≤ 120 |
| 12 | `gotraBedagu` | string ≤ 120 |
| 13 | `educationId`, `educationOther` | EDUCATION option; `educationOther` required when option code is OTHER |
| 14 | `occupationId` | OCCUPATION option |
| 15 | `maritalStatusId` | MARITAL_STATUS option |
| 16 | `dateOfMarriage` | `YYYY-MM-DD`, required when Married, cleared (null) otherwise |
| 17–19 | `agricultureLand`, `ownSite`, `ownBuilding` | boolean (default false) |
| 20 | `rdNumber` | string ≤ 60 |
| 21 | `postalAddress` | string ≤ 500 |
| 22 | `remarks` | string ≤ 1000 |
| – | `relationshipId` | RELATIONSHIP option; required for non-head members |
| – | `isHead` | boolean; exactly one head when creating a new family |
| – | `photo` | file key from `POST /uploads/photo` (optional) |

Fields 1 (Sl No → `serialNo`) and 10 (Unique ID → `memberCode`) are server-assigned. Age is computed.

### Output (`Member`, detail)
```json
{
  "id": "c…", "serialNo": 41, "applicationNo": "APP-2026-000041",
  "memberCode": "BENG-ANEK-0001-01", "memberNumber": 1,
  "family": { "id": "c…", "familyCode": "BENG-ANEK-0001", "familySerial": 1, "headName": "Ramesh K" },
  "isHead": true, "relationship": {"id":"…","code":"SELF","label":"Self"},
  "fullName": "Ramesh K", "fatherOrHusbandName": "Krishnappa", "mobile": "9845012345",
  "aadhaar": { "last4": "1234", "masked": "XXXX XXXX 1234", "full": null },
  "gender": {"id":"…","code":"MALE","label":"Male"}, "caste": {"id":"…","code":"CHANNA_DASAR","label":"Channa Dasar"},
  "nativePlace":  { "district": {"id":"…","name":"Mysuru","code":"MYSU"}, "taluk": {"id":"…","name":"Hunsur","code":"HUNS"}, "gramPanchayat": {"id":"…","name":"Bilikere"}, "village": {"id":"…","name":"Bilikere"} },
  "presentPlace": { "district": {"…"}, "taluk": {"…"}, "gramPanchayat": null, "village": null },
  "dateOfBirth": "1980-05-02", "age": 46, "gotraBedagu": "Kashyapa",
  "education": {"id":"…","code":"GRADUATE","label":"Graduate"}, "educationOther": null,
  "occupation": {"…"}, "maritalStatus": {"…"}, "dateOfMarriage": "2005-02-11",
  "agricultureLand": true, "ownSite": false, "ownBuilding": true,
  "rdNumber": "RD123", "postalAddress": "…", "remarks": "…",
  "photoUrl": "/api/v1/files/photos/abc.jpg",
  "status": "APPROVED", "authorizedStatus": "ACTIVE", "archivedAt": null,
  "channel": "ADMIN", "isTestData": false,
  "submittedAt": "…", "approvedAt": "…", "approvedBy": {"id":"…","name":"…"},
  "createdBy": {"id":"…","name":"…"}, "createdAt": "…", "updatedAt": "…",
  "lastDecision": { "action": "APPROVED", "reason": null, "reviewer": {"id":"…","name":"…"}, "at": "…" }
}
```
`aadhaar.full` is the decrypted number only for callers with the module's `viewSensitive`; otherwise `null`.
List items are the same object (lists may omit nothing — it is cheap enough at pageSize ≤ 200).

Status: `DRAFT` (drafts live in `/registrations/drafts`, never in member lists) → `PENDING` → `APPROVED` | `REJECTED` | `CORRECTION_REQUESTED` (→ resubmit → `PENDING`).
`authorizedStatus`: `ACTIVE | INACTIVE` (meaningful once approved). `archivedAt`: soft delete.

### Common member filters (members list/export, approvals queue, families, reports)
`q` (matches serialNo exact if numeric, memberCode, applicationNo, familyCode, fullName, fatherOrHusbandName, mobile — contains, case-insensitive),
`serialNo`, `memberCode`, `familyCode`, `applicationNo`, `fullName`, `fatherOrHusbandName`, `mobile`,
`aadhaar` (full 12 digits, matched by hash; **ignored → 403 unless** caller holds the module's `viewSensitive`),
`genderId`, `casteId`, `educationId`, `occupationId`, `maritalStatusId`, `relationshipId` (comma-separated ids allowed),
`ageMin`, `ageMax`, `dobFrom`, `dobTo`, `gotraBedagu` (contains), `dateOfMarriageFrom`, `dateOfMarriageTo`,
`agricultureLand`, `ownSite`, `ownBuilding` (true/false), `rdNumber`, `postalAddress`, `remarks` (contains),
`status` (comma list), `authorizedStatus`, `archived` (`exclude` default | `include` | `only`), `channel` (ADMIN|APP), `isHead`, `isTestData`,
location: `districtId`, `talukId`, `gramPanchayatId`, `villageId` = **present place**; `nativeDistrictId`, `nativeTalukId`, `nativeGramPanchayatId`, `nativeVillageId`; `presentDistrictId` … `presentVillageId` (explicit aliases),
`submittedFrom`, `submittedTo`, `approvedFrom`, `approvedTo` (dates).

## 5. Dashboard

### GET /dashboard/summary — `dashboard.read`
Optional `districtId`, `talukId` to scope. Counts exclude archived members.
```json
{
  "totals": { "totalMembers": 120, "approvedMembers": 90, "pendingApprovals": 12, "rejectedApplications": 5, "correctionRequested": 3, "totalFamilies": 40, "approvedFamilies": 33 },
  "byDistrict": [{ "id": "…", "name": "Bengaluru Urban", "code": "BENG", "count": 30 }],
  "byTaluk":    [{ "id": "…", "name": "Anekal", "code": "ANEK", "districtName": "Bengaluru Urban", "count": 12 }],
  "byGender":   [{ "code": "MALE", "label": "Male", "count": 60 }],
  "byAgeBand":  [{ "band": "0-17", "count": 10 }, {"band":"18-25"}, {"band":"26-35"}, {"band":"36-45"}, {"band":"46-60"}, {"band":"61+"}],
  "byCaste":    [{ "code": "…", "label": "…", "count": 0 }],
  "byEducation":[…], "byOccupation": […],
  "recentRegistrations": [{ "id","serialNo","applicationNo","memberCode","fullName","familyCode","status","channel","district","taluk","submittedAt" }]
}
```
Distributions (district/taluk/gender/age/caste/education/occupation) count **approved** members (the membership); totals cover all statuses. `?scope=all` makes distributions count every non-draft status.

## 6. Approvals

### GET /approvals — `approvals.read`
Queue. Default `status=PENDING`; pass `status=PENDING,CORRECTION_REQUESTED` etc. All common member filters apply. Default sort `submittedAt asc`. Items = Member objects.
### GET /approvals/:memberId — `approvals.read`
Full application: Member object + `history` (approval history rows, below) + `familyMembers` (siblings in the family: id, fullName, relationship, status, memberCode) + `duplicates` warnings `[{code, message, refs}]`.
### POST /approvals/:memberId/approve — `approvals.approve`
`{ "note"?: string }` → updated Member. Inside one transaction: if the family has no Family ID yet → issue `DIST-TALU-0000` (serial per present taluk, `IdSequence` row-locked) ; then member number (per family, never reused) → `memberCode = DIST-TALU-0000-01`. Allowed from `PENDING` only (409 otherwise).
### POST /approvals/:memberId/reject — `approvals.reject`
`{ "reason": string (min 5) }` → Member. From `PENDING` or `CORRECTION_REQUESTED`.
### POST /approvals/:memberId/return — `approvals.update`
`{ "reason": string (min 5) }` → Member (status `CORRECTION_REQUESTED`). From `PENDING`.
### GET /approvals/:memberId/history — `approvals.read`
`[{ id, action: "SUBMITTED"|"RESUBMITTED"|"APPROVED"|"DIRECT_APPROVED"|"REJECTED"|"CORRECTION_REQUESTED", fromStatus, toStatus, reason, reviewer: {id, name}, createdAt }]`
### GET /approvals/history — `approvals.read`
Paginated log of all decisions: filters `action`, `reviewerId`, `from`, `to`, `q` (member name / application no / member code). Items: `{ id, action, fromStatus, toStatus, reason, reviewer, createdAt, member: {id, fullName, applicationNo, memberCode, serialNo} }`.

## 7. Member Management

### GET /members — `members.read`
Default: `status=APPROVED`, archived excluded. Common filters; `sort` ∈ `serialNo|memberCode|fullName|dateOfBirth|submittedAt|approvedAt|createdAt` (default `serialNo asc`).
### GET /members/:id — `members.read` → Member object (+ `family` summary with members list `[{id, fullName, memberCode, relationship, isHead, status}]`).
### PATCH /members/:id — `members.update`
Partial `MemberInput` (any subset). Validation identical to registration. Writes one `MemberHistory` row per changed field (Aadhaar/mobile values masked in history). Changing a present place does NOT change an issued Member ID. Returns Member.
### PATCH /members/:id/authorized-status — `members.update` `{ "authorizedStatus": "ACTIVE"|"INACTIVE", "reason"?: string }`
### POST /members/:id/archive — `members.archive` `{ "reason"?: string }`; POST /members/:id/unarchive — `members.archive`
### GET /members/:id/history — `members.read`
`[{ id, action: "CREATED"|"EDIT"|"STATUS"|"AUTHORIZED_STATUS"|"ARCHIVED"|"UNARCHIVED", field, oldValue, newValue, reason, actor: {id,name}, createdAt }]` merged with approval history rows (`action` = approval action) sorted desc.
### GET /members/export?format=csv|xlsx|pdf&includeSensitive=… — `members.export` (+ list filters; max 50 000 rows)
### GET /members/:id/print — `members.read` → PDF (print-friendly profile with all 22 fields).

## 8. Registrations

### POST /registrations — `registrations.create`
```json
{
  "familyId": null,                // omit/null → create new family; else add to this existing family
  "members": [ { …MemberInput, "isHead": true }, { …MemberInput, "relationshipId": "…" } ],
  "directApproval": true,          // optional; default true when caller holds registrations.directApproval, ignored (403 if true) otherwise
  "draftId": "…"                   // optional: draft deleted on success
}
```
New family: exactly one `isHead`; family location = head's present place. Each member gets `serialNo` (sequence) and `applicationNo`, status `PENDING` (or `APPROVED` with IDs issued when direct approval applies; history row `DIRECT_APPROVED`).
→ `201 { family: {id, familyCode, familySerial}, members: [Member…], directlyApproved: boolean }`
### POST /registrations/families/:familyId/members — `registrations.create` — same body without `familyId` (alias).
### GET /registrations — `registrations.read`
Registration history: all non-draft members, newest first. Common filters + `createdById`. Items = Member objects.
### GET /registrations/families/search?q= — `registrations.read`
Family picker: `{items:[{ id, familyCode, familySerial, headName, memberCount, district, taluk, gramPanchayat, village, status }], total, page, pageSize}`; q matches familyCode, head name, any member name/mobile, memberCode.
### Drafts — any shape is accepted (no validation until submit)
- `GET /registrations/drafts` — `registrations.read` → list `{items:[{id, title, familyId, memberCount, createdBy, updatedAt}], …}` (own drafts; all drafts if caller holds `registrations.update`)
- `POST /registrations/drafts` — `registrations.create` `{ title?, familyId?, members: [...partial MemberInput] }` → draft `{id, title, familyId, payload:{familyId, members}, createdBy, createdAt, updatedAt}`
- `GET /registrations/drafts/:id` — `registrations.read`
- `PUT /registrations/drafts/:id` — `registrations.create` (same body)
- `DELETE /registrations/drafts/:id` — `registrations.delete` (or `registrations.create` for your own draft)
- `POST /registrations/drafts/:id/submit` — `registrations.create` `{ directApproval? }` → same as POST /registrations
### POST /registrations/:memberId/resubmit — `registrations.update`
Body: partial MemberInput (corrections). Only from `CORRECTION_REQUESTED` → `PENDING` (history `RESUBMITTED`).
### POST /uploads/photo — `registrations.create` OR `members.update`
multipart `file` (jpeg/png/webp ≤ 2 MB) → `{ key, url }`. Use `key` as `photo`.

## 9. Family Management

### GET /families — `families.read`
Items:
```json
{ "id":"…", "familyCode":"BENG-ANEK-0001", "familySerial":1, "head": {"id":"…","fullName":"…","memberCode":"…","mobile":"…"},
  "memberCount": 4, "approvedCount": 3, "district": {"id","name","code"}, "taluk": {…}, "gramPanchayat": {…}|null, "village": {…}|null,
  "status": "APPROVED"|"PENDING"|"REJECTED", "createdAt": "…" }
```
Filters: `q`, `familyCode`, `familySerial`, `familyStatus` (or `status`) = `PENDING|APPROVED|REJECTED` (family), `memberStatus` (member status, comma list), `districtId/talukId/gramPanchayatId/villageId` (family location = head's present place) **plus every common member filter** (a family matches when ANY of its members matches; `aadhaar` needs `families.viewSensitive` else 403), `memberCountMin`, `memberCountMax`. Sort: `familySerial|familyCode|createdAt|memberCount`.
Family status: `PENDING` until the first member is approved (no Family ID yet → `familyCode: null`), `APPROVED` once the Family ID is issued, `REJECTED` when every member was rejected.
### GET /families/:id — `families.read`
`{ …family, postalAddress, createdBy, members: [Member…] (all statuses incl. pending), registration: { firstSubmittedAt, approvedAt, channel } }`. Mobile shown; Aadhaar full only with `families.viewSensitive`.
### PATCH /families/:id — `families.update` `{ districtId, talukId, gramPanchayatId, villageId }` (only before a Family ID is issued; after, 409).
### GET /families/export?format=csv|xlsx|pdf&scope=families|members — `families.export`
Same filters as list. `scope=families` (default): one row per family (list columns). `scope=members`: every member of the matched families.
### GET /families/:id/export?format=csv|xlsx|pdf — `families.export` — single family report (pdf is the printable family report).

## 10. Reports

Spec: `docs/12-REPORTS-SPEC.md`. One validated configuration drives the preview and both exports.

Permissions: `reports.read` view page (metadata, templates, field options) · `reports.create` run a report · `reports.export` export Excel **and** CSV (one grant covers both formats; no separate per-format codes) · `reports.viewSensitive` masked Aadhaar column / exact-number Aadhaar filter · `families.read` family report (run + export). Migration `20261214120000_reports_indexes_permissions` granted `reports.create` to every role that already had `reports.read`.

### Report configuration (body of run / export)
```json
{ "entity": "members|families", "columns": ["fullName","gender"],
  "conditions": [{ "field": "age", "op": "between", "value": 25, "value2": 40 }],
  "combinator": "AND|OR", "sort": { "field": "fullName", "dir": "asc|desc" },
  "groupBy": ["presentDistrict","ageGroup"], "ageGroups": [{ "from": 0, "to": 17 }, { "from": 18 }],
  "page": 1, "pageSize": 50 }
```
- Fields, operators, sorts, groupings come from a server whitelist (`GET /reports/metadata`); values are only Prisma parameters. Invalid/incomplete rows → 422 with `details.fields["conditions.<i>.value|op|field"]`.
- Operators: text `eq neq contains notContains startsWith endsWith` (case-insensitive) · number `eq gt lt gte lte between` · date `on before after between` · dropdown/location `is isNot anyOf` (ids from field-options; `isNot` includes empty values) · yes/no `yes no`.
- Member reports include **approved** members only unless a `status` condition is given; archived members are never included. Age = completed years (UTC), as everywhere else.
- Family report: family-level fields apply to the family; member fields mean "at least one non-rejected, non-archived member" — with AND all member conditions must hold for the **same** member; each family appears once. `memberCount` = non-rejected members.
- Max 3 grouping levels (UI uses 2); groups → `{ key, label, count, memberTotal? }`; overall total = `total`.

### GET /reports/metadata — `reports.read`
Categories A–F (the 34 named fields) + G (other real registration fields) for members; H family fields, member filter categories, sorts, groupings, default columns/sort, default age groups, export variants, and `permissions {view, run, export, viewSensitive, families}`. Aadhaar is omitted without `reports.viewSensitive`; with it, the column is "Aadhaar Number (masked)".
### GET /reports/templates — `reports.read`
`{ categories: [{ key, label, templates: [{ key, label, entity, columns, groupBy, conditions, combinator, sort }] }] }` (27 templates, spec §5).
### GET /reports/field-options?field=&entity=&parent= — `reports.read`
`{ field, items: [{ value, label }] }` for dropdown fields and location levels (`parent` = id of the level above: district → taluk → gram panchayat → village).
### POST /reports/run — `reports.create` (+ `families.read` for families)
→ `{ entity, total, page, pageSize, columns: [{key,label,type:text|int|date}], items: [{ _id, …, _members?[] }], groups, groupByLabel, memberTotal?, applied: { combinator, conditions:[{fieldLabel,opLabel,values}], groupBy, ageGroups?, sort, memberStatusDefault? }, sensitive }`. Grouping not already a column adds `group_<key>` columns. Aadhaar use writes a `reports.viewSensitive` audit row (no values).
### POST /reports/export/xlsx · POST /reports/export/csv — `reports.export`
Body = configuration (+ `variant: summary|members|complete` and optional `memberColumns` for family reports). Streams **all** matching rows in preview order, ignoring `page`. Headers: `Content-Disposition: attachment; filename="member-report-YYYY-MM-DD.xlsx"` (`family-<variant>-report-…`), `X-Report-Total`.
- XLSX: sheet 1 data (frozen header, numbers as numbers, dates as dates `dd-mm-yyyy`), "Group totals" (with Overall total) when grouped, "Report details" (filters, sort, user, time).
- CSV: UTF-8 with BOM, CRLF, RFC 4180 quoting. Text cells starting with `= + - @ tab CR` are prefixed with `'` (both formats).
- Reports never contain the complete Aadhaar number: the column (selected, with `reports.viewSensitive`) holds `XXXX XXXX 1234`. Audit: `reports.export` row (config with sensitive values redacted, row count) and `reports.viewSensitive` when Aadhaar is included.

### Analytics — `GET /reports/analytics/*`
Query = the common member filters (§ above: name, father/husband, mobile, gender, caste, age range, date of birth, gotra, native and present district/taluk/GP/village, qualification, occupation, marital status, agriculture land, own site, own building, RD number, postal address, `q`, …). `status` defaults to `APPROVED`; `status=ALL_SUBMITTED` means approved + pending + correction requested + rejected. Aadhaar never appears, and an `aadhaar` filter → 403.
- `GET /reports/analytics/summary` — `reports.create` → `{ totals: { persons, familyHeads, families }, byGender, byCaste, byEducation, byOccupation, byMaritalStatus, byDistrict, byTaluk, byAgeBand }`; items `{ id, code?, label, count }` (taluk items add `district`, `districtId`; age bands add `ageMin`, `ageMax`). `id` is the filter value for drill-down; each breakdown sums to `totals.persons`.
- `GET /reports/analytics/persons?page&pageSize&sort=serialNo|fullName|age|memberCode&dir` — `reports.create` → paged `{ items: [{ id, serialNo, fullName, fatherOrHusbandName, mobile, gender, caste, age, nativeDistrict, nativeTaluk, presentDistrict, presentTaluk, education, occupation, maritalStatus, familyCode, memberCode, isHead, status }], total, page, pageSize }`.
- `GET /reports/analytics/export?format=xlsx|csv|pdf&breakdown=none|district|taluk|caste|occupation|education|gender|marital&inline=true|false` — `reports.export`. All matching persons (not one page). With a breakdown, rows are grouped by it and XLSX/PDF add the per-group totals. `inline=true` opens the PDF in the browser for printing. Audit: `reports.export` row with filters and count.

### Legacy (kept for older clients)
`GET /reports/catalogue` (`reports.read`), `POST /reports/query` (`reports.create`, accepts the old flat `filters` object), `POST|GET /reports/export` (`reports.export`, `format: csv|xlsx|pdf`) — all run through the same engine.

## 11. Roles & Permissions

- `GET /permissions` — `roles.read` → `{ actions: [...10], modules: [{ key:"members", label:"Member Management", permissions: [{ code:"members.read", action:"read", label:"Read", meaningful: true }] }] }` (modules in sidebar order).
- `GET /roles` — `roles.read` → `{items:[{ id, key, name, description, isSystem, isProtected, permissions: string[], adminCount, createdAt, updatedAt }], total, page, pageSize}`
- `GET /roles/:id` — `roles.read`
- `POST /roles` — `roles.create` `{ name, description?, permissions?: string[] }` (delegation applies) → role. `key` generated from name.
- `PATCH /roles/:id` — `roles.update` `{ name?, description? }` (403 on Super Admin role)
- `PUT /roles/:id/permissions` — `roles.update` `{ permissions: string[] }` → role. 403 `FORBIDDEN` with `details.notDelegable: string[]` when the caller does not hold an added/removed code. 403 on Super Admin role. Audited with before/after.
- `DELETE /roles/:id` — `roles.delete` (system roles: 403; role with administrators: 409)
- Administrators:
  - `GET /admins` — `roles.read` (filters `q`, `roleId`, `status`) → items `{ id, name, email, phone, status: "ACTIVE"|"DISABLED", role:{id,key,name}, isSuperAdmin, lastLoginAt, createdAt }`
  - `GET /admins/:id` — `roles.read`
  - `POST /admins` — `roles.create` `{ name, email, phone?, password, roleId }`
  - `PATCH /admins/:id` — `roles.update` `{ name?, email?, phone? }`
  - `PUT /admins/:id/role` — `roles.update` `{ roleId }`
  - `POST /admins/:id/disable`, `POST /admins/:id/enable` — `roles.update` (cannot disable yourself or the last active super admin)
  - `POST /admins/:id/reset-password` — `roles.update` `{ password }` → `{ ok: true }` (all their sessions revoked)
- `GET /audit-logs` — `roles.read`; filters `q`, `action`, `entityType`, `entityId`, `actorId`, `from`, `to` → items `{ id, actorId, actorName, action, entityType, entityId, summary, before, after, ip, createdAt }`.

## 12. Settings

- `GET /settings` — `settings.read` → `{ logoUrl, footerText, postalAddress, socialLinks: [{id, platform, url, enabled, sortOrder}], updatedAt }`
- `PATCH /settings` — `settings.update` `{ footerText?: string ≤ 500, postalAddress?: string ≤ 1000 }`
- `POST /settings/logo` — `settings.update` multipart `file` (png/jpeg/webp/svg ≤ 2 MB, checked by magic bytes; svg rejected if it contains script) → settings
- `DELETE /settings/logo` — `settings.update`
- `GET /settings/social-links` — `settings.read`
- `POST /settings/social-links` — `settings.create` `{ platform: "FACEBOOK"|"INSTAGRAM"|"YOUTUBE"|"X"|"WHATSAPP"|"LINKEDIN"|"TELEGRAM"|"WEBSITE"|"OTHER", url: https URL, enabled?: true, sortOrder? }`
- `PATCH /settings/social-links/:id` — `settings.update` (same fields, partial)
- `DELETE /settings/social-links/:id` — `settings.delete`
- `PUT /settings/social-links/order` — `settings.update` `{ ids: string[] }`
- Locations tab (`settings.*`):
  - `GET /settings/locations/districts?q&includeInactive` → list (`{items,…}` with `talukCount`)
  - `POST /settings/locations/districts` `{ name, code (4 letters A-Z) }` — create; `PATCH /settings/locations/districts/:id` `{ name?, code?, isActive? }` — update; `DELETE …/:id` — delete (409 if used; deactivate instead)
  - same for `taluks` (`districtId`, `code` 4 letters unique within district), `gram-panchayats` (`talukId`), `villages` (`gramPanchayatId`, `pincode?`). List filters: parent id, `q`, `includeInactive`.
  - `POST /settings/locations/import` — `settings.create` multipart `file` CSV with header `district,districtCode,taluk,talukCode,gramPanchayat,village,pincode` → `{ created: {districts, taluks, gramPanchayats, villages}, skipped, errors: [{line, message}] }`

## 13. Public and files (no auth)

- `GET /public/organization` → `{ logoUrl, footerText, postalAddress, socialLinks: [{platform, url, sortOrder}] }` (enabled links only)
- `GET /files/public/:name` — logo and other public files.
- `GET /files/photos/:name` — member photos; needs `members.read` OR `registrations.read` OR `approvals.read` OR `families.read` (bearer).
- `GET /health` → `{ ok: true }`
