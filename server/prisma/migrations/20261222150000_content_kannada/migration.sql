-- Kannada versions of the app content. Empty fields fall back to English.
ALTER TABLE "Announcement" ADD COLUMN "kn" JSONB NOT NULL DEFAULT '{}';
ALTER TABLE "Service" ADD COLUMN "kn" JSONB NOT NULL DEFAULT '{}';
ALTER TABLE "HomeContent" ADD COLUMN "kn" JSONB NOT NULL DEFAULT '{}';
ALTER TABLE "AppPage" ADD COLUMN "kn" JSONB NOT NULL DEFAULT '{}';
