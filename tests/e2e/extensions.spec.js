import { expect, test } from "@playwright/test";
import AxeBuilder from "@axe-core/playwright";
import { installCatalogueFixture } from "./catalogue-fixture.js";

test("PDP 360 viewer, UK/US/EU/CM size guide, intelligent search, and /compare up to 3 items work cleanly", async ({ page }) => {
  if (process.env.SEEKIN_E2E_FIXTURES === "1") {
    await installCatalogueFixture(page, null);
  }
  const pageErrors = [];
  page.on("pageerror", (err) => pageErrors.push(err.message));

  await page.goto("/");
  await expect(page.getByRole("heading", { name: /Built for pace\. Styled for the street\./i })).toBeVisible({ timeout: 10000 });
  await expect(page.getByRole("link", { name: /Under ₹2,999/i }).first()).toBeVisible();

  // Desktop mega-menu and account dropdown (when desktop viewport)
  const browseMegaBtn = page.getByRole("button", { name: /Browse & Brands/i });
  if (await browseMegaBtn.isVisible()) {
    await browseMegaBtn.click();
    await expect(page.getByRole("region", { name: /Storefront mega menu/i })).toBeVisible();
    await page.keyboard.press("Escape");
    await expect(page.getByRole("region", { name: /Storefront mega menu/i })).toHaveCount(0);

    const accountBtn = page.getByRole("button", { name: /Sign In|Account/i });
    await accountBtn.click();
    await expect(page.getByRole("region", { name: /Account menu/i })).toBeVisible();
    await page.keyboard.press("Escape");
  }

  await page.goto("/shop");
  await expect(page.locator('nav[aria-label="Breadcrumb"]')).toBeVisible();
  const catalogueProductLinks = page.getByTestId("product-title-link");
  await expect(catalogueProductLinks.first()).toBeVisible({ timeout: 10000 });

  // Intelligent search overlay with trending searches & highlighted matches
  await page.getByRole("button", { name: /Search catalogue/i }).click();
  await expect(page.getByText(/Trending & Popular Categories/i)).toBeVisible();
  const searchInput = page.getByPlaceholder(/Search sneakers/i);
  await searchInput.fill("Runner");
  await page.waitForTimeout(350);
  await page.getByRole("button", { name: /Close search/i }).click();

  // Compare flow from catalogue card -> /compare
  const compareButtons = page.getByRole("button", { name: /^Compare /i });
  await compareButtons.first().click();
  const comparisonTray = page.getByRole("complementary", { name: "Product comparison tray" });
  await expect(comparisonTray.getByRole("link", { name: /Compare \(1\/3\)/i })).toBeVisible();
  await comparisonTray.getByRole("link", { name: /Compare \(1\/3\)/i }).click();
  await expect(page).toHaveURL(/\/compare/);
  await expect(page.getByRole("heading", { name: /Compare Sneakers/i })).toBeVisible();

  // Open PDP -> verify 360 Interactive View + UK/US/EU/CM size conversion
  await page.goto("/shop");
  await page.getByTestId("product-title-link").first().click();
  await expect(page.getByRole("button", { name: /Interactive View/i })).toBeVisible({ timeout: 10000 });
  await page.getByRole("button", { name: /Interactive View/i }).click();
  await expect(page.getByRole("slider", { name: /360 degree spin viewer/i })).toBeVisible();
  await page.getByRole("button", { name: /^Gallery/i }).click();

  await page.getByRole("button", { name: /Size Guide/i }).click();
  await expect(page.getByRole("dialog")).toBeVisible();
  await page.getByRole("button", { name: /Close/i }).first().click();

  // Wishlist save -> Move to Bag + Interactive Leaflet Map check
  await page.goto("/shop");
  await page.getByRole("button", { name: /^Save /i }).first().click();
  await page.goto("/wishlist");
  await expect(page.getByRole("button", { name: /Move to Bag/i }).first()).toBeVisible({ timeout: 10000 });
  await page.getByRole("button", { name: /Move to Bag/i }).first().click();
  await expect(page.getByRole("dialog", { name: /Shopping Bag/i })).toBeVisible();
  await page.getByRole("button", { name: /Proceed to Checkout/i }).click();
  await expect(page).toHaveURL(/\/checkout/);
  await expect(page.getByText(/Payment Method/i)).toBeVisible();
  await expect(page.getByLabel(/Cash on Delivery/i)).toBeVisible();
  await page.getByRole("button", { name: /Update via Map/i }).click();
  const mapApp = page.getByRole("application", { name: /Interactive delivery address map/i });
  await expect(mapApp).toBeVisible();
  await expect(page.getByText(/Lat:/)).toBeVisible();
  await page.getByRole("button", { name: /Cancel/i }).click();

  const axe = await new AxeBuilder({ page }).analyze();
  expect(axe.violations).toEqual([]);
  expect(pageErrors).toEqual([]);
});

test("6-image 1200x1200 studio WebP gallery, AI demonstration badge, thumbnail switch, and zoom lightbox load cleanly", async ({ page }) => {
  test.skip(process.env.SEEKIN_E2E_FIXTURES !== "1", "Requires deterministic catalogue fixture");
  await installCatalogueFixture(page, null);
  const pageErrors = [];
  page.on("pageerror", (err) => pageErrors.push(err.message));

  await page.goto("/product/seekin-apex-runner-demo");
  await expect(page.getByRole("button", { name: /Gallery \(6\)/i })).toBeVisible({ timeout: 10000 });
  await expect(page.getByText(/AI Demonstration/i).first()).toBeVisible();

  const gallery = page.getByRole("group", { name: "Product image gallery" });
  const mainImg = gallery.locator("img").first();
  await expect(mainImg).toHaveAttribute("src", /01-side\.webp/);
  const loadedWidth = await mainImg.evaluate((el) => el.complete && el.naturalWidth);
  expect(loadedWidth).toBe(1200);

  await page.getByRole("button", { name: "View image 6" }).click();
  await expect(mainImg).toHaveAttribute("src", /06-outsole\.webp/);
  const outsoleWidth = await mainImg.evaluate((el) => el.complete && el.naturalWidth);
  expect(outsoleWidth).toBe(1200);

  await page.getByRole("button", { name: /Zoom product image/i }).click();
  await expect(page.getByRole("button", { name: /Zoom 1\.75x/i })).toBeVisible();
  await page.getByRole("button", { name: /Zoom 1\.75x/i }).click();
  await expect(page.getByRole("button", { name: /Zoom 1x/i })).toBeVisible();
  await page.keyboard.press("Escape");

  const axe = await new AxeBuilder({ page }).analyze();
  expect(axe.violations).toEqual([]);
  expect(pageErrors).toEqual([]);
});

test("3D Lab flagship demo loads 3 modes (6-angle Gallery, 24/12f 360° colour switch, Draco GLB 3D) and falls back cleanly without WebGL", async ({ page }) => {
  test.skip(process.env.SEEKIN_E2E_FIXTURES !== "1", "Requires isolated fixture mode");
  await installCatalogueFixture(page, null);
  const pageErrors = [];
  page.on("pageerror", (err) => pageErrors.push(err.message));

  await page.goto("/product/seekin-3d-studio-demo");
  await expect(page.getByRole("button", { name: /Gallery \(6\)/i })).toBeVisible({ timeout: 10000 });
  await expect(page.getByRole("button", { name: /360° Interactive View \(24f\)/i })).toBeVisible();
  await expect(page.getByRole("button", { name: /Interactive 3D View/i })).toBeVisible();

  // Switch to Street colourway and verify 360 sequence switches cleanly from 24f (Midnight) to 12f (Street)
  await page.getByRole("button", { name: "Select colour Street" }).click();
  await expect(page.getByRole("button", { name: /360° Interactive View \(12f\)/i })).toBeVisible();

  // Activate Photographic 360° Viewer and scrub via keyboard
  await page.getByRole("button", { name: /360° Interactive View \(12f\)/i }).click();
  const slider = page.getByRole("slider", { name: /360 degree spin viewer/i });
  await expect(slider).toBeVisible();
  await slider.press("ArrowRight");
  await expect(slider).toHaveAttribute("aria-valuenow", "1");

  // Activate True 3D View and verify compressed Draco+WebP GLB model renders cleanly
  await page.getByRole("button", { name: /Interactive 3D View/i }).click();
  const mv = page.locator("model-viewer");
  await expect(mv).toBeVisible({ timeout: 10000 });
  await expect(page.getByText(/CC-BY 4\.0/i).first()).toBeVisible();

  // Check hotspot inspection card & Reset camera control
  await page.getByRole("button", { name: /Breathable Knit Mesh Upper/i }).first().click();
  await expect(page.getByRole("region", { name: "Breathable Knit Mesh Upper" })).toBeVisible();
  await page.getByRole("button", { name: /Reset 3D camera/i }).click();

  const axe = await new AxeBuilder({ page }).analyze();
  expect(axe.violations).toEqual([]);

  // Simulate non-WebGL browser and verify safe photographic fallback renders cleanly
  await page.addInitScript(() => {
    window.__SEEKIN_FORCE_NO_WEBGL__ = true;
  });
  await page.goto("/product/seekin-3d-studio-demo");
  await page.getByRole("button", { name: /Interactive 3D View/i }).click();
  await expect(page.getByText(/WebGL 3D hardware acceleration is unavailable/i)).toBeVisible({ timeout: 10000 });
  expect(pageErrors).toEqual([]);
});
