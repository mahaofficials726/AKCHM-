-- Additive migration: member app accounts and submissions share the existing
-- admin Member/Family tables. No existing table or row is dropped or reset.
CREATE TYPE "AppOtpPurpose" AS ENUM ('ACCOUNT_VERIFY', 'PASSWORD_RESET');
CREATE TYPE "AppRegistrationStatus" AS ENUM ('SUBMITTED', 'CORRECTION_REQUESTED', 'VERIFIED', 'APPROVED', 'REJECTED');

CREATE TABLE "MemberAccount" (
  "id" TEXT NOT NULL,
  "displayName" TEXT NOT NULL,
  "mobile" TEXT NOT NULL,
  "email" TEXT,
  "passwordHash" TEXT NOT NULL,
  "mobileVerifiedAt" TIMESTAMP(3),
  "status" "AccountStatus" NOT NULL DEFAULT 'ACTIVE',
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL,
  CONSTRAINT "MemberAccount_pkey" PRIMARY KEY ("id")
);
CREATE UNIQUE INDEX "MemberAccount_mobile_key" ON "MemberAccount"("mobile");
CREATE UNIQUE INDEX "MemberAccount_email_key" ON "MemberAccount"("email");

CREATE TABLE "MemberSession" (
  "id" TEXT NOT NULL,
  "accountId" TEXT NOT NULL,
  "refreshHash" TEXT NOT NULL,
  "expiresAt" TIMESTAMP(3) NOT NULL,
  "revokedAt" TIMESTAMP(3),
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "lastUsedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "MemberSession_pkey" PRIMARY KEY ("id")
);
CREATE UNIQUE INDEX "MemberSession_refreshHash_key" ON "MemberSession"("refreshHash");
CREATE INDEX "MemberSession_accountId_idx" ON "MemberSession"("accountId");
ALTER TABLE "MemberSession" ADD CONSTRAINT "MemberSession_accountId_fkey" FOREIGN KEY ("accountId") REFERENCES "MemberAccount"("id") ON DELETE CASCADE ON UPDATE CASCADE;

CREATE TABLE "AppOtp" (
  "id" TEXT NOT NULL,
  "accountId" TEXT,
  "purpose" "AppOtpPurpose" NOT NULL,
  "target" TEXT NOT NULL,
  "codeHash" TEXT NOT NULL,
  "attempts" INTEGER NOT NULL DEFAULT 0,
  "expiresAt" TIMESTAMP(3) NOT NULL,
  "consumedAt" TIMESTAMP(3),
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "AppOtp_pkey" PRIMARY KEY ("id")
);
CREATE INDEX "AppOtp_target_purpose_idx" ON "AppOtp"("target", "purpose");
ALTER TABLE "AppOtp" ADD CONSTRAINT "AppOtp_accountId_fkey" FOREIGN KEY ("accountId") REFERENCES "MemberAccount"("id") ON DELETE CASCADE ON UPDATE CASCADE;

CREATE TABLE "AppRegistration" (
  "id" TEXT NOT NULL,
  "regNo" TEXT NOT NULL,
  "memberId" TEXT NOT NULL,
  "accountId" TEXT,
  "status" "AppRegistrationStatus" NOT NULL DEFAULT 'SUBMITTED',
  "correctionReason" TEXT,
  "rejectionReason" TEXT,
  "submittedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL,
  CONSTRAINT "AppRegistration_pkey" PRIMARY KEY ("id")
);
CREATE UNIQUE INDEX "AppRegistration_regNo_key" ON "AppRegistration"("regNo");
CREATE UNIQUE INDEX "AppRegistration_memberId_key" ON "AppRegistration"("memberId");
CREATE INDEX "AppRegistration_status_idx" ON "AppRegistration"("status");
CREATE INDEX "AppRegistration_accountId_idx" ON "AppRegistration"("accountId");
ALTER TABLE "AppRegistration" ADD CONSTRAINT "AppRegistration_memberId_fkey" FOREIGN KEY ("memberId") REFERENCES "Member"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "AppRegistration" ADD CONSTRAINT "AppRegistration_accountId_fkey" FOREIGN KEY ("accountId") REFERENCES "MemberAccount"("id") ON DELETE SET NULL ON UPDATE CASCADE;

CREATE TABLE "AppDraft" (
  "id" TEXT NOT NULL,
  "accountId" TEXT NOT NULL,
  "mode" TEXT NOT NULL,
  "familyCode" TEXT,
  "step" INTEGER NOT NULL DEFAULT 0,
  "data" JSONB NOT NULL,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL,
  CONSTRAINT "AppDraft_pkey" PRIMARY KEY ("id")
);
CREATE INDEX "AppDraft_accountId_idx" ON "AppDraft"("accountId");
ALTER TABLE "AppDraft" ADD CONSTRAINT "AppDraft_accountId_fkey" FOREIGN KEY ("accountId") REFERENCES "MemberAccount"("id") ON DELETE CASCADE ON UPDATE CASCADE;
