import { test } from "@playwright/test";
import { login } from "./helpers";

const PAGES = ["/dashboard", "/approvals", "/members", "/registrations", "/registrations/new", "/families", "/reports", "/roles", "/settings", "/settings?tab=locations"];

for (const width of [1440, 390]) {
  test(`screenshots at ${width}px`, async ({ page }) => {
    test.skip(!process.env.SCREENS, "set SCREENS=1 to capture screenshots");
    test.setTimeout(240_000);
    await page.setViewportSize({ width, height: width > 500 ? 900 : 844 });
    await page.goto("/login");
    await page.waitForLoadState("networkidle");
    await page.screenshot({ path: `screenshots/${width}-login.png`, fullPage: true });
    await login(page);
    for (const p of PAGES) {
      await page.goto(p);
      await page.waitForLoadState("networkidle");
      await page.waitForTimeout(800);
      await page.screenshot({ path: `screenshots/${width}-${p.slice(1).replace(/[/?=]/g, "_")}.png`, fullPage: true });
    }
    // Detail pages: first member, first family, first application, first role.
    for (const [list, prefix] of [["/members", "member"], ["/families", "family"], ["/approvals", "application"], ["/roles", "role"]] as const) {
      await page.goto(list);
      await page.waitForLoadState("networkidle");
      const row = page.locator("tbody tr").first();
      await row.locator("td").nth(2).click();
      await page.waitForURL((u) => u.pathname.split("/").length > 2);
      await page.waitForLoadState("networkidle");
      await page.waitForTimeout(800);
      await page.screenshot({ path: `screenshots/${width}-${prefix}-detail.png`, fullPage: true });
    }
  });
}
