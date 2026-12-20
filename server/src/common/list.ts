import { Transform, Type } from 'class-transformer';
import { IsIn, IsInt, IsOptional, IsString, Max, MaxLength, Min } from 'class-validator';

export class ListQuery {
  @IsOptional() @Type(() => Number) @IsInt() @Min(1) page?: number = 1;
  @IsOptional() @Type(() => Number) @IsInt() @Min(1) @Max(200) pageSize?: number = 20;
  @IsOptional() @IsString() @MaxLength(200) q?: string;
  @IsOptional() @IsString() @MaxLength(60) sort?: string;
  @IsOptional() @Transform(({ value }) => String(value).toLowerCase()) @IsIn(['asc', 'desc']) dir?: 'asc' | 'desc';
}

export const pageArgs = (q: { page?: number; pageSize?: number }) => {
  const page = q.page ?? 1;
  const pageSize = Math.min(q.pageSize ?? 20, 200);
  return { page, pageSize, skip: (page - 1) * pageSize, take: pageSize };
};

export const listResult = <T>(items: T[], total: number, page: number, pageSize: number) => ({ items, total, page, pageSize });

export const ymd = (d: Date | null | undefined) => (d ? d.toISOString().slice(0, 10) : null);
export const parseYmd = (s: string) => new Date(`${s}T00:00:00Z`);

export function ageOn(dob: Date, at = new Date()) {
  let a = at.getUTCFullYear() - dob.getUTCFullYear();
  const m = at.getUTCMonth() - dob.getUTCMonth();
  if (m < 0 || (m === 0 && at.getUTCDate() < dob.getUTCDate())) a--;
  return a;
}
