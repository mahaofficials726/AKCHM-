import { z } from "zod";
import { prisma } from "../db.js";

// Workflow and verification switches. Stored in SystemSetting under "workflow".
export const workflowSchema = z.object({
  otpEnabled: z.boolean(),
  requireContactVerification: z.boolean(),
  identityVerificationEnabled: z.boolean(),
  allowMemberSelfRegistration: z.boolean(),
  maxMembersPerFamily: z.number().int().min(1).max(100),
  sharedMobileWarnThreshold: z.number().int().min(2).max(50),
  draftRetentionDays: z.number().int().min(1).max(365),
  incompleteAfterDays: z.number().int().min(1).max(90),
  minimumAgeYears: z.number().int().min(0).max(100),
});
export type Workflow = z.infer<typeof workflowSchema>;

export const DEFAULT_WORKFLOW: Workflow = {
  otpEnabled: true,
  requireContactVerification: true,
  identityVerificationEnabled: false,
  allowMemberSelfRegistration: true,
  maxMembersPerFamily: 20,
  sharedMobileWarnThreshold: 6,
  draftRetentionDays: 90,
  incompleteAfterDays: 7,
  minimumAgeYears: 0,
};

export async function getWorkflow(): Promise<Workflow> {
  const row = await prisma.systemSetting.findUnique({ where: { key: "workflow" } });
  return { ...DEFAULT_WORKFLOW, ...((row?.value as object) ?? {}) };
}
