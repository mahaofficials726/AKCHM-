// Predefined report templates (spec §5). Each is a real configuration that the
// page loads into the builder (type, columns, filters, grouping, sort) and the
// user can edit before running.
import { ymd } from '../../common/list';
import type { Cond } from './report-fields';

export interface Template {
  key: string; label: string; entity: 'members' | 'families';
  columns: string[]; groupBy: string[]; conditions: Cond[]; combinator: 'AND' | 'OR'; sort: { field: string; dir: 'asc' | 'desc' };
}

const BASE = ['serialNo', 'memberCode', 'fullName', 'fatherOrHusbandName', 'gender', 'age', 'presentDistrict', 'presentTaluk', 'presentVillage'];
const ALL_STATUSES: Cond = { field: 'status', op: 'anyOf', value: ['APPROVED', 'PENDING', 'REJECTED', 'CORRECTION_REQUESTED'] };
const T = (key: string, label: string, columns: string[], groupBy: string[] = [], conditions: Cond[] = [], entity: Template['entity'] = 'members', sort: Template['sort'] = { field: entity === 'families' ? 'familySerial' : 'serialNo', dir: 'asc' }): Template =>
  ({ key, label, entity, columns, groupBy, conditions, combinator: 'AND', sort });

export function templateCategories() {
  const today = ymd(new Date())!;
  const yearStart = `${today.slice(0, 4)}-01-01`;
  return [
    { key: 'A', label: 'Personal', templates: [
      T('gender-wise', 'Gender-wise', BASE, ['gender']),
      T('age-wise', 'Age-wise', [...BASE, 'dateOfBirth'], ['ageGroup'], [], 'members', { field: 'age', dir: 'asc' }),
      T('dob-wise', 'Date-of-birth-wise', ['serialNo', 'memberCode', 'fullName', 'dateOfBirth', 'age', 'gender'], ['birthYear'], [], 'members', { field: 'dateOfBirth', dir: 'asc' }),
      T('caste-wise', 'Caste/category-wise', [...BASE, 'caste'], ['caste']),
      T('gotra-wise', 'Gotra/Bedagu-wise', [...BASE, 'gotraBedagu'], ['gotraBedagu']),
    ] },
    { key: 'B', label: 'Location', templates: [
      T('district-wise', 'District-wise', BASE, ['presentDistrict']),
      T('taluk-wise', 'Taluk-wise', BASE, ['presentTaluk']),
      T('gp-wise', 'Gram panchayat-wise', [...BASE, 'presentGramPanchayat'], ['presentGramPanchayat']),
      T('village-wise', 'Village-wise', BASE, ['presentVillage']),
      T('native-place', 'Native place', ['serialNo', 'memberCode', 'fullName', 'nativeDistrict', 'nativeTaluk', 'nativeGramPanchayat', 'nativeVillage'], ['nativeDistrict']),
      T('present-residence', 'Present residence', ['serialNo', 'memberCode', 'fullName', 'presentDistrict', 'presentTaluk', 'presentGramPanchayat', 'presentVillage', 'postalAddress'], ['presentDistrict']),
    ] },
    { key: 'C', label: 'Education & occupation', templates: [
      T('education-wise', 'Qualification-wise', [...BASE, 'education'], ['education']),
      T('occupation-wise', 'Occupation-wise', [...BASE, 'occupation'], ['occupation']),
    ] },
    { key: 'D', label: 'Family', templates: [
      T('family-wise', 'Family-wise', ['familyCode', 'familySerial', 'headName', 'memberCount', 'district', 'taluk', 'gramPanchayat', 'village', 'familyAddress', 'familyStatus'], [], [], 'families'),
      T('family-size-wise', 'Family-size-wise', ['familyCode', 'headName', 'memberCount', 'district', 'taluk', 'village'], ['memberCount'], [], 'families'),
      T('family-member-wise', 'Family-member-wise', ['familyCode', 'memberCode', 'fullName', 'relationship', 'gender', 'age', 'mobile'], ['family'], [], 'members', { field: 'serialNo', dir: 'asc' }),
    ] },
    { key: 'E', label: 'Marital', templates: [
      T('marital-status-wise', 'Marital-status-wise', [...BASE, 'maritalStatus'], ['maritalStatus']),
      T('marriage-date-wise', 'Marriage-date-wise', ['serialNo', 'memberCode', 'fullName', 'gender', 'maritalStatus', 'dateOfMarriage'], ['marriageYear'], [], 'members', { field: 'dateOfMarriage', dir: 'asc' }),
    ] },
    { key: 'F', label: 'Property', templates: [
      T('agri-land', 'Agricultural land ownership', [...BASE, 'agricultureLand'], ['agricultureLand']),
      T('own-site', 'Own site', [...BASE, 'ownSite'], ['ownSite']),
      T('own-building', 'Own building', [...BASE, 'ownBuilding'], ['ownBuilding']),
      T('rd-number', 'RD number', ['serialNo', 'memberCode', 'fullName', 'rdNumber', 'ownBuilding', 'presentDistrict', 'presentTaluk'], ['rdNumber']),
    ] },
    { key: 'G', label: 'Registration', templates: [
      T('approved', 'Approved registrations', [...BASE, 'approvedAt', 'status'], [], [{ field: 'status', op: 'is', value: 'APPROVED' }]),
      T('pending', 'Pending registrations', ['serialNo', 'applicationNo', 'fullName', 'gender', 'age', 'presentDistrict', 'submittedAt', 'status'], [], [{ field: 'status', op: 'is', value: 'PENDING' }]),
      T('rejected', 'Rejected registrations', ['serialNo', 'applicationNo', 'fullName', 'presentDistrict', 'submittedAt', 'status'], [], [{ field: 'status', op: 'is', value: 'REJECTED' }]),
      T('monthly', 'Monthly registrations', ['serialNo', 'applicationNo', 'memberCode', 'fullName', 'status', 'submittedAt'], ['registrationMonth'], [ALL_STATUSES], 'members', { field: 'submittedAt', dir: 'asc' }),
      T('date-range', 'Date-range registrations', ['serialNo', 'applicationNo', 'memberCode', 'fullName', 'status', 'channel', 'submittedAt'], [], [ALL_STATUSES, { field: 'submittedAt', op: 'between', value: yearStart, value2: today }], 'members', { field: 'submittedAt', dir: 'asc' }),
    ] },
  ];
}
