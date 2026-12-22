import { Transform } from 'class-transformer';
import { IsBoolean, IsOptional, IsString, Matches, MaxLength, MinLength, ValidateIf } from 'class-validator';

const trim = ({ value }: { value: unknown }) => (typeof value === 'string' ? value.trim().replace(/\s+/g, ' ') : value);
const emptyToNull = ({ value }: { value: unknown }) => (typeof value === 'string' ? (value.trim() === '' ? null : value.trim()) : value);
const trimToNull = ({ value }: { value: unknown }) => (typeof value === 'string' ? value.trim().replace(/\s+/g, ' ') || null : value);
const DATE = /^\d{4}-\d{2}-\d{2}$/;
const nn = (_: object, v: unknown) => v !== null && v !== undefined;

/**
 * The 22 registration fields. Every property is optional at the DTO level so
 * the same class serves create, edit (partial) and resubmit; required-ness and
 * cross-field rules are enforced by RegistrationService.validateMember (422).
 */
export class MemberInputDto {
  @IsOptional() @Transform(trim) @IsString() @MinLength(2, { message: 'Enter the full name.' }) @MaxLength(120) fullName?: string;
  @IsOptional() @Transform(trim) @IsString() @MinLength(2, { message: "Enter the father's or husband's name." }) @MaxLength(120) fatherOrHusbandName?: string;
  @IsOptional() @Transform(emptyToNull) @ValidateIf(nn) @Matches(/^[6-9]\d{9}$/, { message: 'Enter a 10-digit mobile number starting with 6–9.' }) mobile?: string | null;
  @IsOptional() @Transform(({ value }) => (typeof value === 'string' ? value.replace(/[\s-]/g, '') || null : value)) @ValidateIf(nn) @Matches(/^\d{12}$/, { message: 'Aadhaar must be 12 digits.' }) aadhaar?: string | null;
  @IsOptional() @IsString() genderId?: string;
  @IsOptional() @Transform(emptyToNull) @ValidateIf(nn) @IsString() casteId?: string | null;

  @IsOptional() @IsString() nativeDistrictId?: string;
  @IsOptional() @IsString() nativeTalukId?: string;
  @IsOptional() @Transform(emptyToNull) @ValidateIf(nn) @IsString() nativeGramPanchayatId?: string | null;
  @IsOptional() @Transform(emptyToNull) @ValidateIf(nn) @IsString() nativeVillageId?: string | null;
  /** Typed village name; resolved to (or created as) a village in the chosen gram panchayat. Overrides nativeVillageId. */
  @IsOptional() @Transform(trimToNull) @ValidateIf(nn) @IsString() @MaxLength(120) nativeVillageName?: string | null;
  @IsOptional() @IsString() presentDistrictId?: string;
  @IsOptional() @IsString() presentTalukId?: string;
  @IsOptional() @Transform(emptyToNull) @ValidateIf(nn) @IsString() presentGramPanchayatId?: string | null;
  @IsOptional() @Transform(emptyToNull) @ValidateIf(nn) @IsString() presentVillageId?: string | null;
  @IsOptional() @Transform(trimToNull) @ValidateIf(nn) @IsString() @MaxLength(120) presentVillageName?: string | null;

  @IsOptional() @Matches(DATE, { message: 'Use the format YYYY-MM-DD.' }) dateOfBirth?: string;
  @IsOptional() @Transform(emptyToNull) @ValidateIf(nn) @IsString() @MaxLength(120) gotraBedagu?: string | null;
  @IsOptional() @Transform(emptyToNull) @ValidateIf(nn) @IsString() educationId?: string | null;
  @IsOptional() @Transform(emptyToNull) @ValidateIf(nn) @IsString() @MaxLength(120) educationOther?: string | null;
  @IsOptional() @Transform(emptyToNull) @ValidateIf(nn) @IsString() occupationId?: string | null;
  @IsOptional() @Transform(emptyToNull) @ValidateIf(nn) @IsString() maritalStatusId?: string | null;
  @IsOptional() @Transform(emptyToNull) @ValidateIf(nn) @Matches(DATE, { message: 'Use the format YYYY-MM-DD.' }) dateOfMarriage?: string | null;
  @IsOptional() @IsBoolean() agricultureLand?: boolean;
  @IsOptional() @IsBoolean() ownSite?: boolean;
  @IsOptional() @IsBoolean() ownBuilding?: boolean;
  @IsOptional() @Transform(emptyToNull) @ValidateIf(nn) @IsString() @MaxLength(60) rdNumber?: string | null;
  @IsOptional() @Transform(emptyToNull) @ValidateIf(nn) @IsString() @MaxLength(500) postalAddress?: string | null;
  @IsOptional() @Transform(emptyToNull) @ValidateIf(nn) @IsString() @MaxLength(1000) remarks?: string | null;

  @IsOptional() @Transform(emptyToNull) @ValidateIf(nn) @IsString() relationshipId?: string | null;
  @IsOptional() @IsBoolean() isHead?: boolean;
  @IsOptional() @Transform(emptyToNull) @ValidateIf(nn) @IsString() @MaxLength(200) photo?: string | null;
}

export const MEMBER_INPUT_KEYS = [
  'fullName', 'fatherOrHusbandName', 'mobile', 'aadhaar', 'genderId', 'casteId',
  'nativeDistrictId', 'nativeTalukId', 'nativeGramPanchayatId', 'nativeVillageId',
  'presentDistrictId', 'presentTalukId', 'presentGramPanchayatId', 'presentVillageId',
  'dateOfBirth', 'gotraBedagu', 'educationId', 'educationOther', 'occupationId', 'maritalStatusId', 'dateOfMarriage',
  'agricultureLand', 'ownSite', 'ownBuilding', 'rdNumber', 'postalAddress', 'remarks', 'relationshipId', 'photo',
] as const;
