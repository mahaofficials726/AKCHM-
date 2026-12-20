// Types for the Reports page (GET /reports/metadata, /templates, POST /reports/run).
export type Entity = "members" | "families";
export type FieldType = "text" | "number" | "date" | "enum" | "bool" | "location";
export type OptionMeta =
  | { kind: "static"; values: { value: string; label: string }[] }
  | { kind: "master"; category: string }
  | { kind: "location"; level: "district" | "taluk" | "gramPanchayat" | "village"; parent: string | null };

export type FieldMeta = {
  key: string; label: string; category: string; type: FieldType; cell: "text" | "int" | "date";
  sensitive: boolean; filterable: boolean; operators: string[]; options: OptionMeta | null;
};
export type Category = { key: string; label: string; fields: FieldMeta[] };
export type Opt = { key: string; label: string; primary?: boolean };
export type AgeGroup = { from: number; to: number | null };

export type Metadata = {
  operators: Record<FieldType, { key: string; label: string; arity: 0 | 1 | 2 | "many" }[]>;
  member: { categories: Category[]; sorts: Opt[]; groupBy: Opt[]; defaultColumns: string[]; defaultSort: Sort };
  family: {
    categories: Category[]; memberFilterCategories: Category[]; sorts: Opt[]; groupBy: Opt[]; defaultColumns: string[]; defaultSort: Sort;
    linkedMemberColumns: { key: string; label: string }[]; exportVariants: { key: string; label: string }[];
  };
  defaultAgeGroups: AgeGroup[];
  rules: Record<string, string>;
  permissions: { view: boolean; run: boolean; export: boolean; viewSensitive: boolean; families: boolean };
};

export type Sort = { field: string; dir: "asc" | "desc" };
export type Cond = { field: string; op: string; value?: unknown; value2?: unknown };
export type Template = { key: string; label: string; entity: Entity; columns: string[]; groupBy: string[]; conditions: Cond[]; combinator: "AND" | "OR"; sort: Sort };
export type Templates = { categories: { key: string; label: string; templates: Template[] }[] };

/** One row of the filter builder. Location rows hold a whole cascade (district → village). */
export type FilterRow =
  | { id: string; kind: "field"; field: string; op: string; value: string; value2: string; values: string[] }
  | { id: string; kind: "place"; scope: "native" | "present" | "family"; op: "is" | "isNot"; d: string; t: string; g: string; v: string };

export type Config = {
  entity: Entity | null;
  template: string | null;
  columns: string[];
  rows: FilterRow[];
  combinator: "AND" | "OR";
  sort: Sort | null;
  groupBy: string[];
  ageGroups: AgeGroup[];
};

export type RunResult = {
  entity: Entity; total: number; page: number; pageSize: number; memberTotal?: number;
  columns: { key: string; label: string; type: "text" | "int" | "date" }[];
  items: (Record<string, unknown> & { _id: string; _members?: Record<string, unknown>[] })[];
  groups: { key: Record<string, string>; label: string; count: number; memberTotal?: number }[];
  groupByLabel: string;
  applied: {
    combinator: "AND" | "OR";
    conditions: { field: string; fieldLabel: string; op: string; opLabel: string; values: string[] }[];
    groupBy: string[]; ageGroups?: string[]; sort: { field: string; label: string; dir: "asc" | "desc" }; memberStatusDefault?: string;
  };
};

export const PLACE_LEVELS = {
  native: ["nativeDistrict", "nativeTaluk", "nativeGramPanchayat", "nativeVillage"],
  present: ["presentDistrict", "presentTaluk", "presentGramPanchayat", "presentVillage"],
  family: ["district", "taluk", "gramPanchayat", "village"],
} as const;
export const PLACE_LABEL = { native: "Native place", present: "Present residence", family: "Family location" } as const;
export const LEVEL_LABEL = ["District", "Taluk", "Gram Panchayat", "Village"] as const;
