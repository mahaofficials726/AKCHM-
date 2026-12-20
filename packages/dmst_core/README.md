# dmst_core

Shared, UI-free building blocks for the DMST apps:

- `ApiClient` — Dio based client for the DMST backend (`/api/v1`): bearer token
  injection, single-flight refresh on 401, typed `ApiException`.
- `ListQuery` / `Paged<T>` — the backend list conventions
  (`page`, `pageSize`, `q`, `sort`, `dir` → `{items, page, pageSize, total, pages}`).
- `TokenStore` (`SharedPrefsTokenStore`, `MemoryTokenStore`).
- `AdminUser`, `AdminAuthRepository`, `Perms` (mirror of
  `backend/src/lib/permissions.ts`).
- `DmstFormat`, `DmstMask`, `enumLabel`, `Json` helpers.

Run `flutter test` in this folder.
