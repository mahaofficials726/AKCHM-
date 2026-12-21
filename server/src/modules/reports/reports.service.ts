// Report engine (docs/12-REPORTS-SPEC.md). One validated "plan" drives the
// preview (run) and both exports, so what is exported is exactly what was
// previewed — only without pagination.
import { Injectable } from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { forbidden, invalid } from '../../common/errors';
import { PrismaService } from '../../common/prisma.service';
import { memberWhere, pickMemberFilters } from '../../domain/member-filter';
import { memberInclude, memberView, type MemberView } from '../../domain/member-view';
import { FamiliesService } from '../families/families.service';
import {
  Fam, famInclude, FAMILY_COLUMN_ALIASES, FAMILY_DEFAULT_COLUMNS, FAMILY_DIM, FAMILY_DIM_ALIASES, FAMILY_DIMS, FAMILY_FIELD, FAMILY_FIELDS,
  FAMILY_SORT, FAMILY_SORTS, FamilyDim, FamilyField, FamilySort, LINKED_MEMBER_COLUMNS, linkedMember,
} from './family-fields';
import type { ReportConfigDto } from './report.dto';
import {
  AgeGroup, ageGroupLabel, CellType, checkNum, Cond, CondError, Ctx, DEFAULT_AGE_GROUPS, DIM_ALIASES, FAMILY_STATUSES, FieldType, GCtx, Light, lightSelect,
  MEMBER_CATEGORIES, MEMBER_DIM, MEMBER_DIMS, MEMBER_FIELD, MEMBER_FIELDS, MEMBER_SORT, MEMBER_SORTS, MEMBER_STATUSES, MemberDim, MemberField, MemberSort, OPERATORS, OptionSource,
} from './report-fields';
import { templateCategories } from './report-templates';

export interface OutCol { key: string; label: string; cell: CellType; width?: number }
export type Row = Record<string, unknown>;
export interface GroupOut { key: Record<string, string>; label: string; count: number; memberTotal?: number }

interface Common { conditions: Cond[]; combinator: 'AND' | 'OR'; dir: 'asc' | 'desc'; ageGroups: AgeGroup[]; sensitive: boolean; groupBy: string[]; sortKey: string; columns: string[] }
export interface MemberPlan extends Common { entity: 'members'; cols: MemberField[]; where: Prisma.MemberWhereInput; dims: MemberDim[]; sort: MemberSort; includeAadhaar: boolean }
export interface FamilyPlan extends Common { entity: 'families'; cols: FamilyField[]; where: Prisma.FamilyWhereInput; dims: FamilyDim[]; sort: FamilySort; memberCols: MemberField[] }
export type Plan = MemberPlan | FamilyPlan;

export const DEFAULT_MEMBER_COLUMNS = ['serialNo', 'memberCode', 'fullName', 'gender', 'age', 'presentDistrict', 'presentTaluk', 'presentVillage', 'status'];
export const DEFAULT_FAMILY_MEMBER_COLUMNS = ['memberCode', 'fullName', 'relationship', 'gender', 'age', 'mobile', 'status'];
const CHUNK = 1000;
const MAX_ROWS = 200_000;

const cellOf = (t: FieldType, c?: CellType): CellType => c ?? (t === 'number' ? 'int' : t === 'date' ? 'date' : 'text');
const cmp = (a: unknown, b: unknown) => {
  if (a === b) return 0;
  if (a === null || a === undefined) return 1;
  if (b === null || b === undefined) return -1;
  return typeof a === 'number' && typeof b === 'number' ? a - b : String(a).localeCompare(String(b), 'en', { numeric: true });
};

@Injectable()
export class ReportsService {
  constructor(private prisma: PrismaService, private fam: FamiliesService) {}

  // ───────── metadata ─────────

  metadata(perms: Set<string>) {
    const canSens = perms.has('reports.viewSensitive');
    const fieldMeta = (f: MemberField | FamilyField) => ({
      key: f.key, label: f.label, category: f.category, type: f.type, cell: cellOf(f.type, f.cell), sensitive: !!(f as MemberField).sensitive,
      filterable: !!f.where || f.key === 'memberCount',
      operators: (f.operators ?? OPERATORS[f.type].map((o) => o.key)),
      options: f.options ? optionMeta(f.options) : null,
    });
    const visible = (f: MemberField) => !f.sensitive || canSens;
    const famDup = new Set(['familyCode', 'familySerial', 'familyHead', 'familySize']);
    return {
      operators: OPERATORS,
      member: {
        categories: MEMBER_CATEGORIES.map((c) => ({ ...c, fields: MEMBER_FIELDS.filter((f) => f.category === c.key && visible(f)).map(fieldMeta) })),
        sorts: MEMBER_SORTS.map((s) => ({ key: s.key, label: s.label, primary: !!s.primary })),
        groupBy: MEMBER_DIMS.map((d) => ({ key: d.key, label: d.label, primary: !!d.primary })),
        defaultColumns: DEFAULT_MEMBER_COLUMNS, defaultSort: { field: 'serialNo', dir: 'asc' },
      },
      family: {
        categories: [{ key: 'H', label: 'Family details', fields: FAMILY_FIELDS.map(fieldMeta) }],
        memberFilterCategories: MEMBER_CATEGORIES.map((c) => ({ ...c, fields: MEMBER_FIELDS.filter((f) => f.category === c.key && visible(f) && !famDup.has(f.key) && f.where).map(fieldMeta) })).filter((c) => c.fields.length),
        sorts: FAMILY_SORTS.map((s) => ({ key: s.key, label: s.label, primary: true })),
        groupBy: FAMILY_DIMS.map((d) => ({ key: d.key, label: d.label, primary: true })),
        defaultColumns: FAMILY_DEFAULT_COLUMNS, defaultSort: { field: 'familySerial', dir: 'asc' },
        linkedMemberColumns: LINKED_MEMBER_COLUMNS.map(({ key, label }) => ({ key, label })),
        exportVariants: [
          { key: 'summary', label: 'Family summary' }, { key: 'members', label: 'Family people details' }, { key: 'complete', label: 'Complete family report' },
        ],
        defaultMemberColumns: DEFAULT_FAMILY_MEMBER_COLUMNS,
      },
      defaultAgeGroups: DEFAULT_AGE_GROUPS,
      rules: {
        memberStatusDefault: 'Person reports include approved people only, unless a Registration Status filter is added.',
        archived: 'Archived people are never included.',
        familyMembers: 'Family people counts and person-based family filters use every non-rejected person of the family.',
      },
      permissions: { view: perms.has('reports.read'), run: perms.has('reports.create'), export: perms.has('reports.export'), viewSensitive: canSens, families: perms.has('families.read') },
    };
  }

  templates() {
    return { categories: templateCategories() };
  }

  async fieldOptions(entity: 'members' | 'families', key: string, parent?: string) {
    const f = (entity === 'families' ? FAMILY_FIELD.get(key) : undefined) ?? MEMBER_FIELD.get(key);
    if (!f?.options) throw invalid({ field: 'This field has no list of values.' });
    if (parent !== undefined && !/^[A-Za-z0-9_-]{1,40}$/.test(parent)) throw invalid({ parent: 'Invalid parent.' });
    const o = f.options;
    let items: { value: string; label: string }[];
    if (o.kind === 'static') items = o.values;
    else if (o.kind === 'master') {
      const rows = await this.prisma.masterOption.findMany({ where: { categoryKey: o.category }, orderBy: [{ sortOrder: 'asc' }, { label: 'asc' }], select: { id: true, label: true, isActive: true } });
      items = [...(o.extra ?? []), ...rows.map((r) => ({ value: r.id, label: r.isActive ? r.label : `${r.label} (inactive)` }))];
    } else {
      const order = [{ sortOrder: 'asc' as const }, { name: 'asc' as const }];
      const sel = { id: true, name: true };
      const rows: { id: string; name: string }[] =
        o.level === 'district' ? await this.prisma.district.findMany({ orderBy: order, select: sel })
        : o.level === 'taluk' ? await this.prisma.taluk.findMany({ where: parent ? { districtId: parent } : {}, orderBy: order, select: sel })
        : o.level === 'gramPanchayat' ? await this.prisma.gramPanchayat.findMany({ where: parent ? { talukId: parent } : {}, orderBy: order, select: sel })
        : await this.prisma.village.findMany({ where: parent ? { gramPanchayatId: parent } : {}, orderBy: order, select: sel });
      items = rows.map((r) => ({ value: r.id, label: r.name }));
    }
    return { field: key, items };
  }

  // ───────── plan (validation + where) ─────────

  async plan(cfg: ReportConfigDto & { variant?: string; memberColumns?: string[] }, perms: Set<string>): Promise<Plan> {
    const entity = cfg.entity ?? 'members';
    const canSens = perms.has('reports.viewSensitive');
    const errors: Record<string, string> = {};
    const conditions = (cfg.conditions ?? []) as Cond[];
    const combinator = cfg.combinator ?? 'AND';
    const dir = cfg.sort?.dir === 'desc' ? 'desc' : 'asc';
    const ageGroups = this.ageGroups(cfg.ageGroups as AgeGroup[] | undefined, errors);
    let sensitive = false;
    if (entity === 'families' && !perms.has('families.read'))
      throw forbidden('The family report needs the "view family information" permission (Family Management: Read).', { required: ['families.read'] });

    const condWhere = <T>(i: number, c: Cond, f: { type: FieldType; operators?: string[]; where?: (op: string, v: unknown, v2: unknown) => T; sensitive?: boolean } | undefined): T | null => {
      if (!f) { errors[`conditions.${i}.field`] = 'Choose a field that can be filtered.'; return null; }
      const ops = f.operators ?? OPERATORS[f.type].map((o) => o.key);
      if (!ops.includes(c.op)) { errors[`conditions.${i}.op`] = 'Choose a condition for this field.'; return null; }
      if (f.sensitive) {
        if (!canSens) throw forbidden('Filtering by Aadhaar number needs the "view sensitive fields" permission for reports.', { required: ['reports.viewSensitive'] });
        sensitive = true;
      }
      try { return f.where!(c.op, c.value, c.value2); } catch (e) {
        if (e instanceof CondError) { errors[`conditions.${i}.value`] = e.message; return null; }
        throw e;
      }
    };

    if (entity === 'members') {
      const keys = cfg.columns?.length ? cfg.columns : DEFAULT_MEMBER_COLUMNS;
      const cols = keys.map((k) => MEMBER_FIELD.get(k) ?? ((errors.columns = `Unknown column "${k}".`), null)).filter((x): x is MemberField => !!x);
      if (new Set(keys).size !== keys.length) errors.columns = 'A column is selected twice.';
      const dims = (cfg.groupBy ?? []).map((k) => MEMBER_DIM.get(DIM_ALIASES[k] ?? k) ?? ((errors.groupBy = `Unknown grouping "${k}".`), null)).filter((x): x is MemberDim => !!x);
      const sortKey = cfg.sort?.field ?? 'serialNo';
      const sort = MEMBER_SORT.get(sortKey) ?? (MEMBER_FIELD.has(sortKey) && cfg.filters ? MEMBER_SORT.get('serialNo') : undefined);
      if (!sort) errors['sort.field'] = 'This field cannot be used for sorting.';
      const wheres = conditions.map((c, i) => condWhere(i, c, MEMBER_FIELD.get(c.field)?.where ? MEMBER_FIELD.get(c.field) : undefined));
      if (Object.keys(errors).length) throw invalid(errors);
      if (cols.some((c) => c.sensitive)) {
        if (!canSens) throw forbidden('The Aadhaar column needs the "view sensitive fields" permission for reports.', { required: ['reports.viewSensitive'] });
        sensitive = true;
      }
      const hasStatus = conditions.some((c) => c.field === 'status');
      const and: Prisma.MemberWhereInput[] = [memberWhere(pickMemberFilters(cfg.filters ?? {}), canSens, hasStatus ? {} : { status: 'APPROVED' })];
      const ws = wheres as Prisma.MemberWhereInput[];
      if (ws.length) and.push(combinator === 'OR' ? { OR: ws } : { AND: ws });
      return {
        entity, cols, dims, sort: sort!, dir, where: { AND: and }, includeAadhaar: cols.some((c) => c.sensitive) && canSens,
        conditions, combinator, ageGroups, sensitive, groupBy: dims.map((d) => d.key), sortKey: sort!.key, columns: cols.map((c) => c.key),
      };
    }

    const keys = (cfg.columns?.length ? cfg.columns : FAMILY_DEFAULT_COLUMNS).map((k) => FAMILY_COLUMN_ALIASES[k] ?? k);
    const cols = keys.map((k) => FAMILY_FIELD.get(k) ?? ((errors.columns = `Unknown column "${k}".`), null)).filter((x): x is FamilyField => !!x);
    const memberKeys = cfg.memberColumns?.length ? cfg.memberColumns : DEFAULT_FAMILY_MEMBER_COLUMNS;
    const memberCols = memberKeys.map((k) => MEMBER_FIELD.get(k) ?? ((errors.memberColumns = `Unknown person column "${k}".`), null)).filter((x): x is MemberField => !!x);
    const dims = (cfg.groupBy ?? []).map((k) => FAMILY_DIM.get(FAMILY_DIM_ALIASES[k] ?? k) ?? ((errors.groupBy = `Unknown grouping "${k}".`), null)).filter((x): x is FamilyDim => !!x);
    const sortKey = cfg.sort?.field ?? 'familySerial';
    const sort = FAMILY_SORT.get(sortKey) ?? (cfg.filters ? FAMILY_SORT.get('familySerial') : undefined);
    if (!sort) errors['sort.field'] = 'This field cannot be used for sorting.';

    // Family-level conditions apply to the family; member conditions mean
    // "at least one member who…" — combined into one member when AND, so a
    // family matches once however many of its members match.
    const famWheres: Prisma.FamilyWhereInput[] = [];
    const memWheres: Prisma.MemberWhereInput[] = [];
    let memberStatusCond = false;
    for (const [i, c] of conditions.entries()) {
      const ff = FAMILY_FIELD.get(c.field);
      if (ff?.key === 'memberCount') {
        const w = await this.memberCountWhere(i, c, errors);
        if (w) famWheres.push(w);
        continue;
      }
      if (ff) { const w = condWhere<Prisma.FamilyWhereInput>(i, c, ff.where ? ff : undefined); if (w) famWheres.push(w); continue; }
      const mf = MEMBER_FIELD.get(c.field);
      if (mf?.key === 'status') memberStatusCond = true;
      const w = condWhere<Prisma.MemberWhereInput>(i, c, mf?.where ? mf : undefined);
      if (w) memWheres.push(w);
    }
    if (Object.keys(errors).length) throw invalid(errors);
    if (memberCols.some((c) => c.sensitive)) {
      if (!canSens) throw forbidden('The Aadhaar column needs the "view sensitive fields" permission for reports.', { required: ['reports.viewSensitive'] });
      if (cfg.variant && cfg.variant !== 'summary') sensitive = true;
    }
    const memberBase: Prisma.MemberWhereInput = { archivedAt: null, ...(memberStatusCond ? {} : { status: { not: 'REJECTED' } }) };
    const parts: Prisma.FamilyWhereInput[] = [...famWheres];
    if (memWheres.length) {
      if (combinator === 'AND') parts.push({ members: { some: { AND: [memberBase, ...memWheres] } } });
      else parts.push(...memWheres.map((w) => ({ members: { some: { AND: [memberBase, w] } } })));
    }
    const and: Prisma.FamilyWhereInput[] = [];
    if (cfg.filters && Object.keys(cfg.filters).length) and.push(await this.fam.where(cfg.filters as never, canSens));
    if (parts.length) and.push(combinator === 'OR' ? { OR: parts } : { AND: parts });
    return {
      entity, cols, memberCols, dims, sort: sort!, dir, where: and.length ? { AND: and } : {},
      conditions, combinator, ageGroups, sensitive, groupBy: dims.map((d) => d.key), sortKey: sort!.key, columns: cols.map((c) => c.key),
    };
  }

  private ageGroups(groups: AgeGroup[] | undefined, errors: Record<string, string>): AgeGroup[] {
    if (!groups?.length) return DEFAULT_AGE_GROUPS;
    const g = groups.map((x) => ({ from: x.from, to: x.to ?? null })).sort((a, b) => a.from - b.from);
    for (const [i, x] of g.entries()) {
      if (x.to !== null && x.to < x.from) errors.ageGroups = `Age group ${ageGroupLabel(x)}: "to" must not be below "from".`;
      const prev = g[i - 1];
      if (prev && (prev.to === null || prev.to >= x.from)) errors.ageGroups = `Age groups ${ageGroupLabel(prev)} and ${ageGroupLabel(x)} overlap.`;
    }
    return g;
  }

  private async memberCountWhere(i: number, c: Cond, errors: Record<string, string>): Promise<Prisma.FamilyWhereInput | null> {
    let pred: (n: number) => boolean;
    try {
      const a = checkNum(c.value);
      switch (c.op) {
        case 'eq': pred = (n) => n === a; break;
        case 'gt': pred = (n) => n > a; break;
        case 'lt': pred = (n) => n < a; break;
        case 'gte': pred = (n) => n >= a; break;
        case 'lte': pred = (n) => n <= a; break;
        case 'between': { const b = checkNum(c.value2); if (b < a) throw new CondError('The second value must not be smaller than the first.'); pred = (n) => n >= a && n <= b; break; }
        default: errors[`conditions.${i}.op`] = 'Choose a condition for this field.'; return null;
      }
    } catch (e) {
      if (e instanceof CondError) { errors[`conditions.${i}.value`] = e.message; return null; }
      throw e;
    }
    const [all, sizes] = await Promise.all([
      this.prisma.family.findMany({ select: { id: true } }),
      this.prisma.member.groupBy({ by: ['familyId'], where: { status: { not: 'REJECTED' } }, _count: { _all: true } }),
    ]);
    const size = new Map(sizes.map((s) => [s.familyId, s._count._all]));
    return { id: { in: all.filter((f) => pred(size.get(f.id) ?? 0)).map((f) => f.id) } };
  }

  // ───────── output columns ─────────

  /** Group columns (when the grouping is not already a selected column) + selected columns. */
  outColumns(p: Plan, variant: 'summary' | 'members' | 'complete' = 'summary'): OutCol[] {
    const colKeys = new Set(p.cols.map((c) => c.key));
    const groupCols: OutCol[] = (p.dims as { key: string; label: string }[]).filter((d) => !colKeys.has(d.key)).map((d) => ({ key: `group_${d.key}`, label: d.label, cell: 'text', width: 18 }));
    const own = (c: MemberField | FamilyField): OutCol => ({ key: c.key, label: c.label, cell: cellOf(c.type, c.cell), width: c.width });
    if (p.entity === 'members' || variant === 'summary') return [...groupCols, ...p.cols.map(own)];
    let fam = p.cols.map(own);
    if (variant === 'members') {
      const id = fam.filter((c) => c.key === 'familyCode' || c.key === 'familySerial');
      fam = id.length ? id : [own(FAMILY_FIELD.get('familyCode')!)];
    }
    const mem = p.memberCols.map((c) => ({ ...own(c), key: `member_${c.key}`, label: fam.some((f) => f.label === c.label) ? `Person ${c.label}` : c.label }));
    return [...groupCols, ...fam, ...mem];
  }

  // ───────── members ─────────

  private async familySizes(ids: string[]) {
    if (!ids.length) return new Map<string, number>();
    const s = await this.prisma.member.groupBy({ by: ['familyId'], where: { familyId: { in: ids }, status: { not: 'REJECTED' } }, _count: { _all: true } });
    return new Map(s.map((x) => [x.familyId, x._count._all]));
  }

  private async memberCtx(p: MemberPlan, views: MemberView[]): Promise<Ctx> {
    const need = p.cols.some((c) => c.key === 'familySize');
    return { familySize: need ? await this.familySizes([...new Set(views.map((v) => v.family.id))]) : new Map(), includeAadhaar: p.includeAadhaar };
  }

  private memberRow(cols: MemberField[], m: MemberView, c: Ctx, groups?: string[], dims?: MemberDim[], prefix = ''): Row {
    const r: Row = { _id: m.id };
    if (groups && dims) dims.forEach((d, i) => { if (!cols.some((x) => x.key === d.key)) r[`group_${d.key}`] = groups[i]; });
    for (const col of cols) r[prefix + col.key] = col.get(m, c) ?? null;
    return r;
  }

  private async views(where: Prisma.MemberWhereInput, orderBy: Prisma.MemberOrderByWithRelationInput[], skip: number, take: number, _withAadhaarColumn: boolean) {
    const rows = await this.prisma.member.findMany({ where, orderBy, skip, take, include: memberInclude });
    // Reports only ever show masked Aadhaar, so the full number is never decrypted here.
    return rows.map((r) => memberView(r, { showSensitive: false }));
  }

  /** Grouped path: one light query over all matches → ordered ids + groups. */
  private async orderedMembers(p: MemberPlan) {
    const light = await this.prisma.member.findMany({ where: p.where, select: lightSelect, take: MAX_ROWS + 1 });
    if (light.length > MAX_ROWS) throw invalid({ conditions: `More than ${MAX_ROWS.toLocaleString('en-IN')} matching records; add a filter.` });
    const gctx: GCtx = { ageGroups: p.ageGroups, familySize: p.dims.some((d) => d.key === 'familySize') ? await this.familySizes([...new Set(light.map((l) => l.familyId))]) : new Map() };
    const keyed = light.map((l: Light) => {
      const g = p.dims.map((d) => d.get(l, gctx));
      return { id: l.id, serial: l.serialNo, sk: g.map((x) => x[0]), labels: g.map((x) => x[1]), sv: p.sort.light(l) };
    });
    keyed.sort((a, b) => {
      for (let i = 0; i < a.sk.length; i++) { const c = cmp(a.sk[i], b.sk[i]); if (c) return c; }
      const c = a.sv === null || b.sv === null ? cmp(a.sv, b.sv) : p.dir === 'asc' ? cmp(a.sv, b.sv) : -cmp(a.sv, b.sv);
      return c || a.serial - b.serial;
    });
    const groups = new Map<string, GroupOut>();
    for (const k of keyed) {
      const id = k.labels.join('\u0001');
      const g = groups.get(id) ?? { key: Object.fromEntries(p.dims.map((d, i) => [d.key, k.labels[i]])), label: k.labels.join(' / '), count: 0 };
      g.count++;
      groups.set(id, g);
    }
    return { ids: keyed.map((k) => k.id), labels: new Map(keyed.map((k) => [k.id, k.labels])), groups: [...groups.values()] };
  }

  private async byIds(p: MemberPlan, ids: string[]) {
    const rows = await this.views({ id: { in: ids } }, [], 0, ids.length, p.includeAadhaar);
    const at = new Map(rows.map((r) => [r.id, r]));
    return ids.map((id) => at.get(id)!).filter(Boolean);
  }

  private memberOrder(p: MemberPlan): Prisma.MemberOrderByWithRelationInput[] {
    return p.sortKey === 'serialNo' ? [p.sort.order(p.dir)] : [p.sort.order(p.dir), { serialNo: 'asc' }];
  }

  // ───────── families ─────────

  private async families(p: FamilyPlan) {
    const fams = await this.prisma.family.findMany({ where: p.where, include: famInclude, take: MAX_ROWS + 1 });
    if (fams.length > MAX_ROWS) throw invalid({ conditions: `More than ${MAX_ROWS.toLocaleString('en-IN')} matching families; add a filter.` });
    const keyed = fams.map((f) => {
      const g = p.dims.map((d) => d.get(f));
      return { f, sk: g.map((x) => x[0]), labels: g.map((x) => x[1]), sv: p.sort.get(f) };
    });
    keyed.sort((a, b) => {
      for (let i = 0; i < a.sk.length; i++) { const c = cmp(a.sk[i], b.sk[i]); if (c) return c; }
      const c = a.sv === null || b.sv === null ? cmp(a.sv, b.sv) : p.dir === 'asc' ? cmp(a.sv, b.sv) : -cmp(a.sv, b.sv);
      return c || cmp(a.f.familySerial, b.f.familySerial) || a.f.createdAt.getTime() - b.f.createdAt.getTime();
    });
    const groups = new Map<string, GroupOut>();
    if (p.dims.length) for (const k of keyed) {
      const id = k.labels.join('\u0001');
      const g = groups.get(id) ?? { key: Object.fromEntries(p.dims.map((d, i) => [d.key, k.labels[i]])), label: k.labels.join(' / '), count: 0, memberTotal: 0 };
      g.count++;
      g.memberTotal! += k.f.members.length;
      groups.set(id, g);
    }
    return { keyed, groups: [...groups.values()] };
  }

  private familyRow(p: FamilyPlan, f: Fam, labels: string[]): Row {
    const r: Row = { _id: f.id };
    p.dims.forEach((d, i) => { if (!p.cols.some((c) => c.key === d.key)) r[`group_${d.key}`] = labels[i]; });
    for (const c of p.cols) r[c.key] = c.get ? c.get(f) ?? null : null;
    return r;
  }

  // ───────── run ─────────

  async run(cfg: ReportConfigDto, perms: Set<string>) {
    const p = await this.plan(cfg, perms);
    const page = Math.max(1, cfg.page ?? 1);
    const pageSize = Math.min(Math.max(1, cfg.pageSize ?? 50), 200);
    const base = { entity: p.entity, page, pageSize, columns: this.outColumns(p).map(({ key, label, cell }) => ({ key, label, type: cell })), applied: await this.describe(p), sensitive: p.sensitive };

    if (p.entity === 'families') {
      const { keyed, groups } = await this.families(p);
      const slice = keyed.slice((page - 1) * pageSize, page * pageSize);
      const items = slice.map((k) => ({ ...this.familyRow(p, k.f, k.labels), _members: k.f.members.map(linkedMember) }));
      return { ...base, total: keyed.length, totalRecords: keyed.length, memberTotal: keyed.reduce((s, k) => s + k.f.members.length, 0), items, groups, groupByLabel: p.dims.map((d) => d.label).join(' / ') };
    }

    if (!p.dims.length) {
      const [total, views] = await Promise.all([this.prisma.member.count({ where: p.where }), this.views(p.where, this.memberOrder(p), (page - 1) * pageSize, pageSize, p.includeAadhaar)]);
      const ctx = await this.memberCtx(p, views);
      return { ...base, total, totalRecords: total, items: views.map((v) => this.memberRow(p.cols, v, ctx)), groups: [] as GroupOut[], groupByLabel: '' };
    }
    const o = await this.orderedMembers(p);
    const views = await this.byIds(p, o.ids.slice((page - 1) * pageSize, page * pageSize));
    const ctx = await this.memberCtx(p, views);
    return {
      ...base, total: o.ids.length, totalRecords: o.ids.length, groups: o.groups, groupByLabel: p.dims.map((d) => d.label).join(' / '),
      items: views.map((v) => this.memberRow(p.cols, v, ctx, o.labels.get(v.id), p.dims)),
    };
  }

  /** Group counts for an export's "Group totals" sheet. */
  async groupsFor(p: Plan): Promise<GroupOut[]> {
    if (!p.dims.length) return [];
    return p.entity === 'members' ? (await this.orderedMembers(p)).groups : (await this.families(p)).groups;
  }

  /** Total number of output rows of an export (for headers and the audit row). */
  async count(p: Plan, variant: 'summary' | 'members' | 'complete' = 'summary'): Promise<number> {
    if (p.entity === 'members') return this.prisma.member.count({ where: p.where });
    if (variant === 'summary') return this.prisma.family.count({ where: p.where });
    const fams = await this.prisma.family.findMany({ where: p.where, select: { id: true, _count: { select: { members: { where: { status: { not: 'REJECTED' } } } } } } });
    return fams.reduce((s, f) => s + (variant === 'complete' ? Math.max(1, f._count.members) : f._count.members), 0);
  }

  /** Every matching row, in preview order, in chunks (exports). */
  async *rows(p: Plan, variant: 'summary' | 'members' | 'complete' = 'summary'): AsyncGenerator<Row[]> {
    if (p.entity === 'members') {
      if (!p.dims.length) {
        for (let skip = 0; ; skip += CHUNK) {
          const views = await this.views(p.where, this.memberOrder(p), skip, CHUNK, p.includeAadhaar);
          if (!views.length) return;
          const ctx = await this.memberCtx(p, views);
          yield views.map((v) => this.memberRow(p.cols, v, ctx));
          if (views.length < CHUNK) return;
        }
      }
      const o = await this.orderedMembers(p);
      for (let i = 0; i < o.ids.length; i += CHUNK) {
        const views = await this.byIds(p, o.ids.slice(i, i + CHUNK));
        const ctx = await this.memberCtx(p, views);
        yield views.map((v) => this.memberRow(p.cols, v, ctx, o.labels.get(v.id), p.dims));
      }
      return;
    }
    const { keyed } = await this.families(p);
    if (variant === 'summary') {
      for (let i = 0; i < keyed.length; i += CHUNK) yield keyed.slice(i, i + CHUNK).map((k) => this.familyRow(p, k.f, k.labels));
      return;
    }
    const showSensitive = p.memberCols.some((c) => c.sensitive);
    const famCols = this.outColumns(p, variant).filter((c) => !c.key.startsWith('member_'));
    for (let i = 0; i < keyed.length; i += 200) {
      const part = keyed.slice(i, i + 200);
      const ms = await this.views({ familyId: { in: part.map((k) => k.f.id) }, status: { not: 'REJECTED' } }, [{ serialNo: 'asc' }], 0, 100_000, showSensitive);
      const ctx: Ctx = { familySize: new Map(part.map((k) => [k.f.id, k.f.members.length])), includeAadhaar: showSensitive };
      const byFam = new Map<string, MemberView[]>();
      for (const m of ms) byFam.set(m.family.id, [...(byFam.get(m.family.id) ?? []), m]);
      const out: Row[] = [];
      for (const k of part) {
        const fr = this.familyRow(p, k.f, k.labels);
        const famPart: Row = Object.fromEntries(famCols.map((col) => [col.key, col.key in fr ? fr[col.key] : FAMILY_FIELD.get(col.key)?.get?.(k.f) ?? null]));
        const members = byFam.get(k.f.id) ?? [];
        if (!members.length && variant === 'complete') out.push(famPart);
        for (const m of members) out.push({ ...famPart, ...this.memberRow(p.memberCols, m, ctx, undefined, undefined, 'member_') });
      }
      yield out;
    }
  }

  // ───────── readable summary of the filters ─────────

  async describe(p: Plan) {
    const ids = { master: new Set<string>(), district: new Set<string>(), taluk: new Set<string>(), gramPanchayat: new Set<string>(), village: new Set<string>() };
    const field = (k: string) => (p.entity === 'families' ? FAMILY_FIELD.get(k) : undefined) ?? MEMBER_FIELD.get(k)!;
    const vals = (c: Cond) => (Array.isArray(c.value) ? c.value.map(String) : c.value !== undefined && c.value !== null ? [String(c.value)] : []);
    for (const c of p.conditions) {
      const o = field(c.field).options;
      if (!o || o.kind === 'static') continue;
      for (const v of vals(c)) (o.kind === 'master' ? ids.master : ids[o.level]).add(v);
    }
    const names = new Map<string, string>();
    const sel = { id: true, name: true };
    const [m, d, t, g, v] = await Promise.all([
      ids.master.size ? this.prisma.masterOption.findMany({ where: { id: { in: [...ids.master] } }, select: { id: true, label: true } }) : [],
      ids.district.size ? this.prisma.district.findMany({ where: { id: { in: [...ids.district] } }, select: sel }) : [],
      ids.taluk.size ? this.prisma.taluk.findMany({ where: { id: { in: [...ids.taluk] } }, select: sel }) : [],
      ids.gramPanchayat.size ? this.prisma.gramPanchayat.findMany({ where: { id: { in: [...ids.gramPanchayat] } }, select: sel }) : [],
      ids.village.size ? this.prisma.village.findMany({ where: { id: { in: [...ids.village] } }, select: sel }) : [],
    ]);
    for (const x of m) names.set(x.id, x.label);
    for (const x of [...d, ...t, ...g, ...v]) names.set(x.id, x.name);
    return {
      combinator: p.combinator,
      conditions: p.conditions.map((c) => {
        const f = field(c.field);
        const op = OPERATORS[f.type].find((o) => o.key === c.op)!;
        const o = f.options;
        const label = (x: string) => (o?.kind === 'static' ? o.values.find((s) => s.value === x)?.label ?? x : o?.kind === 'master' ? o.extra?.find((e) => e.value === x)?.label ?? names.get(x) ?? x : names.get(x) ?? x);
        const values = (f as MemberField).sensitive ? ['(hidden)'] : f.options ? vals(c).map(label) : vals(c);
        if (c.op === 'between') values.push(String(c.value2));
        return { field: c.field, fieldLabel: f.label, op: c.op, opLabel: op.label, values };
      }),
      groupBy: (p.dims as { label: string }[]).map((d) => d.label),
      ageGroups: p.dims.some((d) => d.key === 'ageGroup') ? p.ageGroups.map(ageGroupLabel) : undefined,
      sort: { field: p.sortKey, label: (p.sort as { label: string }).label, dir: p.dir },
      memberStatusDefault: p.entity === 'members' && !p.conditions.some((c) => c.field === 'status') ? 'Approved people only' : undefined,
    };
  }

  /** Conditions for the audit log: sensitive values are never stored. */
  redacted(p: Plan) {
    return p.conditions.map((c) => (MEMBER_FIELD.get(c.field)?.sensitive ? { field: c.field, op: c.op, value: '[redacted]' } : c));
  }

  // ───────── legacy catalogue (GET /reports/catalogue) ─────────

  catalogue() {
    return {
      columns: MEMBER_FIELDS.map((c) => ({ key: c.key, label: c.label, entity: 'members', sensitive: !!c.sensitive })),
      familyColumns: FAMILY_FIELDS.map((c) => ({ key: c.key, label: c.label, entity: 'families' })),
      groupBy: MEMBER_DIMS.map((g) => ({ key: g.key, label: g.label })),
      familyGroupBy: FAMILY_DIMS.map((g) => ({ key: g.key, label: g.label })),
      categories: templateCategories().map((c) => ({ key: c.key, label: c.label, reports: c.templates })),
    };
  }
}

function optionMeta(o: OptionSource) {
  if (o.kind === 'static') return { kind: 'static', values: o.values };
  if (o.kind === 'master') return { kind: 'master', category: o.category };
  return { kind: 'location', level: o.level, parent: o.parent ?? null };
}

export { FAMILY_STATUSES, MEMBER_STATUSES };
