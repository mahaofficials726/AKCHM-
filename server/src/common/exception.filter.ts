import { ArgumentsHost, Catch, ExceptionFilter, HttpException, Logger } from '@nestjs/common';
import { ThrottlerException } from '@nestjs/throttler';
import { Prisma } from '@prisma/client';
import type { Response } from 'express';
import { ApiError } from './errors';

const CODES: Record<number, string> = {
  400: 'BAD_REQUEST', 401: 'UNAUTHORIZED', 403: 'FORBIDDEN', 404: 'NOT_FOUND', 405: 'METHOD_NOT_ALLOWED',
  409: 'CONFLICT', 413: 'FILE_TOO_LARGE', 415: 'UNSUPPORTED_FILE', 422: 'VALIDATION_FAILED', 429: 'RATE_LIMITED',
};

@Catch()
export class AllExceptionsFilter implements ExceptionFilter {
  private log = new Logger('Error');
  catch(e: unknown, host: ArgumentsHost) {
    const res = host.switchToHttp().getResponse<Response>();
    if (res.headersSent) return;
    let status = 500;
    let body: { code: string; message: string; details?: unknown } = { code: 'INTERNAL', message: 'Something went wrong. Please try again.' };
    if (e instanceof ApiError) {
      status = e.status;
      body = { code: e.code, message: e.message, ...(e.details !== undefined ? { details: e.details } : {}) };
    } else if (e instanceof ThrottlerException) {
      status = 429;
      body = { code: 'RATE_LIMITED', message: 'Too many attempts. Please wait a few minutes and try again.' };
    } else if (e instanceof HttpException) {
      status = e.getStatus();
      const r = e.getResponse() as { message?: string | string[] } | string;
      const msg = typeof r === 'string' ? r : Array.isArray(r.message) ? r.message.join('; ') : r.message ?? e.message;
      body = { code: CODES[status] ?? 'ERROR', message: msg };
      if (status === 413) body.message = 'The file is too large.';
    } else if (e instanceof Prisma.PrismaClientKnownRequestError && e.code === 'P2002') {
      status = 409;
      body = { code: 'CONFLICT', message: 'A record with these details already exists.', details: { target: e.meta?.target } };
    } else if (e instanceof Prisma.PrismaClientKnownRequestError && e.code === 'P2025') {
      status = 404;
      body = { code: 'NOT_FOUND', message: 'Record not found.' };
    } else if (e instanceof Prisma.PrismaClientKnownRequestError && e.code === 'P2003') {
      status = 409;
      body = { code: 'CONFLICT', message: 'This record is in use and cannot be removed.' };
    } else {
      this.log.error(e instanceof Error ? e.stack : String(e));
    }
    res.status(status).json({ error: body });
  }
}
