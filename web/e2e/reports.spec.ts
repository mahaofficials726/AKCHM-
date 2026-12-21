// Reports acceptance workflow (docs/12-REPORTS-SPEC.md, "Acceptance"), against
// the live API and the real dmst_v2 database.
import { createRequire } from "node:module";
import { readFileSync } from "node:fs";
import path from "node:path";
import { expect, test, type Locator, type Page } from "@playwright/test";
import { login } from "./helpers";

// exceljs is a server dependency; borrow it to read the downloaded workbook.
const ExcelJS = createRequire(path.resolve(__dirname, "../../server/package.json"))("exceljs") as XL;
type XLSheet = { rowCount: number; getRow: (n: number) => { values: unknown; getCell: (c: number) => { value: unknown } }; getCell: (a: string) => { value: unknown } };
type XL = { Workbook: new () => { xlsx: { load: (b: ArrayBuffer) => Promise<unknown> }; worksheets: XLSheet[] } };

function parseCsv(text: string): string[][] {
  const rows: string[][] = [];
  let row: string[] = [], f = "", q = false;
  for (let i = 0; i < text.length; i++) {
    const ch = text[i];
    if (q) { if (ch === '"') { if (text[i + 1] === '"') { f += '"'; i++; } else q = false; } else f += ch; continue; }
    if (ch === '"') q = true;
    else if (ch === ",") { row.push(f); f = ""; }
    else if (ch === "\r" && text[i + 1] === "\n") { row.push(f); rows.push(row); row = []; f = ""; i++; }
    else f += ch;
  }
  if (f || row.length) { row.push(f); rows.push(row); }
  return rows;
}

const filter = (page: Page, n: number) => page.getByRole("listitem", { name: `Filter ${n}` });
const total = async (page: Page) => Number((await page.getByTestId("report-total").textContent())!.replace(/\D/g, ""));
async function apiTotal(page: Page, body: object) {
  const r = await page.request.post("/api/v1/reports/run", { data: { ...body, pageSize: 1 } });
  expect(r.ok()).toBeTruthy();
  return (await r.json()).total as number;
}
async function pickOption(sel: Locator, label: string) {
  await expect.poll(async () => (await sel.locator("option").allTextContents()).includes(label)).toBe(true);
  await sel.selectOption({ label });
}
async function download(page: Page, button: string) {
  const [dl] = await Promise.all([page.waitForEvent("download"), page.getByRole("button", { name: button }).click()]);
  const file = await dl.path();
  await expect(page.getByRole("status").filter({ hasText: /Downloaded/ })).toBeVisible();
  return { name: dl.suggestedFilename(), buf: readFileSync(file!) };
}

test.describe.serial("Reports", () => {
  test("person report: columns, multiple filters, run, export both formats, clear filters, clear columns, reset all", async ({ page }) => {
    await login(page);
    await page.goto("/reports?tab=builder");
    for (const h of ["1. Select report type", "2. Select columns", "3. Apply filters", "4. Generate report"]) await expect(page.getByRole("heading", { name: h })).toBeVisible();

    // 1. type
    await page.getByRole("radio", { name: /Member Report/ }).click();
    await expect(page.getByRole("radio", { name: /Member Report/ })).toHaveAttribute("aria-checked", "true");

    // 2. columns: clear, search, select all, pick, reorder
    const count = page.getByTestId("column-count");
    await expect(count).toHaveText(/9 of 41 columns selected/);
    await page.getByRole("button", { name: "Clear columns" }).click();
    await expect(count).toHaveText(/^0 of 41/);
    await page.getByRole("button", { name: "Select all" }).click();
    await expect(count).toHaveText(/^41 of 41/);
    await page.getByRole("button", { name: "Clear columns" }).click();
    await page.getByRole("button", { name: "Run report" }).click();
    await expect(page.getByRole("alert").filter({ hasText: "Select at least one column." }).first()).toBeVisible();
    const search = page.getByPlaceholder("Search fields");
    for (const f of ["Full Name", "Gender", "Age", "Present Residential District", "Person ID"]) {
      await search.fill(f);
      await page.getByRole("checkbox", { name: f, exact: true }).check();
    }
    await search.fill("");
    await expect(count).toHaveText(/^5 of 41/);
    await page.getByRole("button", { name: "Move Person ID up" }).click();
    await expect(page.getByLabel("Selected columns in order").getByRole("listitem").nth(3)).toContainText("Person ID");

    // 3. filters: Gender is Male AND Age between 18 and 70 AND Present residence is Bengaluru Urban
    await page.getByRole("button", { name: "Add filter" }).click();
    await filter(page, 1).getByLabel("Field").selectOption({ label: "Gender" });
    await pickOption(filter(page, 1).getByLabel("Value", { exact: true }), "Male");
    await page.getByRole("button", { name: "Add filter" }).click();
    await filter(page, 2).getByLabel("Field").selectOption({ label: "Age" });
    await filter(page, 2).getByLabel("Condition").selectOption({ label: "between" });
    await filter(page, 2).getByLabel("Value", { exact: true }).fill("18");
    // incomplete filter blocks the run
    await page.getByRole("button", { name: "Run report" }).click();
    await expect(filter(page, 2).getByRole("alert")).toHaveText("Enter both values.");
    await filter(page, 2).getByLabel("Second value").fill("70");
    await page.getByRole("button", { name: "Add filter" }).click();
    await filter(page, 3).getByLabel("Field").selectOption({ label: "Present residence" });
    await pickOption(filter(page, 3).getByLabel("District"), "Bengaluru Urban");
    const active = page.getByLabel("Active filters");
    await expect(active.getByRole("listitem")).toHaveCount(3);
    await expect(active).toContainText("Gender is Male");
    await expect(active).toContainText("Age between 18 and 70");
    await expect(active).toContainText("Present residence is Bengaluru Urban");

    // 4. run
    await page.getByRole("button", { name: "Run report" }).click();
    await expect(page.getByTestId("report-total")).toBeVisible();
    const table = page.getByRole("table", { name: "Report results" });
    await expect(table.getByRole("columnheader")).toHaveText(["Full Name", "Gender", "Age", "Person ID", "Present Residential District"]);
    const n = await total(page);
    expect(n).toBeGreaterThan(0);
    const genders = await table.locator("tbody tr td:nth-child(2)").allTextContents();
    expect(new Set(genders)).toEqual(new Set(["Male"]));
    for (const a of await table.locator("tbody tr td:nth-child(3)").allTextContents()) expect(Number(a)).toBeGreaterThanOrEqual(18);
    for (const d of await table.locator("tbody tr td:nth-child(5)").allTextContents()) expect(d).toBe("Bengaluru Urban");
    await expect(page.getByText("Gender is Male").last()).toBeVisible(); // applied-configuration summary

    await page.setViewportSize({ width: 1440, height: 900 });
    await page.screenshot({ path: "screenshots/1440-reports-member.png", fullPage: true });

    // exports: whole matching set, both formats
    const csv = await download(page, "Export CSV (.csv)");
    expect(csv.name).toMatch(/^member-report-\d{4}-\d{2}-\d{2}\.csv$/);
    expect([...csv.buf.subarray(0, 3)]).toEqual([0xef, 0xbb, 0xbf]);
    const rows = parseCsv(csv.buf.toString("utf8").slice(1));
    expect(rows[0]).toEqual(["Full Name", "Gender", "Age", "Person ID", "Present Residential District"]);
    expect(rows.length - 1).toBe(n);
    expect(rows.slice(1).every((r) => r[1] === "Male" && r[4] === "Bengaluru Urban")).toBe(true);
    const x = await download(page, "Export Excel (.xlsx)");
    expect(x.name).toMatch(/\.xlsx$/);
    const wb = new ExcelJS.Workbook();
    await wb.xlsx.load(x.buf as unknown as ArrayBuffer);
    const ws = wb.worksheets[0];
    expect(ws.rowCount - 1).toBe(n);
    expect((ws.getRow(1).values as unknown[]).slice(1)).toEqual(rows[0]);
    expect(typeof ws.getCell("C2").value).toBe("number");

    // outdated marker after a configuration change
    await page.getByLabel("Order", { exact: true }).selectOption("desc");
    await expect(page.getByTestId("outdated")).toBeVisible();
    await expect(page.getByRole("button", { name: "Export CSV (.csv)" })).toBeDisabled();
    await page.getByRole("button", { name: "Run again" }).click();
    await expect(page.getByTestId("outdated")).toHaveCount(0);

    // clear filters: type, columns, sort stay
    await page.getByRole("button", { name: "Clear filters" }).click();
    await expect(page.getByRole("listitem", { name: /^Filter/ })).toHaveCount(0);
    await expect(count).toHaveText(/^5 of 41/);
    await expect(page.getByLabel("Order", { exact: true })).toHaveValue("desc");
    await expect(page.getByRole("radio", { name: /Member Report/ })).toHaveAttribute("aria-checked", "true");
    await page.getByRole("button", { name: "Run report" }).click();
    await expect.poll(() => total(page)).toBe(await apiTotal(page, { entity: "members" }));

    // clear columns: type and filters stay
    await page.getByRole("button", { name: "Add filter" }).click();
    await filter(page, 1).getByLabel("Field").selectOption({ label: "Gender" });
    await pickOption(filter(page, 1).getByLabel("Value", { exact: true }), "Female");
    await page.getByRole("button", { name: "Clear columns" }).click();
    await expect(count).toHaveText(/^0 of 41/);
    await expect(filter(page, 1)).toBeVisible();
    await expect(page.getByLabel("Active filters")).toContainText("Gender is Female");
    await expect(page.getByRole("radio", { name: /Member Report/ })).toHaveAttribute("aria-checked", "true");

    // reset all (with confirmation)
    await page.getByRole("button", { name: "Reset all" }).click();
    const dlg = page.getByRole("dialog", { name: "Reset the whole report?" });
    await dlg.getByRole("button", { name: "Reset all" }).click();
    await expect(dlg).toHaveCount(0);
    await expect(page.getByRole("radio", { name: /Member Report/ })).toHaveAttribute("aria-checked", "false");
    await expect(page.getByText("Choose a report type first.")).toHaveCount(3);
    await expect(page.getByTestId("report-total")).toHaveCount(0);
  });

  test("family report: member-based filter, expandable rows, family exports", async ({ page }) => {
    await login(page);
    await page.goto("/reports?tab=builder");
    await page.getByRole("radio", { name: /Family Report/ }).click();
    await expect(page.getByTestId("column-count")).toHaveText(/^10 of 12/);
    await page.getByRole("button", { name: "Add filter" }).click();
    await filter(page, 1).getByLabel("Field").selectOption({ label: "Person gender" });
    await pickOption(filter(page, 1).getByLabel("Value", { exact: true }), "Female");
    await page.getByRole("button", { name: "Run report" }).click();
    await expect(page.getByTestId("report-total")).toBeVisible();
    const n = await total(page);
    expect(n).toBeGreaterThan(0);
    const table = page.getByRole("table", { name: "Report results" });
    await expect(table.getByRole("columnheader", { name: "Family Head" })).toBeVisible();
    const ids = await table.locator("tbody > tr > td:nth-child(2)").allTextContents();
    expect(new Set(ids).size).toBe(ids.length); // one row per family
    await table.getByRole("button", { name: /Show members of/ }).first().click();
    await expect(page.getByRole("table", { name: /^Members of/ }).first()).toBeVisible();
    await page.screenshot({ path: "screenshots/1440-reports-family.png", fullPage: true });

    const summary = await download(page, "Export CSV (.csv)");
    expect(summary.name).toMatch(/^family-summary-report-/);
    expect(parseCsv(summary.buf.toString("utf8").slice(1)).length - 1).toBe(n);
    await page.getByLabel("Family export", { exact: true }).selectOption({ label: "Family people details" });
    const members = await download(page, "Export CSV (.csv)");
    const mrows = parseCsv(members.buf.toString("utf8").slice(1));
    expect(mrows[0]).toEqual(["Family ID", "Family Serial Number", "Person ID", "Full Name", "Family Relationship", "Gender", "Age", "Mobile Number", "Registration Status"]);
    const memberTotal = Number((await page.getByText(/families · [\d,]+ members/).textContent())!.replace(/.*· ([\d,]+) members.*/, "$1").replace(/,/g, ""));
    expect(mrows.length - 1).toBe(memberTotal);
    await page.getByLabel("Family export", { exact: true }).selectOption({ label: "Complete family report" });
    const complete = await download(page, "Export Excel (.xlsx)");
    const wb = new ExcelJS.Workbook();
    await wb.xlsx.load(complete.buf as unknown as ArrayBuffer);
    expect(wb.worksheets[0].getRow(1).getCell(1).value).toBe("Family ID");
  });

  test("template, grouping with overall total, and mobile layout", async ({ page }) => {
    await login(page);
    await page.goto("/reports?tab=builder");
    await page.getByLabel("Template (optional)").selectOption({ label: "Gender-wise" });
    await expect(page.getByLabel("Group by", { exact: true })).toHaveValue("gender");
    await page.getByRole("button", { name: "Run report" }).click();
    const groups = page.getByRole("table", { name: "Group totals" });
    await expect(groups).toBeVisible();
    const n = await total(page);
    await expect(page.getByTestId("group-overall")).toHaveText(n.toLocaleString("en-IN"));
    await page.getByLabel("Group by", { exact: true }).selectOption("ageGroup");
    await expect(page.getByRole("group", { name: "Age groups (years)" })).toBeVisible();
    await page.getByRole("button", { name: "Run again" }).click();
    await expect(groups.getByRole("cell", { name: "18-25" })).toBeVisible();

    await page.setViewportSize({ width: 390, height: 844 });
    await page.waitForTimeout(400);
    await page.screenshot({ path: "screenshots/390-reports-grouped.png", fullPage: true });
    const overflow = await page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth);
    expect(overflow).toBeLessThanOrEqual(1);
  });

  test("viewer can run but not export; no Aadhaar column", async ({ page }) => {
    await login(page, "viewer");
    await page.goto("/reports?tab=builder");
    await page.getByRole("radio", { name: /Member Report/ }).click();
    await page.getByPlaceholder("Search fields").fill("Aadhaar");
    await expect(page.getByText("No field matches")).toBeVisible();
    await page.getByRole("button", { name: "Run report" }).click();
    await expect(page.getByTestId("report-total")).toBeVisible();
    await expect(page.getByRole("button", { name: "Export CSV (.csv)" })).toHaveCount(0);
  });
});
