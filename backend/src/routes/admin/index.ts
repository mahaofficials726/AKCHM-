import type { FastifyInstance } from "fastify";
import { adminAuthRoutes } from "./auth.js";
import { approvalRoutes } from "./approvals.js";
import { auditRoutes } from "./audit.js";
import { cmsRoutes } from "./cms.js";
import { dashboardRoutes } from "./dashboard.js";
import { masterRoutes } from "./masters.js";
import { notificationRoutes } from "./notifications.js";
import { onboardingRoutes } from "./onboarding.js";
import { registrationRoutes } from "./registrations.js";
import { reportRoutes } from "./reports.js";
import { roleRoutes } from "./roles.js";

export async function adminRoutes(app: FastifyInstance) {
  await app.register(adminAuthRoutes);
  await app.register(dashboardRoutes);
  await app.register(registrationRoutes);
  await app.register(approvalRoutes);
  await app.register(onboardingRoutes);
  await app.register(reportRoutes);
  await app.register(masterRoutes);
  await app.register(cmsRoutes);
  await app.register(notificationRoutes);
  await app.register(roleRoutes);
  await app.register(auditRoutes);
}
