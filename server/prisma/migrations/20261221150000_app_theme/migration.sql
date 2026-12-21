-- Admin-published colour preset for the member app (see src/domain/app-theme.ts).
ALTER TABLE "OrganizationSettings" ADD COLUMN "appTheme" TEXT NOT NULL DEFAULT 'royal-blue';
ALTER TABLE "OrganizationSettings" ADD COLUMN "appThemeUpdatedAt" TIMESTAMP(3);
