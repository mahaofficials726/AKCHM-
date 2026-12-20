import { Injectable } from '@nestjs/common';
import * as ExcelJS from 'exceljs';
import type { Response } from 'express';
// (process.getBuiltinModule bypasses Jest's module registry, which cannot load ESM.)

// pdfkit pulls in ESM-only fontkit; Node's own require (require(esm), Node 22+)
// loads it the same way at runtime and under Jest.
const nodeRequire = (process.getBuiltinModule('node:module') as { createRequire: (p: string) => NodeJS.Require }).createRequire(__filename);
let PDFDocumentCtor: typeof import('pdfkit') | null = null;
const PDFDocument = () => (PDFDocumentCtor ??= nodeRequire('pdfkit') as typeof import('pdfkit'));
import type { MemberView } from './member-view';

export type Format = 'csv' | 'xlsx' | 'pdf';
export interface Col { key: string; label: string; width?: number }
export type Row = Record<string, unknown>;
export interface Group { label: string; count: number }

const cell = (v: unknown): string => {
  if (v === null || v === undefined) return '';
  if (typeof v === 'boolean') return v ? 'Yes' : 'No';
  if (v instanceof Date) return v.toISOString().slice(0, 10);
  return String(v);
};
const csvCell = (v: unknown) => {
  let s = cell(v);
  if (/^[=+\-@\t\r]/.test(s)) s = `'${s}`; // formula-injection guard
  return /[",\n\r]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s;
};

/** Flat row of the 22 fields (+ IDs, status) for member exports. */
export const MEMBER_EXPORT_COLS: Col[] = [
  { key: 'serialNo', label: 'Sl No.', width: 8 }, { key: 'memberCode', label: 'Member ID', width: 20 }, { key: 'applicationNo', label: 'Application No.', width: 18 },
  { key: 'familyCode', label: 'Family ID', width: 16 }, { key: 'fullName', label: 'Name', width: 24 }, { key: 'fatherOrHusbandName', label: 'Father / Husband name', width: 24 },
  { key: 'relationship', label: 'Relationship', width: 14 }, { key: 'mobile', label: 'Phone No.', width: 13 }, { key: 'aadhaar', label: 'Aadhaar No.', width: 16 },
  { key: 'gender', label: 'Gender', width: 9 }, { key: 'caste', label: 'Caste', width: 15 },
  { key: 'nativeDistrict', label: 'Native district', width: 16 }, { key: 'nativeTaluk', label: 'Native taluk', width: 15 }, { key: 'nativeGramPanchayat', label: 'Native GP', width: 15 }, { key: 'nativeVillage', label: 'Native village', width: 15 },
  { key: 'presentDistrict', label: 'Present district', width: 16 }, { key: 'presentTaluk', label: 'Present taluk', width: 15 }, { key: 'presentGramPanchayat', label: 'Present GP', width: 15 }, { key: 'presentVillage', label: 'Present village', width: 15 },
  { key: 'dateOfBirth', label: 'Date of birth', width: 12 }, { key: 'age', label: 'Age', width: 6 }, { key: 'gotraBedagu', label: 'Gotra / Bedagu', width: 15 },
  { key: 'education', label: 'Qualification', width: 18 }, { key: 'occupation', label: 'Job', width: 15 }, { key: 'maritalStatus', label: 'Marital status', width: 12 },
  { key: 'dateOfMarriage', label: 'Date of marriage', width: 13 }, { key: 'agricultureLand', label: 'Agriculture land', width: 10 }, { key: 'ownSite', label: 'Own site', width: 9 },
  { key: 'ownBuilding', label: 'Own building', width: 10 }, { key: 'rdNumber', label: 'RD No.', width: 12 }, { key: 'postalAddress', label: 'Postal address', width: 30 },
  { key: 'remarks', label: 'Remarks', width: 24 }, { key: 'status', label: 'Status', width: 12 }, { key: 'authorizedStatus', label: 'Authorized', width: 10 },
];

export function flattenMember(m: MemberView, includeAadhaar: boolean): Row {
  return {
    serialNo: m.serialNo, memberCode: m.memberCode, applicationNo: m.applicationNo, familyCode: m.family.familyCode, fullName: m.fullName,
    fatherOrHusbandName: m.fatherOrHusbandName, relationship: m.relationship?.label, mobile: m.mobile,
    aadhaar: includeAadhaar ? m.aadhaar?.full ?? m.aadhaar?.masked : m.aadhaar?.masked,
    gender: m.gender?.label, caste: m.caste?.label,
    nativeDistrict: m.nativePlace.district?.name, nativeTaluk: m.nativePlace.taluk?.name, nativeGramPanchayat: m.nativePlace.gramPanchayat?.name, nativeVillage: m.nativePlace.village?.name,
    presentDistrict: m.presentPlace.district?.name, presentTaluk: m.presentPlace.taluk?.name, presentGramPanchayat: m.presentPlace.gramPanchayat?.name, presentVillage: m.presentPlace.village?.name,
    dateOfBirth: m.dateOfBirth, age: m.age, gotraBedagu: m.gotraBedagu,
    education: m.education?.code === 'OTHER' && m.educationOther ? `Other: ${m.educationOther}` : m.education?.label,
    occupation: m.occupation?.label, maritalStatus: m.maritalStatus?.label, dateOfMarriage: m.dateOfMarriage,
    agricultureLand: m.agricultureLand, ownSite: m.ownSite, ownBuilding: m.ownBuilding, rdNumber: m.rdNumber, postalAddress: m.postalAddress,
    remarks: m.remarks, status: m.status, authorizedStatus: m.authorizedStatus,
  };
}

@Injectable()
export class ExportService {
  csv(cols: Col[], rows: Row[]): Buffer {
    const lines = [cols.map((c) => csvCell(c.label)).join(','), ...rows.map((r) => cols.map((c) => csvCell(r[c.key])).join(','))];
    return Buffer.from('﻿' + lines.join('\r\n'), 'utf8');
  }

  async xlsx(title: string, cols: Col[], rows: Row[], groups?: { by: string; items: Group[] }): Promise<Buffer> {
    const wb = new ExcelJS.Workbook();
    wb.creator = 'DMST';
    const ws = wb.addWorksheet(title.slice(0, 31).replace(/[\\/?*[\]:]/g, ' '));
    ws.columns = cols.map((c) => ({ header: c.label, key: c.key, width: c.width ?? Math.max(10, c.label.length + 2) }));
    ws.getRow(1).font = { bold: true, color: { argb: 'FFFFFFFF' } };
    ws.getRow(1).fill = { type: 'pattern', pattern: 'solid', fgColor: { argb: 'FF101B3A' } };
    ws.views = [{ state: 'frozen', ySplit: 1 }];
    for (const r of rows) ws.addRow(Object.fromEntries(cols.map((c) => [c.key, typeof r[c.key] === 'boolean' ? cell(r[c.key]) : r[c.key] ?? ''])));
    if (groups?.items.length) {
      const gs = wb.addWorksheet('Group totals');
      gs.columns = [{ header: groups.by, key: 'label', width: 40 }, { header: 'Count', key: 'count', width: 12 }];
      gs.getRow(1).font = { bold: true };
      for (const g of groups.items) gs.addRow(g);
      gs.addRow({ label: 'Total', count: groups.items.reduce((s, g) => s + g.count, 0) }).font = { bold: true };
    }
    return Buffer.from(await wb.xlsx.writeBuffer());
  }

  pdfTable(title: string, subtitle: string, cols: Col[], rows: Row[], groups?: { by: string; items: Group[] }): Promise<Buffer> {
    return this.pdf((doc) => {
      doc.fontSize(14).fillColor('#101B3A').text(title);
      doc.fontSize(8).fillColor('#555').text(subtitle).moveDown(0.5);
      const usable = doc.page.width - doc.page.margins.left - doc.page.margins.right;
      const totalW = cols.reduce((s, c) => s + (c.width ?? 12), 0);
      const widths = cols.map((c) => ((c.width ?? 12) / totalW) * usable);
      const fs = cols.length > 12 ? 5.5 : cols.length > 7 ? 7 : 8;
      const drawRow = (vals: string[], bold: boolean) => {
        doc.font(bold ? 'Helvetica-Bold' : 'Helvetica').fontSize(fs).fillColor('#000');
        const h = Math.max(...vals.map((v, i) => doc.heightOfString(v, { width: widths[i] - 4 }))) + 4;
        if (doc.y + h > doc.page.height - doc.page.margins.bottom) { doc.addPage(); if (!bold) drawRow(cols.map((c) => c.label), true); }
        const y = doc.y;
        let x = doc.page.margins.left;
        if (bold) doc.rect(x, y, usable, h).fill('#E8EEFC').fillColor('#000');
        vals.forEach((v, i) => { doc.text(v, x + 2, y + 2, { width: widths[i] - 4 }); x += widths[i]; });
        doc.moveTo(doc.page.margins.left, y + h).lineTo(doc.page.margins.left + usable, y + h).strokeColor('#DDD').stroke();
        doc.x = doc.page.margins.left;
        doc.y = y + h;
      };
      drawRow(cols.map((c) => c.label), true);
      for (const r of rows) drawRow(cols.map((c) => cell(r[c.key])), false);
      doc.moveDown().font('Helvetica-Bold').fontSize(9).text(`Total records: ${rows.length}`, doc.page.margins.left);
      if (groups?.items.length) {
        doc.moveDown(0.5).fontSize(10).text(`Totals by ${groups.by}`);
        doc.font('Helvetica').fontSize(8);
        for (const g of groups.items) doc.text(`${g.label}: ${g.count}`);
      }
    }, cols.length > 6);
  }

  /** Print-friendly single member profile (all 22 fields). */
  memberPdf(m: MemberView, includeAadhaar: boolean, org?: { footerText?: string | null }): Promise<Buffer> {
    const r = flattenMember(m, includeAadhaar);
    const fields: [string, unknown][] = [
      ['1. Sl No.', m.serialNo], ['2. Name', m.fullName], ['3. Father / Husband name', m.fatherOrHusbandName], ['4. Phone No.', m.mobile],
      ['5. Aadhaar No.', r.aadhaar], ['6. Gender', r.gender], ['7. Caste', r.caste],
      ['8. Native place', [r.nativeVillage, r.nativeGramPanchayat, r.nativeTaluk, r.nativeDistrict].filter(Boolean).join(', ')],
      ['9. Present residential place', [r.presentVillage, r.presentGramPanchayat, r.presentTaluk, r.presentDistrict].filter(Boolean).join(', ')],
      ['10. Unique ID', m.memberCode ?? `Not issued (application ${m.applicationNo})`], ['11. DOB / Age', `${m.dateOfBirth} (${m.age} years)`],
      ['12. Gotra / Bedagu', m.gotraBedagu], ['13. Qualification', r.education], ['14. Job', r.occupation], ['15. Marital status', r.maritalStatus],
      ['16. Date of marriage', m.dateOfMarriage], ['17. Agriculture land', m.agricultureLand], ['18. Own site', m.ownSite], ['19. Own building', m.ownBuilding],
      ['20. RD No.', m.rdNumber], ['21. Postal address', m.postalAddress], ['22. Remarks', m.remarks],
      ['Family ID', m.family.familyCode ?? '—'], ['Relationship to head', m.relationship?.label], ['Status', `${m.status} / ${m.authorizedStatus}${m.archivedAt ? ' (archived)' : ''}`],
    ];
    return this.pdf((doc) => {
      doc.fontSize(16).fillColor('#101B3A').text('Member profile');
      doc.fontSize(9).fillColor('#555').text(`${m.fullName} · ${m.memberCode ?? m.applicationNo} · printed ${new Date().toISOString().slice(0, 10)}`).moveDown();
      for (const [k, v] of fields) {
        const y = doc.y;
        doc.font('Helvetica-Bold').fontSize(9).fillColor('#333').text(k, 50, y, { width: 170 });
        doc.font('Helvetica').fillColor('#000').text(cell(v) || '—', 225, y, { width: 320 });
        doc.y = Math.max(doc.y, y + 14) + 3;
      }
      if (org?.footerText) doc.moveDown(2).fontSize(7).fillColor('#777').text(org.footerText, 50);
    }, false);
  }

  private pdf(draw: (doc: PDFKit.PDFDocument) => void, landscape: boolean): Promise<Buffer> {
    return new Promise((resolve, reject) => {
      const Ctor = PDFDocument();
      const doc = new Ctor({ size: 'A4', layout: landscape ? 'landscape' : 'portrait', margin: 36, bufferPages: true });
      const chunks: Buffer[] = [];
      doc.on('data', (c: Buffer) => chunks.push(c));
      doc.on('end', () => resolve(Buffer.concat(chunks)));
      doc.on('error', reject);
      draw(doc);
      doc.end();
    });
  }

  async send(res: Response, format: Format, base: string, title: string, subtitle: string, cols: Col[], rows: Row[], groups?: { by: string; items: Group[] }) {
    const stamp = new Date().toISOString().slice(0, 10);
    const name = `${base}-${stamp}.${format}`;
    let buf: Buffer;
    let type: string;
    if (format === 'csv') { buf = this.csv(cols, rows); type = 'text/csv; charset=utf-8'; }
    else if (format === 'xlsx') { buf = await this.xlsx(title, cols, rows, groups); type = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'; }
    else { buf = await this.pdfTable(title, subtitle, cols, rows, groups); type = 'application/pdf'; }
    this.sendBuffer(res, buf, type, name);
  }

  sendBuffer(res: Response, buf: Buffer, type: string, filename: string, inline = false) {
    res.setHeader('Content-Type', type);
    res.setHeader('Content-Disposition', `${inline ? 'inline' : 'attachment'}; filename="${filename}"`);
    res.setHeader('Content-Length', String(buf.length));
    res.setHeader('Access-Control-Expose-Headers', 'Content-Disposition');
    res.end(buf);
  }
}
