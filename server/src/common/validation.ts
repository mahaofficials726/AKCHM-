import { ValidationError, ValidationPipe } from '@nestjs/common';
import { invalid } from './errors';

function flatten(errors: ValidationError[], prefix = '', out: Record<string, string> = {}) {
  for (const e of errors) {
    const key = prefix ? `${prefix}.${e.property}` : e.property;
    if (e.constraints) {
      const msgs = Object.values(e.constraints);
      out[key] = msgs[msgs.length - 1];
    }
    if (e.children?.length) flatten(e.children, key, out);
  }
  return out;
}

export const validationPipe = new ValidationPipe({
  whitelist: true,
  forbidNonWhitelisted: false, // unknown keys are stripped, not rejected
  transform: true,
  transformOptions: { enableImplicitConversion: false },
  exceptionFactory: (errors) => {
    const fields = flatten(errors);
    for (const k of Object.keys(fields)) if (fields[k].startsWith('property ') && fields[k].endsWith('should not exist')) fields[k] = 'Unknown field.';
    return invalid(fields);
  },
});
