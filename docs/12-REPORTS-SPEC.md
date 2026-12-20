# 12 — Reports module: complete specification (client, 14 Dec 2026)

Supersedes the Reports parts of `09` and `10`. Only the Reports module changes;
the sidebar and all other modules stay as they are.

## 1. Inspect first
Inspect `DMST/server` (NestJS + Prisma + PostgreSQL `dmst_v2`) and `DMST/web`
(Next.js) — the existing Reports page, report service, export code, Member /
Family / location relations, permissions — and reuse what exists. No duplicate
APIs or models. Never add fake columns: derived fields come from relations.

## 2. Four-step page (navy headings, white cards, light-grey background, numbered sections, no crowded rows)
1. **Select report type** — Member Report (individual members) or Family Report (family level + linked members); predefined templates also selectable.
2. **Select columns** — collapsible categories; select individual, select all, clear all, search field, count of selected, preview of selected, reorder if practical.
3. **Apply filters** — separate advanced filter builder; each row = Field, Condition, Value, Remove; multiple rows; readable summary; Add filter, Clear filters.
4. **Generate** — Run report, Reset all, total matching records, results table, Export Excel (.xlsx) and Export CSV (.csv) as two separate visible buttons.

## 3. Member report fields (exact names, all available)
A Personal: 1 Automatic Serial Number, 2 Full Name, 3 Father's or Husband's Name, 4 Mobile Number, 5 Aadhaar Number (restricted), 6 Gender, 7 Caste/Category, 8 Date of Birth, 9 Age (calculated from DOB), 10 Member ID, 11 Gotra / Bedagu.
B Location: 12 Native District, 13 Native Taluk, 14 Native Gram Panchayat, 15 Native Village, 16 Present Residential District, 17 Present Residential Taluk, 18 Present Residential Gram Panchayat, 19 Present Residential Village, 20 Postal Address.
C Education & occupation: 21 Educational Qualification, 22 Occupation.
D Family & marital: 23 Family ID, 24 Family Serial Number, 25 Marital Status, 26 Date of Marriage, 27 Family Relationship.
E Property: 28 Agricultural Land Ownership, 29 Own Site, 30 Own Building, 31 RD Number.
F Additional: 32 Remarks, 33 Registration Date, 34 Registration Status.
Sensitive fields are permission-controlled on the backend.

## 4. Filter engine
- Text: equals, does not equal, contains, does not contain, starts with, ends with.
- Numeric: equals, >, <, >=, <=, between.
- Date: on, before, after, between.
- Dropdown: is, is not, is any of.
- Boolean: yes, no.
- Location: cascading District → Taluk → Gram Panchayat → Village; native and present filters independent.
- Combine with AND (default) or OR. Show active conditions; remove any one individually; block incomplete/invalid filters from submission.
- Backend whitelist of fields and operators; no SQL built from raw input.

## 5. Templates (each a real query; sets type, columns, grouping; editable before running)
Personal: gender-wise, age-wise, date-of-birth-wise, caste/category-wise, gotra/bedagu-wise.
Location: district, taluk, gram panchayat, village, native-place, present-residence.
Education & occupation: qualification-wise, occupation-wise.
Family: family-wise, family-size-wise, family-member-wise.
Marital: marital-status-wise, marriage-date-wise.
Property: agricultural land, own site, own building, RD number.
Registration: approved, pending, rejected, monthly, date-range.

## 6. Family report
Columns: Family ID, Family Serial Number, Family Head, Total Family Members, District, Taluk, Gram Panchayat, Village, Family Address, Registration Status. Expandable rows show linked members. Filters may use member fields ("families with at least one male member aged 25–40 in a selected village") with no duplicate family rows. Exports: family summary, family member details, complete family report.

## 7. Sorting and grouping (separate controls)
Sort: Serial Number, Member ID, Name, Age, Gender, District, Taluk, Village, Occupation, Registration Date; asc/desc.
Group: District, Taluk, Gram Panchayat, Village, Gender, Age Group (configurable ranges, sensible defaults), Caste/Category, Occupation, Education, Marital Status, Family. Show group name, count, subtotal where applicable, overall total.

## 8. Results
Dynamic columns, server-side pagination and sorting, total of ALL matches, horizontal scroll, clear headings, empty/loading/error states. Applied-configuration summary above the table (type, filters, grouping, total). When configuration changes after a run, mark results outdated until rerun.

## 9. Clear and reset (separate, each tested)
- Clear filters: remove filters; keep type, columns, sort, grouping.
- Clear columns: clear columns; keep type and filters.
- Reset all: clear type, filters, columns, sort, grouping, results; restore defaults; confirm first when a report is configured.

## 10. Export
- Two buttons: Export Excel (.xlsx) and Export CSV (.csv).
- Excel: real workbook, correct headings, typed cells, date and number formats, all matching records, selected columns, filters, sort, grouping where supported.
- CSV: UTF-8 (with BOM for Excel), correct escaping of commas/quotes/newlines, all matching records, selected columns, filters.
- Export the full matching dataset, never the current page; same validated configuration as the preview; formula-injection protection; no Aadhaar in ordinary exports; permission check before export; UI states in progress / successful / failed. Stream large exports.

## 11. Backend
Reuse existing services. Endpoints (consistent REST): `POST /api/v1/reports/run`, `POST /api/v1/reports/export/xlsx`, `POST /api/v1/reports/export/csv`, `GET /api/v1/reports/metadata`, `GET /api/v1/reports/templates`, `GET /api/v1/reports/field-options`. NestJS DTO validation, whitelist, safe query construction (Prisma or parameterised SQL), permission guards, server-side pagination, consistent age calculation, correct joins, no N+1, appropriate indexes, streaming for large exports.

## 12. Permissions (integrate with existing Roles & Permissions)
View reports, run reports, export Excel, export CSV, view sensitive fields, view family information. Enforced on the backend. Aadhaar never shown to unauthorised users. Audit-log exports and sensitive-field access without logging sensitive values.

## 13. Tests required
1 member report, 2 family report, 3 every template, 4 every field as a column where authorised, 5 text filters, 6 numeric, 7 date, 8 dropdown, 9 location cascade, 10 multiple AND, 11 multiple OR, 12 sorting, 13 grouping, 14 clear filters, 15 clear columns, 16 reset all, 17 pagination, 18 total counts, 19 Excel export, 20 CSV export, 21 full-dataset export, 22 sensitive-field access, 23 role-based permissions, 24 empty results, 25 export after filter change. Verify exported files contain exactly the expected records and columns.

## Acceptance
A non-technical administrator can open Reports, choose Member or Family report, choose columns, add one or more filters, run, see results, clear filters, and export the whole matching dataset to Excel or CSV — against the real PostgreSQL database.
