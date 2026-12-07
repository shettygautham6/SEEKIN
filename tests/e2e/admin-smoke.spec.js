import { expect, test } from "@playwright/test";
import AxeBuilder from "@axe-core/playwright";

test("admin login screen renders at /admin/login with zero horizontal overflow and passes axe-core", async ({ page }) => {
  await page.goto("/admin/login");
  await expect(page.getByRole("heading", { name: /SNEAKIN Administration/i })).toBeVisible();

  const hasOverflow = await page.evaluate(() => document.documentElement.scrollWidth > window.innerWidth);
  expect(hasOverflow).toBe(false);

  const results = await new AxeBuilder({ page }).analyze();
  expect(results.violations).toEqual([]);
});
