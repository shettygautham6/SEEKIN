import { expect, test } from "@playwright/test";
import AxeBuilder from "@axe-core/playwright";

test("storefront home renders with zero horizontal overflow, passes axe-core, and excludes live merchant QR/link", async ({ page }) => {
  await page.goto("/");
  await expect(page.getByRole("link", { name: /SEEKIN Home/i })).toBeVisible();
  await expect(page.getByRole("heading", { level: 1 })).toBeVisible({ timeout: 10000 });

  const html = await page.content();
  expect(html.toLowerCase()).not.toContain("razorpay.me");
  expect(html.toLowerCase()).not.toContain("qrcode.jpeg");

  const hasOverflow = await page.evaluate(() => document.documentElement.scrollWidth > window.innerWidth);
  expect(hasOverflow).toBe(false);

  const results = await new AxeBuilder({ page }).analyze();
  expect(results.violations).toEqual([]);
});

test("storefront key public routes handle navigation, deep-link refresh & 404 cleanly", async ({ page }) => {
  const pageErrors = [];
  page.on("pageerror", (err) => pageErrors.push(err.message));
  for (const path of ["/shop", "/offers", "/track-order", "/help", "/cart", "/wishlist", "/checkout", "/login", "/register", "/nonexistent-route-xyz"]) {
    await page.goto(path);
    const hasOverflow = await page.evaluate(() => document.documentElement.scrollWidth > window.innerWidth);
    expect(hasOverflow, `Horizontal overflow on ${path}`).toBe(false);
  }
  expect(pageErrors).toEqual([]);

  await expect(page.getByRole("heading", { name: /Page Not Found/i })).toBeVisible();
});

test("browse -> product detail -> variant select -> add to bag works if seeded RPCs are available", async ({ page }) => {
  await page.goto("/shop");
  const productLinks = page.locator('a[href^="/product/"]');
  await productLinks.first().waitFor({ state: "visible", timeout: 12000 });
  const count = await productLinks.count();
  expect(count).toBeGreaterThan(0);

  await productLinks.first().click();
  await expect(page).toHaveURL(/\/product\//);
  await expect(page.getByRole("heading", { level: 1 })).toBeVisible({ timeout: 10000 });

  const sizeBtn = page
    .getByRole("main")
    .getByRole("button", { name: /^(UK .+|US .+|EU .+|One Size|ONE SIZE|ONE_SIZE|S|M|L|XL|XXL)$/i })
    .first();
  await sizeBtn.waitFor({ state: "visible", timeout: 10000 });
  await sizeBtn.click();
  await expect(sizeBtn).toHaveAttribute("aria-pressed", "true");

  const addBtn = page.getByRole("button", { name: /Add to Bag/i }).first();
  await addBtn.click();
  await expect(page.getByRole("dialog", { name: /Shopping Bag/i })).toBeVisible();

  await page.getByRole("button", { name: /Proceed to Checkout/i }).click();
  await expect(page).toHaveURL(/\/checkout/);

  // Verify no hardcoded demo residency pre-filled and manual fields are immediately editable
  const pinInput = page.getByLabel(/Step 1: Enter 6-Digit Delivery PIN \/ ZIP Code/i);
  await expect(pinInput).toHaveValue("");
  await expect(page.getByLabel(/^City/i)).toHaveValue("");

  await pinInput.fill("400001");
  await expect(page.getByText(/Delivery available for PIN 400001/i)).toBeVisible({ timeout: 10000 });
  await expect(page.getByLabel(/^City/i)).toHaveValue("Mumbai");
  await expect(page.getByLabel(/State \(Place of Supply\)/i)).toHaveValue("Maharashtra");
  await expect(page.getByText(/Prepaid Manual UPI only/i)).toBeVisible();
  await expect(page.getByText(/Est\. 3–7 days/i).first()).toBeVisible();

  // Switch PIN dynamically and verify auto-update to Bengaluru, Karnataka + COD available
  await pinInput.fill("560001");
  await expect(page.getByText(/Delivery available for PIN 560001/i)).toBeVisible({ timeout: 10000 });
  await expect(page.getByLabel(/^City/i)).toHaveValue("Bengaluru");
  await expect(page.getByLabel(/State \(Place of Supply\)/i)).toHaveValue("Karnataka");
  await expect(page.getByText(/COD & Manual UPI available/i)).toBeVisible();

  // Verify consumer checkout has NO business/GST/B2B fields and NO Demo Residency
  await expect(page.getByText(/Demo Residency/i)).toHaveCount(0);
  await expect(page.getByLabel(/Billing GSTIN/i)).toHaveCount(0);
  await expect(page.getByLabel(/Business \/ Company Name/i)).toHaveCount(0);
  await expect(page.getByText(/Pricing Mode/i)).toHaveCount(0);
  await expect(page.getByText(/Minimum 20/i)).toHaveCount(0);

  // Verify Map option modal opens cleanly
  await page.getByRole("button", { name: /Update via Map/i }).click();
  await expect(page.getByRole("dialog", { name: /Select or Update Address via Map/i })).toBeVisible();
  await page.getByRole("button", { name: /Cancel/i }).click();
});

test("wholesale /b2b/checkout enforces minimum 20 units and exposes business GSTIN fields", async ({ page }) => {
  await page.goto("/b2b");
  await expect(page.getByRole("link", { name: /Open Business Checkout/i })).toBeVisible({ timeout: 10000 });
  await expect(page.getByText(/minimum 20 total units/i)).toBeVisible();

  // Open first wholesale product -> should preserve ?mode=wholesale
  const firstCard = page.locator('a[href*="/product/"]').first();
  await firstCard.waitFor({ state: "visible", timeout: 10000 });
  await firstCard.click();
  await expect(page).toHaveURL(/\/product\/.+\?mode=wholesale/);

  const sizeBtn = page
    .getByRole("main")
    .getByRole("button", { name: /^(UK .+|US .+|EU .+|One Size|ONE SIZE|ONE_SIZE|S|M|L|XL|XXL)$/i })
    .first();
  await sizeBtn.waitFor({ state: "visible", timeout: 10000 });
  await sizeBtn.click();
  await expect(sizeBtn).toHaveAttribute("aria-pressed", "true");

  // Default wholesale quick-set is 20 units; add & open Business Checkout
  const addWholesaleBtn = page.getByRole("button", { name: /Add 20 & Open Business Checkout/i });
  await addWholesaleBtn.click();
  await expect(page).toHaveURL(/\/b2b\/checkout/);

  await expect(page.getByText(/Demo Residency/i)).toHaveCount(0);
  await expect(page.getByLabel(/Company \/ Business Name/i)).toBeVisible();
  await expect(page.getByLabel(/Billing GSTIN/i)).toBeVisible();

  // Verify PIN-first check works on wholesale checkout too
  const pinInput = page.getByLabel(/Step 1: Enter 6-Digit Delivery PIN \/ ZIP Code/i);
  await pinInput.fill("560001");
  await expect(page.getByText(/Delivery available for PIN 560001/i)).toBeVisible({ timeout: 10000 });
  await expect(page.getByText(/Wholesale/i).first()).toBeVisible();
});
