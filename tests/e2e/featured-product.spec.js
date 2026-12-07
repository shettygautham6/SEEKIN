import { expect, test } from "@playwright/test";
import { installCatalogueFixture } from "./catalogue-fixture.js";

test.skip(process.env.SEEKIN_E2E_FIXTURES !== "1", "Runs against the isolated catalogue fixture");

test("featured collection uses real RPC fields for size, stock, colour, bag and wishlist", async ({ page }) => {
  await installCatalogueFixture(page);
  await page.goto("/");
  const feature = page.getByRole("region", { name: "Featured products" });
  await expect(feature.getByRole("heading", { name: "Studio Runner" })).toBeVisible();
  await feature.getByRole("button", { name: "Add to bag" }).click();
  await expect(feature.getByText("Choose a size to add this item.")).toBeVisible();
  await feature.getByRole("button", { name: "Blue", exact: true }).click();
  await expect(feature.getByRole("img", { name: "Blue demonstration sneaker" })).toBeVisible();
  await expect(feature.getByRole("option", { name: "UK 9 · Out of stock" })).toBeDisabled();
  await feature.getByLabel("Size", { exact: true }).selectOption({ label: "UK 8" });
  await feature.getByRole("button", { name: "Add to bag" }).click();
  await expect(feature.getByText("Added to your bag.")).toBeVisible();
  await expect(feature.getByText(/₹2,700.*to the threshold/)).toBeVisible();
  const wishlist = feature.getByRole("button", { name: "Save featured product to wishlist" });
  await wishlist.click();
  await expect(wishlist).toHaveAttribute("aria-pressed", "true");
  await feature.getByRole("button", { name: "Next featured product" }).press("ArrowRight");
  await expect(feature.getByRole("heading", { name: "Track Runner" })).toBeVisible();
  await feature.getByRole("link", { name: "Explore the collection" }).click();
  await expect(page).toHaveURL(/#shop-home$/);
});

test("homepage fits eight viewports and respects reduced motion", async ({ page }, testInfo) => {
  await installCatalogueFixture(page);
  await page.emulateMedia({ reducedMotion: "reduce" });
  await page.goto("/");
  const image = page.getByRole("region", { name: "Featured products" }).getByRole("img", { name: "Pink demonstration sneaker" });
  await expect(image).toBeVisible();
  await expect(image).toHaveCSS("animation-name", "none");
  for (const [width, height] of [[360, 800], [390, 844], [430, 932], [768, 1024], [1024, 768], [1280, 720], [1440, 900], [1920, 1080]]) {
    await page.setViewportSize({ width, height });
    expect(await page.evaluate(() => document.documentElement.scrollWidth), `viewport ${width}×${height}`).toBeLessThanOrEqual(width);
    if (width === 390 || width === 1440) await page.screenshot({ path: testInfo.outputPath(`seekin-home-${width}.png`), fullPage: true });
  }
});

test("catalogue search supports keyboard discovery and returns focus on dismissal", async ({ page }) => {
  await installCatalogueFixture(page);
  await page.goto("/");
  const trigger = page.getByRole("button", { name: "Search catalogue" });
  await trigger.click();
  const search = page.getByRole("searchbox");
  await search.fill("studio");
  const suggestion = page.locator("header").getByRole("link", { name: /Studio Runner/ });
  await expect(suggestion).toBeVisible();
  await search.press("ArrowDown");
  await expect(suggestion).toBeFocused();
  await suggestion.press("Escape");
  await expect(trigger).toBeFocused();
  await trigger.click();
  await search.press("Enter");
  await expect(page).toHaveURL(/\/search\?q=studio$/);
  await expect(page.getByRole("main").getByRole("link", { name: "Studio Runner", exact: true }).last()).toBeVisible();
});
