import { expect, test, type Page } from "@playwright/test";
import { login } from "./helpers";

const stamp = Date.now().toString().slice(-6);
const HEAD = `Eetest Head ${stamp}`;
const SPOUSE = `Eetest Spouse ${stamp}`;
const MOBILE = `9${stamp}${Math.floor(100 + Math.random() * 899)}`.slice(0, 10);

async function selectFirst(page: Page, scope: ReturnType<Page["locator"]>, label: string) {
  const sel = scope.getByLabel(label);
  await expect(sel).toBeEnabled();
  await expect.poll(() => sel.locator("option").count()).toBeGreaterThan(1);
  const v = await sel.locator("option").nth(1).getAttribute("value");
  await sel.selectOption(v!);
}

async function fillMember(page: Page, name: string, head: boolean) {
  const form = page.locator("section").filter({ has: page.getByLabel("2. Name") }).filter({ has: page.getByRole("group", { name: "8. Native place" }) }).last();
  await form.getByLabel("2. Name").fill(name);
  await form.getByLabel("3. Father / husband name").fill("Eetest Father");
  if (head) await form.getByLabel("4. Phone no.").fill(MOBILE);
  await selectFirst(page, form, "6. Gender");
  await selectFirst(page, form, "7. Caste");
  await form.getByLabel("11. Date of birth").fill(head ? "1980-05-02" : "1986-07-15");
  await expect(form.getByText(/Age: \d+ years \(calculated\)/)).toBeVisible();
  if (!head) await selectFirst(page, form, "Relationship to family head");
  if (head) {
    const native = form.getByRole("group", { name: "8. Native place" });
    await selectFirst(page, native, "District");
    await selectFirst(page, native, "Taluk");
    await form.getByLabel("Same as native place").check();
  }
  await form.getByLabel("12. Gotra / bedagu").fill("Kashyapa");
}

test.describe.serial("admin flows", () => {
  test("login redirects back to the requested page", async ({ page }) => {
    await page.goto("/members");
    await expect(page).toHaveURL(/\/login\?next=%2Fmembers/);
    await login(page, "super", "/members");
    await expect(page).toHaveURL(/\/members/);
    await expect(page.getByRole("heading", { name: "Person Management" })).toBeVisible();
    const nav = page.getByRole("navigation", { name: "Main" });
    await expect(nav.getByRole("link")).toHaveText(["Dashboard", "Approvals", "Person Management", "Registrations", "Family Management", "Reports", "Roles & Permissions", "Settings"]);
  });

  test("admin registration with two people, then approval issues a Person ID", async ({ page }) => {
    await login(page);
    await page.goto("/registrations/new");
    await page.getByRole("button", { name: "Continue to people" }).click();
    await fillMember(page, HEAD, true);
    await page.getByRole("button", { name: "Add another person" }).click();
    await fillMember(page, SPOUSE, false);
    await page.getByRole("button", { name: "Review registration" }).click();
    await expect(page.getByRole("table", { name: "People to register" }).getByText(SPOUSE)).toBeVisible();
    // Super admin holds direct approval; untick it so the application goes through Approvals.
    await page.getByLabel(/Approve directly/).uncheck();
    await page.getByRole("button", { name: "Submit for approval" }).click();
    await expect(page.getByText("Registration submitted. It is waiting in Approvals.")).toBeVisible();
    const serials = await page.getByTestId("serial-no").allTextContents();
    expect(serials).toHaveLength(2);
    expect(Number(serials[0])).toBeGreaterThan(0);

    await page.goto(`/approvals?q=${encodeURIComponent(HEAD)}`);
    await page.getByRole("link", { name: HEAD }).click();
    await expect(page.getByRole("heading", { name: HEAD })).toBeVisible();
    await page.getByRole("button", { name: "Approve application" }).click();
    await page.getByRole("dialog").getByRole("button", { name: "Approve application" }).click();
    await expect(page.getByTestId("issued-member-id")).toHaveText(/[A-Z]{4}-[A-Z]{4}-\d{4}-\d{2}/);
    await expect(page.getByRole("heading", { name: "Approval history" })).toBeVisible();
    await expect(page.getByRole("heading", { name: "Approval history" }).locator("xpath=ancestor::section").getByText("Approved", { exact: true })).toBeVisible();
  });

  test("person edit saves a changed field", async ({ page }) => {
    await login(page);
    await page.goto(`/members?q=${encodeURIComponent(HEAD)}`);
    await page.getByRole("link", { name: HEAD }).click();
    await page.getByRole("link", { name: "Edit person" }).click();
    await page.getByLabel("12. Gotra / bedagu").fill("Bharadwaja");
    await page.getByLabel("22. Remarks").fill("Edited by e2e");
    await page.getByRole("button", { name: "Save changes" }).click();
    await expect(page.getByText("Person details saved")).toBeVisible();
    await expect(page.getByText("Bharadwaja")).toBeVisible();
    await page.getByRole("tab", { name: "History" }).click();
    await expect(page.getByText(/Gotra/i).first()).toBeVisible();
  });

  test("family search by head name and by mobile number filter", async ({ page }) => {
    await login(page);
    await page.goto("/families");
    await page.getByRole("searchbox").fill(HEAD);
    await expect(page.locator("tbody tr")).toHaveCount(1);
    await expect(page.getByRole("link", { name: HEAD })).toBeVisible();

    await page.getByRole("searchbox").fill("");
    await page.getByRole("button", { name: /^Filters/ }).click();
    await page.getByRole("dialog").getByLabel("Mobile number").fill(MOBILE);
    await page.getByRole("button", { name: "Apply filters" }).click();
    await expect(page.locator("tbody tr")).toHaveCount(1);
    await expect(page.getByRole("link", { name: HEAD })).toBeVisible();

    await page.getByRole("link", { name: HEAD }).click();
    await expect(page.getByRole("table", { name: "People in the family" }).getByText(SPOUSE)).toBeVisible();
  });

  // Reports acceptance tests live in e2e/reports.spec.ts (docs/12-REPORTS-SPEC.md).

  test("Excel and CSV exports download", async ({ page }) => {
    await login(page);
    await page.goto("/members");
    for (const [item, ext] of [["Export to Excel (current filters)", ".xlsx"], ["Export to CSV (current filters)", ".csv"]] as const) {
      await page.getByRole("button", { name: /^Export/ }).click();
      const dl = page.waitForEvent("download");
      await page.getByRole("menuitem", { name: item }).click();
      const d = await dl;
      expect(d.suggestedFilename()).toContain(ext);
      const path = await d.path();
      expect(path).toBeTruthy();
    }
    await page.goto("/families");
    await page.getByRole("button", { name: /^Export/ }).click();
    const dl = page.waitForEvent("download");
    await page.getByRole("menuitem", { name: "All people of these families to CSV" }).click();
    expect((await dl).suggestedFilename()).toContain(".csv");
  });

  test("viewer sees read-only UI and the server refuses a write", async ({ page }) => {
    await login(page, "viewer");
    const nav = page.getByRole("navigation", { name: "Main" });
    await expect(nav.getByRole("link")).toHaveText(["Dashboard", "Person Management", "Family Management", "Reports"]);
    await page.goto("/members");
    await page.locator("tbody tr").first().getByRole("link").first().click();
    await page.waitForURL(/\/members\/c/);
    await expect(page.getByRole("button", { name: /Print member information/ })).toBeVisible();
    await expect(page.getByRole("link", { name: "Edit person" })).toHaveCount(0);
    await expect(page.getByRole("button", { name: "Archive" })).toHaveCount(0);
    const id = page.url().split("/").pop();
    await page.goto("/settings");
    await expect(page.getByRole("heading", { name: "You do not have access to this page" })).toBeVisible();
    const r = await page.request.patch(`/api/v1/members/${id ?? "x"}`, { data: { remarks: "viewer write" } });
    expect(r.status()).toBe(403);
    const r2 = await page.request.post("/api/v1/settings/social-links", { data: { platform: "WEBSITE", url: "https://example.org" } });
    expect(r2.status()).toBe(403);
  });

  test("settings logo and footer update shows on the login page", async ({ page, browser }) => {
    await login(page);
    await page.goto("/settings");
    const footer = `DMST footer ${stamp}`;
    await page.getByLabel("Footer text").fill(footer);
    await page.getByRole("button", { name: "Save footer and address" }).click();
    await expect(page.getByText("Footer and address saved")).toBeVisible();
    // 1x1 PNG
    const png = Buffer.from("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==", "base64");
    await page.getByTestId("logo-input").setInputFiles({ name: "logo.png", mimeType: "image/png", buffer: png });
    await expect(page.getByText("Logo updated")).toBeVisible();

    const ctx = await browser.newContext();
    const anon = await ctx.newPage();
    await anon.goto(`${test.info().project.use.baseURL}/login`);
    await expect(anon.getByTestId("login-footer")).toHaveText(footer);
    const logo = anon.getByAltText("Organization logo").first();
    await expect(logo).toBeVisible();
    expect(await logo.evaluate((img: HTMLImageElement) => img.complete && img.naturalWidth > 0)).toBe(true);
    await ctx.close();
  });
});
