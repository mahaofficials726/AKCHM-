import { expect, type Page } from "@playwright/test";

export const USERS = {
  super: { email: "superadmin@dmst.local", password: process.env.SUPERADMIN_PASSWORD ?? "ChangeMe@2026" },
  viewer: { email: "viewer@dmst.local", password: process.env.TEST_ADMIN_PASSWORD ?? "Test@12345" },
};

export async function login(page: Page, who: keyof typeof USERS = "super", next?: string) {
  await page.goto(next ? `/login?next=${encodeURIComponent(next)}` : "/login");
  await page.getByLabel("Email").fill(USERS[who].email);
  await page.getByLabel(/^Password/).fill(USERS[who].password);
  await page.getByRole("button", { name: "Sign in" }).click();
  await expect(page).not.toHaveURL(/\/login/);
}

/** Picks the first real option in a labelled <select> (index 1 skips the placeholder). */
export async function pickFirst(page: Page, scope: ReturnType<Page["locator"]>, label: string, index = 1) {
  const sel = scope.getByLabel(label, { exact: true });
  await expect(sel).toBeEnabled();
  await expect.poll(async () => sel.locator("option").count()).toBeGreaterThan(index);
  const value = await sel.locator("option").nth(index).getAttribute("value");
  await sel.selectOption(value!);
  return value!;
}
