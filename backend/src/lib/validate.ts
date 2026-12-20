import { z, ZodTypeAny } from "zod";
import { ApiError } from "./errors.js";

export function parse<T extends ZodTypeAny>(schema: T, data: unknown): z.infer<T> {
  const r = schema.safeParse(data);
  if (!r.success) {
    const fields: Record<string, string> = {};
    for (const issue of r.error.issues) {
      const key = issue.path.join(".") || "_";
      if (!fields[key]) fields[key] = issue.message;
    }
    throw new ApiError(422, "VALIDATION_FAILED", "Please correct the highlighted fields.", { fields });
  }
  return r.data;
}

export const mobileSchema = z
  .string()
  .trim()
  .transform((s) => s.replace(/[\s-]/g, "").replace(/^\+?91(?=\d{10}$)/, ""))
  .refine((s) => /^[6-9]\d{9}$/.test(s), "Enter a valid 10-digit Indian mobile number.");

export const emailSchema = z.string().trim().toLowerCase().email("Enter a valid email address.");

export const passwordSchema = z
  .string()
  .min(8, "Use at least 8 characters.")
  .max(128)
  .refine((s) => /[A-Za-z]/.test(s) && /\d/.test(s), "Use letters and at least one number.");

export const pageQuery = z.object({
  page: z.coerce.number().int().min(1).default(1),
  pageSize: z.coerce.number().int().min(1).max(200).default(20),
});

export const nameSchema = z
  .string()
  .trim()
  .min(2, "Enter at least 2 characters.")
  .max(120)
  .refine((s) => /^[\p{L}\p{M} .'-]+$/u.test(s), "Use letters, spaces, dots and hyphens only.");
