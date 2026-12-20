-- Reports module (docs/12-REPORTS-SPEC.md).
-- Indexes for report filters / grouping that had none.
CREATE INDEX IF NOT EXISTS "Member_presentVillageId_idx" ON "Member"("presentVillageId");
CREATE INDEX IF NOT EXISTS "Member_nativeVillageId_idx" ON "Member"("nativeVillageId");
CREATE INDEX IF NOT EXISTS "Member_genderId_idx" ON "Member"("genderId");
CREATE INDEX IF NOT EXISTS "Member_submittedAt_idx" ON "Member"("submittedAt");

-- "Run reports" is now checked separately (reports.create). Every role that
-- could already view reports keeps being able to run them. Idempotent.
INSERT INTO "RolePermission" ("roleId", "permissionCode")
SELECT rp."roleId", 'reports.create'
FROM "RolePermission" rp
WHERE rp."permissionCode" = 'reports.read'
  AND EXISTS (SELECT 1 FROM "Permission" p WHERE p."code" = 'reports.create')
ON CONFLICT DO NOTHING;
