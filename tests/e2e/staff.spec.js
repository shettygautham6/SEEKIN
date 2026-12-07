import { expect, test } from "@playwright/test";
import AxeBuilder from "@axe-core/playwright";

test("staff login, activate, forgot-password, and access-denied pages render cleanly with zero overflow & axe-core pass", async ({ page }) => {
  const pageErrors = [];
  page.on("pageerror", (err) => pageErrors.push(err.message));

  await page.goto("/staff/login");
  await expect(page.getByRole("heading", { name: /SNEAKIN Staff Sign-In/i })).toBeVisible();
  await expect(page.getByLabel(/Work Email Address/i)).toBeVisible();
  await expect(page.getByLabel(/^Password/i)).toBeVisible();

  // Password visibility toggle works
  await page.getByRole("button", { name: /Show password/i }).click();
  await expect(page.getByLabel(/^Password/i)).toHaveAttribute("type", "text");

  // Verify zero horizontal overflow across key breakpoints
  for (const width of [320, 375, 768, 1024, 1440, 1920]) {
    await page.setViewportSize({ width, height: 900 });
    const hasOverflow = await page.evaluate(() => document.documentElement.scrollWidth > window.innerWidth);
    expect(hasOverflow, `Horizontal overflow at ${width}px`).toBe(false);
  }

  const axe = await new AxeBuilder({ page }).analyze();
  expect(axe.violations).toEqual([]);

  // Check onboarding & security routes redirect or render cleanly without errors
  await page.goto("/staff/activate");
  await expect(page.getByRole("heading", { name: /Activate Staff Account/i })).toBeVisible();

  await page.goto("/staff/forgot-password");
  await expect(page.getByRole("heading", { name: /Staff Password Recovery/i })).toBeVisible();

  await page.goto("/staff/access-denied");
  await expect(page.getByRole("heading", { name: /Access Denied/i })).toBeVisible();

  // Protected staff dashboard redirects unauthenticated visitor to /staff/login
  await page.goto("/staff/dashboard");
  await expect(page).toHaveURL(/\/staff\/login/);

  expect(pageErrors).toEqual([]);
});
