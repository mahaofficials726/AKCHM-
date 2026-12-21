-- Optional event details shown on announcement cards in the app.
ALTER TABLE "Announcement" ADD COLUMN "eventDate" DATE;
ALTER TABLE "Announcement" ADD COLUMN "location" TEXT;
