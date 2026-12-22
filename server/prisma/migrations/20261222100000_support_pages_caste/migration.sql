-- Help & Support requests from the member app, admin-managed Profile pages
-- (Terms & Conditions, Privacy Policy, ...) and the caste label correction.

-- CreateEnum
CREATE TYPE "SupportStatus" AS ENUM ('OPEN', 'IN_PROGRESS', 'RESOLVED', 'CLOSED');

-- CreateTable
CREATE TABLE "SupportTicket" (
    "id" TEXT NOT NULL,
    "ticketNo" TEXT NOT NULL,
    "accountId" TEXT NOT NULL,
    "category" TEXT NOT NULL,
    "subject" TEXT NOT NULL,
    "message" TEXT NOT NULL,
    "status" "SupportStatus" NOT NULL DEFAULT 'OPEN',
    "adminReply" TEXT,
    "repliedAt" TIMESTAMP(3),
    "repliedById" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "SupportTicket_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "AppPage" (
    "id" TEXT NOT NULL,
    "slug" TEXT NOT NULL,
    "title" TEXT NOT NULL,
    "content" TEXT NOT NULL DEFAULT '',
    "linkUrl" TEXT,
    "sortOrder" INTEGER NOT NULL DEFAULT 0,
    "published" BOOLEAN NOT NULL DEFAULT false,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "AppPage_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE UNIQUE INDEX "SupportTicket_ticketNo_key" ON "SupportTicket"("ticketNo");
CREATE INDEX "SupportTicket_status_createdAt_idx" ON "SupportTicket"("status", "createdAt");
CREATE INDEX "SupportTicket_accountId_createdAt_idx" ON "SupportTicket"("accountId", "createdAt");
CREATE UNIQUE INDEX "AppPage_slug_key" ON "AppPage"("slug");

-- AddForeignKey
ALTER TABLE "SupportTicket" ADD CONSTRAINT "SupportTicket_accountId_fkey" FOREIGN KEY ("accountId") REFERENCES "MemberAccount"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- Ticket numbers: SUP-000001, SUP-000002, ...
CREATE SEQUENCE "SupportTicket_no_seq";

-- The two standard pages start as unpublished drafts for the office to write.
INSERT INTO "AppPage" ("id", "slug", "title", "sortOrder", "updatedAt") VALUES
  ('page-terms',   'terms-and-conditions', 'Terms & Conditions', 0, CURRENT_TIMESTAMP),
  ('page-privacy', 'privacy-policy',       'Privacy Policy',     1, CURRENT_TIMESTAMP);

-- Caste: "Boleya Dasar" is spelt "Holeya Dasar".
UPDATE "MasterOption" SET "label" = 'Holeya Dasar' WHERE "categoryKey" = 'CASTE' AND "code" = 'BOLEYA_DASAR';
