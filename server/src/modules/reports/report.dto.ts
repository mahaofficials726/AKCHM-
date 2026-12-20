import { Type } from 'class-transformer';
import { Allow, ArrayMaxSize, IsArray, IsIn, IsInt, IsObject, IsOptional, IsString, Max, MaxLength, Min, ValidateNested } from 'class-validator';

export class SortDto {
  @IsOptional() @IsString() @MaxLength(40) field?: string;
  @IsOptional() @IsIn(['asc', 'desc']) dir?: 'asc' | 'desc';
}

/** One filter row. `value`/`value2` are checked per field type by the report engine. */
export class ConditionDto {
  @IsString() @MaxLength(40) field: string;
  @IsString() @MaxLength(20) op: string;
  @IsOptional() @Allow() value?: unknown;
  @IsOptional() @Allow() value2?: unknown;
}

export class AgeGroupDto {
  @IsInt() @Min(0) @Max(150) from: number;
  @IsOptional() @IsInt() @Min(0) @Max(150) to?: number | null;
}

/** The report configuration shared by run, export/xlsx and export/csv. */
export class ReportConfigDto {
  @IsOptional() @IsIn(['members', 'families']) entity?: 'members' | 'families';
  @IsOptional() @IsArray() @ArrayMaxSize(60) @IsString({ each: true }) columns?: string[];
  @IsOptional() @IsArray() @ArrayMaxSize(30) @ValidateNested({ each: true }) @Type(() => ConditionDto) conditions?: ConditionDto[];
  @IsOptional() @IsIn(['AND', 'OR']) combinator?: 'AND' | 'OR';
  /** Legacy flat filters (GET/POST /reports/query and /reports/export). */
  @IsOptional() @IsObject() filters?: Record<string, unknown>;
  @IsOptional() @IsArray() @ArrayMaxSize(3) @IsString({ each: true }) groupBy?: string[];
  @IsOptional() @IsArray() @ArrayMaxSize(12) @ValidateNested({ each: true }) @Type(() => AgeGroupDto) ageGroups?: AgeGroupDto[];
  @IsOptional() @ValidateNested() @Type(() => SortDto) sort?: SortDto;
  @IsOptional() @IsInt() @Min(1) page?: number;
  @IsOptional() @IsInt() @Min(1) @Max(200) pageSize?: number;
}

export class ReportExportDto extends ReportConfigDto {
  /** Family report exports: family summary, family member details, or complete (family + member columns). */
  @IsOptional() @IsIn(['summary', 'members', 'complete']) variant?: 'summary' | 'members' | 'complete';
  @IsOptional() @IsArray() @ArrayMaxSize(60) @IsString({ each: true }) memberColumns?: string[];
}

export class LegacyExportDto extends ReportConfigDto {
  @IsIn(['csv', 'xlsx', 'pdf']) format: 'csv' | 'xlsx' | 'pdf';
  @IsOptional() @IsIn([true, false, 'true', 'false']) includeSensitive?: boolean | string;
  @IsOptional() @IsString() @MaxLength(80) title?: string;
}
