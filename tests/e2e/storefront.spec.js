import { expect, test } from "@playwright/test";
import AxeBuilder from "@axe-core/playwright";
import { installCatalogueFixture } from "./catalogue-fixture.js";

test.beforeEach(async ({ page }) => {
  if (process.env.SEEKIN_E2E_FIXTURES === "1") await installCatalogueFixture(page);
});

test("storefront home renders with zero horizontal overflow, passes axe-core, and excludes live merchant QR/link", async ({ page }) => {
  const favicon = await page.request.get("/favicon.svg");
  expect(favicon.ok()).toBe(true);
  expect(favicon.headers()["content-type"]).toContain("image/svg+xml");

  await page.goto("/");
  await expect(page.getByRole("link", { name: /SNEAKIN Home/i })).toBeVisible();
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
  const productLinks = page.getByTestId("product-title-link");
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

test("legacy wholesale entry points redirect to retail and old deep links cannot enable bulk checkout", async ({ page }) => {
  for (const path of ["/b2b", "/b2b/checkout"]) {
    await page.goto(path);
    await expect(page).toHaveURL(/\/shop$/);
  }
  const product = page.getByTestId("product-title-link").first();
  await expect(product).toBeVisible();
  const href = await product.getAttribute("href");
  await page.goto(href + "?mode=wholesale");
  await expect(page.getByRole("button", { name: "Add to Bag", exact: true }).first()).toBeVisible();
  await expect(page.getByText(/Business Checkout/)).toHaveCount(0);
});

test("manufacturer references stay separate from purchasable demo items", async ({ page }) => {
  await page.goto("/sneaker-guide");
  await expect(page.getByRole("heading", { name: "Sneaker reference guide" })).toBeVisible();
  await expect(page.getByRole("link", { name: /^Reference source:/ })).toHaveCount(16);
  await expect(page.getByText("AUTHORIZED PRODUCT IMAGE PENDING")).toHaveCount(16);
  await expect(page.getByRole("button", { name: /buy|add to bag/i })).toHaveCount(0);
});

test("mobile product gallery changes photo on a horizontal touch swipe", async ({ browser, baseURL }) => {
  test.skip(process.env.SEEKIN_E2E_FIXTURES !== "1", "Requires deterministic variant media fixtures");
  const context = await browser.newContext({
    viewport: { width: 390, height: 844 },
    deviceScaleFactor: 1,
    isMobile: true,
    hasTouch: true,
  });
  const page = await context.newPage();
  await installCatalogueFixture(page);
  await page.goto(`${baseURL}/product/studio-runner`);

  const gallery = page.getByRole("group", { name: "Product image gallery" });
  const image = gallery.locator("img").first();
  await expect(image).toHaveAttribute("src", /sneakers-pink\.svg/);
  await gallery.evaluate((element) => {
    const start = new Touch({ identifier: 1, target: element, clientX: 300, clientY: 220 });
    const end = new Touch({ identifier: 1, target: element, clientX: 100, clientY: 220 });
    element.dispatchEvent(new TouchEvent("touchstart", { bubbles: true, touches: [start] }));
    element.dispatchEvent(new TouchEvent("touchend", { bubbles: true, changedTouches: [end] }));
  });
  await expect(image).toHaveAttribute("src", /sneakers-sky\.svg/);
  await context.close();
});

test("size, colour and stock filters share a variant and persist in the URL", async ({ page }) => {
  test.skip(process.env.SEEKIN_E2E_FIXTURES !== "1", "Requires deterministic stock fixtures");
  await page.goto("/shop?size=UK+9&color=Blue&in_stock=1");
  await expect(page.getByText("0 published product(s)")).toBeVisible();
  await expect(page.getByText("Size: UK 9")).toBeVisible();
  await page.goto("/shop?size=UK+8&color=Blue&in_stock=1");
  await expect(page.getByText("2 published product(s)")).toBeVisible();
  await expect(page.getByText("Colour: Blue")).toBeVisible();
  await page.reload();
  await expect(page.getByText("2 published product(s)")).toBeVisible();
  const mobileFilters = page.getByRole("button", { name: "Filters", exact: true });
  const mobile = await mobileFilters.isVisible();
  if (mobile) await mobileFilters.click();
  const controls = mobile ? page.getByRole("dialog", { name: "Product filters" }) : page.locator("aside");
  await controls.getByRole("checkbox", { name: "Pink", exact: true }).click();
  if (mobile) await controls.getByRole("button", { name: "Apply filters" }).click();
  await expect(page.getByRole("button", { name: "Remove Colour: Pink" })).toBeVisible();
  expect(new URL(page.url()).searchParams.getAll("color")).toEqual(["Blue", "Pink"]);
  await page.getByRole("button", { name: "Remove Colour: Blue" }).click();
  expect(new URL(page.url()).searchParams.getAll("color")).toEqual(["Pink"]);
  await page.getByRole("button", { name: "Clear all", exact: true }).first().click();
  await expect(page).toHaveURL(/\/shop$/);
});

test("retail demo checkout quotes coupons and submits one idempotent fixture order", async ({ page, browser, baseURL }) => {
  test.skip(process.env.SEEKIN_E2E_FIXTURES !== "1", "No real checkout requests");
  const state = {};
  await installCatalogueFixture(page, undefined, state);
  await page.goto("/search?q=Studio");
  await page.getByTestId("product-title-link").filter({ hasText: "Studio Runner" }).first().click();
  await page.getByRole("main").getByRole("button", { name: "UK 8", exact: true }).click();
  await page.getByRole("button", { name: "Add to Bag", exact: true }).first().click();
  await page.getByRole("button", { name: "Proceed to Checkout" }).click();
  await page.getByLabel("Full Name").fill("Test Shopper");
  await page.getByLabel(/Email \(for order/).fill("shopper@example.invalid");
  await page.getByLabel("Phone", { exact: true }).fill("9999999999");
  await page.getByLabel(/Enter 6-Digit Delivery PIN/).fill("560001");
  await page.getByLabel("Recipient Name").fill("Test Shopper");
  await page.getByLabel("Delivery Phone").fill("9999999999");
  await page.getByLabel(/Address Line 1/).fill("Demo address");
  await expect(page.getByLabel(/^City/)).toHaveValue("Bengaluru");
  await page.getByLabel("Coupon Code").fill("INVALID");
  await page.getByRole("button", { name: "Apply", exact: true }).click();
  await expect(page.getByText("Invalid or expired coupon")).toBeVisible();
  await page.getByLabel("Coupon Code").fill("LOCAL10");
  await page.getByRole("button", { name: "Apply", exact: true }).click();
  await expect(page.getByText("Discount (LOCAL10)")).toBeVisible();
  const placement = page.waitForRequest((request) => request.url().endsWith("/storefront_place_order"));
  await page.getByRole("button", { name: "Confirm & Place Order" }).click();
  const payload = (await placement).postDataJSON().p_payload;
  expect(payload.checkout_mode).toBe("retail");
  expect(payload.idempotency_key).toBeTruthy();
  await expect(page).toHaveURL(/\/order-confirmation\?order=SKN-FIXTURE-02/);
  const admin = await browser.newPage({ baseURL });
  try {
    await installCatalogueFixture(admin, { role: "owner", aal: "aal2", status: "active" }, state);
    await admin.goto("/admin/orders");
    const row = admin.getByRole("row").filter({ hasText: "SKN-FIXTURE-02" });
    await row.getByRole("button", { name: "Inspect" }).click();
    await admin.getByRole("dialog").getByRole("button", { name: "Mark processing", exact: true }).click();
    await expect(row.getByText("processing", { exact: true })).toBeVisible();
  } finally {
    await admin.close();
  }
});
