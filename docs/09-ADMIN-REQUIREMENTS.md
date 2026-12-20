# Admin panel — final approved development requirements (client, 14 Dec 2026)

Verbatim requirements supplied by the client. `10-REBUILD-SPEC.md` records how
they are implemented and the decisions taken where they leave a choice open.

## 1. Final sidebar navigation (exact order)
1. Dashboard 2. Approvals 3. Member Management 4. Registrations 5. Family Management 6. Reports 7. Roles & Permissions 8. Settings.
Do not combine Approvals, Member Management and Registrations into one module.

## 2. Dashboard
Live database statistics: Total Members, Approved Members, Pending Approvals, Rejected Applications, Total Families, District-wise Members, Taluk-wise Members, Gender Distribution, Age Distribution, Caste/Category Distribution, Education Distribution, Occupation Distribution, Recent Registrations. All charts and statistics must use real backend data.

## 3. Approvals
ONLY application review and approval: pending applications, application details, view all registration fields, approve, reject with reason, return for correction, approval history, reviewer details, approval date. No ordinary member editing or new registration creation here. After approval, generate the permanent member ID using the approved ID generation service.

## 4. Member Management
Existing approved member records: listing, search by all relevant member fields, advanced filters, view complete profile, edit member details, view family details, view member history, change authorized status, archive member records, CSV export, Excel export, print member information.
Search must support: serial number, Member ID, full name, father's/husband's name, mobile number, Family ID, district, taluk, gram panchayat, village.
All 22 original registration fields must remain available in the member detail and editing screens.

## 5. Registrations
Administrators and authorized data-entry operators register members directly: add new member, add multiple family members, complete registration form, family creation or selection, native place selection, present residential place selection, automatic serial number, automatic age calculation, draft saving, application submission, registration history.
Use the same registration service and database rules as the Android application. All registrations follow the same approval process unless the user has an explicitly granted direct-approval permission. Never create a separate database structure for admin registrations.

## 6. Family Management
Listing shows: Family ID, family serial number, family head, total members, district, taluk, gram panchayat, village, status.
Search using all relevant fields from the original member registration form.
Filters: Member ID, Family ID, full name, father's/husband's name, mobile number, Aadhaar number (only for specifically authorized users), gender, age or age range, caste/category, native place, present residential place, gotra/bedagu, educational qualification, occupation, marital status, date of marriage, agricultural land ownership, own site, own building, RD number, postal address, remarks, registration status.
Family details: complete family information, all family members, individual member IDs, relationships, member contact information according to permissions, family location, registration details.
Exports: export filtered families, export all family members, export individual family details, Excel, CSV, print family report. Apply permission checks to every export.

## 7. Reports
The original form has 22 numbered fields. Do not remove fields to meet a different count. Every approved registration field is available as a report column, filter or grouping dimension, subject to privacy permissions.
Categories:
A. Personal: gender-wise, age-wise, date-of-birth-wise, caste/category-wise, gotra/bedagu-wise.
B. Location: district, taluk, gram panchayat, village, native place, present residence.
C. Education and employment: education-wise, occupation-wise.
D. Family: family-wise, family-size-wise, family-member-wise.
E. Marital: marital-status-wise, marriage-date-wise.
F. Property: agricultural-land ownership, own-site status, own-building status, RD-number records.
G. Registration: approved, pending, rejected, monthly registrations, date-range registrations.
Dynamic report builder: select category, select columns, multiple filters, age ranges, gender, district and village, group by selected fields, sort asc/desc, total records, export filtered results, Excel, CSV, PDF, print.
Examples: all male members aged 25–40 from a selected district and village, grouped by occupation. A village-wise family report showing family ID, family head and total family members.
Server-side queries and pagination for large datasets. Aadhaar excluded from ordinary reports unless specifically authorized.

## 8. Roles & Permissions
Initial roles: Super Admin, Administrator, Registration Officer, Data Entry Operator, Viewer. Administrators can create additional roles.
Permission matrix: each module (Dashboard, Approvals, Member Management, Registrations, Family Management, Reports, Roles & Permissions, Settings) has configurable Create / Read / Update / Delete. Additional flags: Approve, Reject, Export, Archive, Direct approval, View sensitive fields.
Interface: role selection screen; when a role is selected show all modules, CRUD checkboxes per module, additional permission controls, select individual permissions, select all for a module, select all for the role, save, apply after authorization/session refresh.
Rules: enforced by the backend (hiding a button is not security). Data Entry Operators may get create/update without approval rights. Registration Officers may get approval permissions without full settings access. Some roles edit, others read-only. Users cannot grant permissions they are not authorized to delegate. Protect the Super Admin role from accidental lockout. Audit logs for permission changes.

## 9. Settings
Simple, limited to: organization logo upload; social media (platform, profile URL, add/edit links, enable/disable); footer text; organization postal address. Stored in PostgreSQL. Display the configured logo, social links, footer and address in the relevant web and mobile screens. No unnecessary settings pages or unrelated options.

## 10. Design
Professional SaaS admin: consistent sidebar, responsive layout, clean typography, professional blue and white theme, reusable tables, reusable search and filter components, confirmation dialogs, loading skeletons, empty states, error handling, toast notifications, accessible controls. Every action must work.

## 11. Implementation and verification
Inspect the existing codebase, then update schema, backend APIs, admin navigation, pages, permission services, report queries, export services, tests. Do not destroy existing working modules.
Test: 1 admin registration, 2 application approval, 3 member editing, 4 admin-created registration, 5 family search using different fields, 6 age and gender reports, 7 district and village reports, 8 Excel and CSV exports, 9 role-specific CRUD permissions, 10 organization logo and footer updates.
Final report: which features are implemented, tested and still pending. Do not use mock data to claim production functionality.
