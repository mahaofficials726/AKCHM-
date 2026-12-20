// Streaming report exports: real .xlsx (typed cells) and UTF-8 CSV with BOM.
import * as ExcelJS from 'exceljs';
import type { Response } from 'express';
import type { GroupOut, OutCol, Row } from './reports.service';

/** Cells starting with = + - @ tab or CR are prefixed with ' so spreadsheet apps never run them as formulas. */
export const guard = (s: string) => (/^[=+\-@\t\r]/.test(s) ? `'${s}` : s);

export function textOf(v: unknown): string {
  if (v === null || v === undefined) return '';
  if (typeof v === 'boolean') return v ? 'Yes' : 'No';
  if (v instanceof Date) return v.toISOString().slice(0, 10);
  return String(v);
}

export function csvCell(v: unknown, cell: OutCol['cell']): string {
  let s = textOf(v);
  if (cell === 'text') s = guard(s);
  return /[",\n\r]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s;
}

function xlsxValue(v: unknown, cell: OutCol['cell']): ExcelJS.CellValue {
  if (v === null || v === undefined || v === '') return null;
  if (cell === 'int') return typeof v === 'number' ? v : Number(v);
  if (cell === 'date') return typeof v === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(v) ? new Date(`${v}T00:00:00Z`) : (v as Date);
  return guard(textOf(v));
}

export interface ExportMeta {
  filename: string; sheet: string; total: number; details: [string, string][];
  groups?: { by: string; items: GroupOut[]; memberTotals: boolean };
}

function headers(res: Response, type: string, m: ExportMeta) {
  res.status(200);
  res.setHeader('Content-Type', type);
  res.setHeader('Content-Disposition', `attachment; filename="${m.filename}"`);
  res.setHeader('X-Report-Total', String(m.total));
  res.setHeader('Cache-Control', 'no-store');
  res.setHeader('Access-Control-Expose-Headers', 'Content-Disposition, X-Report-Total');
}

const write = (res: Response, s: string) => new Promise<void>((ok) => (res.write(s) ? ok() : res.once('drain', ok)));

export async function streamCsv(res: Response, cols: OutCol[], rows: AsyncIterable<Row[]>, m: ExportMeta) {
  headers(res, 'text/csv; charset=utf-8', m);
  await write(res, '﻿' + cols.map((c) => csvCell(c.label, 'text')).join(',') + '\r\n');
  for await (const chunk of rows) {
    if (!chunk.length) continue;
    await write(res, chunk.map((r) => cols.map((c) => csvCell(r[c.key], c.cell)).join(',')).join('\r\n') + '\r\n');
  }
  res.end();
}

export async function streamXlsx(res: Response, cols: OutCol[], rows: AsyncIterable<Row[]>, m: ExportMeta) {
  headers(res, 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', m);
  const wb = new ExcelJS.stream.xlsx.WorkbookWriter({ stream: res, useStyles: true, useSharedStrings: false });
  wb.creator = 'DMST';
  wb.created = new Date();
  const ws = wb.addWorksheet(m.sheet.slice(0, 31).replace(/[\\/?*[\]:]/g, ' '), { views: [{ state: 'frozen', ySplit: 1 }] });
  ws.columns = cols.map((c) => ({
    header: c.label, key: c.key, width: c.width ?? Math.max(10, c.label.length + 2),
    style: c.cell === 'date' ? { numFmt: 'dd-mm-yyyy' } : c.cell === 'int' ? { numFmt: '0' } : {},
  }));
  const head = ws.getRow(1);
  head.font = { bold: true, color: { argb: 'FFFFFFFF' } };
  head.fill = { type: 'pattern', pattern: 'solid', fgColor: { argb: 'FF101B3A' } };
  head.commit();
  for await (const chunk of rows) for (const r of chunk) ws.addRow(cols.map((c) => xlsxValue(r[c.key], c.cell))).commit();
  ws.commit();

  if (m.groups?.items.length) {
    const gs = wb.addWorksheet('Group totals');
    gs.columns = [{ header: m.groups.by, key: 'label', width: 40 }, { header: 'Count', key: 'count', width: 12, style: { numFmt: '0' } },
      ...(m.groups.memberTotals ? [{ header: 'Members', key: 'members', width: 12, style: { numFmt: '0' } }] : [])];
    gs.getRow(1).font = { bold: true };
    gs.getRow(1).commit();
    for (const g of m.groups.items) gs.addRow({ label: guard(g.label), count: g.count, members: g.memberTotal }).commit();
    const t = gs.addRow({ label: 'Overall total', count: m.groups.items.reduce((s, g) => s + g.count, 0), members: m.groups.items.reduce((s, g) => s + (g.memberTotal ?? 0), 0) });
    t.font = { bold: true };
    t.commit();
    gs.commit();
  }
  const ds = wb.addWorksheet('Report details');
  ds.columns = [{ header: 'Item', key: 'k', width: 24 }, { header: 'Value', key: 'v', width: 80 }];
  ds.getRow(1).font = { bold: true };
  ds.getRow(1).commit();
  for (const [k, v] of m.details) ds.addRow({ k, v: guard(v) }).commit();
  ds.commit();
  await wb.commit();
}
