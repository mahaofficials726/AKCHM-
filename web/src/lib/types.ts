export type Ref = { id: string; name: string; code?: string };
export type Opt = { id: string; code: string; label: string };

export type User = {
  id: string;
  name: string;
  email: string;
  role: { id: string; key: string; name: string };
  isSuperAdmin: boolean;
  permissions: string[];
};

export type Paged<T> = { items: T[]; total: number; page: number; pageSize: number };

export type Place = {
  district: Ref | null;
  taluk: Ref | null;
  gramPanchayat: Ref | null;
  village: Ref | null;
};

export type MemberStatus = "DRAFT" | "PENDING" | "APPROVED" | "REJECTED" | "CORRECTION_REQUESTED";

export type Member = {
  id: string;
  serialNo: number;
  applicationNo: string;
  memberCode: string | null;
  memberNumber: number | null;
  family: { id: string; familyCode: string | null; familySerial: number | null; headName: string | null } | null;
  isHead: boolean;
  relationship: Opt | null;
  fullName: string;
  fatherOrHusbandName: string;
  mobile: string | null;
  aadhaar: { last4: string; masked: string; full: string | null } | null;
  gender: Opt | null;
  caste: Opt | null;
  nativePlace: Place | null;
  presentPlace: Place | null;
  dateOfBirth: string;
  age: number | null;
  gotraBedagu: string | null;
  education: Opt | null;
  educationOther: string | null;
  occupation: Opt | null;
  maritalStatus: Opt | null;
  dateOfMarriage: string | null;
  agricultureLand: boolean;
  ownSite: boolean;
  ownBuilding: boolean;
  rdNumber: string | null;
  postalAddress: string | null;
  remarks: string | null;
  photoUrl: string | null;
  status: MemberStatus;
  authorizedStatus: "ACTIVE" | "INACTIVE" | null;
  archivedAt: string | null;
  channel: "ADMIN" | "APP";
  submittedAt: string | null;
  approvedAt: string | null;
  approvedBy: { id: string; name: string } | null;
  createdBy: { id: string; name: string } | null;
  createdAt: string;
  updatedAt: string;
  lastDecision: { action: string; reason: string | null; reviewer: { id: string; name: string } | null; at: string } | null;
};

export type HistoryRow = {
  id: string;
  action: string;
  fromStatus?: string | null;
  toStatus?: string | null;
  field?: string | null;
  oldValue?: string | null;
  newValue?: string | null;
  reason: string | null;
  reviewer?: { id: string; name: string } | null;
  actor?: { id: string; name: string } | null;
  createdAt: string;
};

export type MemberInput = {
  fullName?: string;
  fatherOrHusbandName?: string;
  mobile?: string;
  aadhaar?: string;
  genderId?: string;
  casteId?: string;
  nativeDistrictId?: string;
  nativeTalukId?: string;
  nativeGramPanchayatId?: string;
  nativeVillageId?: string;
  nativeVillageName?: string | null;
  presentDistrictId?: string;
  presentTalukId?: string;
  presentGramPanchayatId?: string;
  presentVillageId?: string;
  presentVillageName?: string | null;
  dateOfBirth?: string;
  gotraBedagu?: string;
  educationId?: string;
  educationOther?: string;
  occupationId?: string;
  maritalStatusId?: string;
  dateOfMarriage?: string | null;
  agricultureLand?: boolean;
  ownSite?: boolean;
  ownBuilding?: boolean;
  rdNumber?: string;
  postalAddress?: string;
  remarks?: string;
  relationshipId?: string;
  isHead?: boolean;
  photo?: string;
};

export type Options = Record<"GENDER" | "CASTE" | "EDUCATION" | "OCCUPATION" | "MARITAL_STATUS" | "RELATIONSHIP", Opt[]>;

export type FamilyRow = {
  id: string;
  familyCode: string | null;
  familySerial: number | null;
  head: { id: string; fullName: string; memberCode: string | null; mobile: string | null } | null;
  memberCount: number;
  approvedCount: number;
  district: Ref | null;
  taluk: Ref | null;
  gramPanchayat: Ref | null;
  village: Ref | null;
  status: string;
  createdAt: string;
};

export type Organization = {
  logoUrl: string | null;
  footerText: string | null;
  postalAddress: string | null;
  socialLinks: { id?: string; platform: string; url: string; enabled?: boolean; sortOrder: number }[];
};

export type Role = { id: string; key: string; name: string; description: string | null; isSystem: boolean; isProtected: boolean; permissions: string[]; adminCount: number; createdAt: string; updatedAt: string };
