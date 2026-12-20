export class ApiError extends Error {
  constructor(public status: number, public code: string, message: string, public details?: unknown) {
    super(message);
  }
}
export const badRequest = (msg: string, details?: unknown) => new ApiError(400, 'BAD_REQUEST', msg, details);
export const unauthorized = (msg = 'Please sign in to continue.') => new ApiError(401, 'UNAUTHORIZED', msg);
export const forbidden = (msg = 'You do not have permission to do this.', details?: unknown) => new ApiError(403, 'FORBIDDEN', msg, details);
export const notFound = (what = 'Record') => new ApiError(404, 'NOT_FOUND', `${what} not found.`);
export const conflict = (msg: string, details?: unknown) => new ApiError(409, 'CONFLICT', msg, details);
export const invalid = (fields: Record<string, string>, msg = 'Please correct the highlighted fields.') =>
  new ApiError(422, 'VALIDATION_FAILED', msg, { fields });
