-- Member-app themes become a list administrators can manage.
CREATE TABLE "AppTheme" (
    "id" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "primary" TEXT NOT NULL,
    "deep" TEXT NOT NULL,
    "background" TEXT NOT NULL,
    "surface" TEXT NOT NULL,
    "accent" TEXT,
    "builtIn" BOOLEAN NOT NULL DEFAULT false,
    "sortOrder" INTEGER NOT NULL DEFAULT 0,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    CONSTRAINT "AppTheme_pkey" PRIMARY KEY ("id")
);
CREATE UNIQUE INDEX "AppTheme_name_key" ON "AppTheme"("name");

-- Built-in themes. Classic Maroon is the app's original maroon, gold and cream.
INSERT INTO "AppTheme" ("id", "name", "primary", "deep", "background", "surface", "accent", "builtIn", "sortOrder", "updatedAt") VALUES
  ('classic-maroon',  'Classic Maroon',  '#7E030D', '#4C0301', '#FEF3E2', '#FFFFFF', '#F1AF35', true, 0, CURRENT_TIMESTAMP),
  ('royal-blue',      'Royal Blue',      '#2864F0', '#101B3A', '#F5F7FC', '#FFFFFF', NULL,      true, 1, CURRENT_TIMESTAMP),
  ('emerald-luxe',    'Emerald Luxe',    '#087F68', '#103C36', '#F3F8F5', '#FFFFFF', NULL,      true, 2, CURRENT_TIMESTAMP),
  ('indigo-lavender', 'Indigo Lavender', '#635BDB', '#272554', '#F6F5FC', '#FFFFFF', NULL,      true, 3, CURRENT_TIMESTAMP),
  ('teal-champagne',  'Teal Champagne',  '#087E8B', '#123A40', '#F3F8F9', '#FFFFFF', NULL,      true, 4, CURRENT_TIMESTAMP);

-- Classic Maroon is the default. Sites that never chose a theme go back to it.
ALTER TABLE "OrganizationSettings" ALTER COLUMN "appTheme" SET DEFAULT 'classic-maroon';
UPDATE "OrganizationSettings" SET "appTheme" = 'classic-maroon' WHERE "appThemeUpdatedAt" IS NULL;
