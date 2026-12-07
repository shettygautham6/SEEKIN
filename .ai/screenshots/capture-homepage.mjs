import { chromium } from "@playwright/test";
import AxeBuilder from "@axe-core/playwright";

const browser = await chromium.launch({ channel: "chrome" });
const context = await browser.newContext({ viewport: { width: 1440, height: 900 } });
const page = await context.newPage();
const errors = [];
const resourceFailures = [];
page.on("pageerror", (error) => errors.push(error.message));
page.on("console", (message) => {
  if (message.type() === "error") errors.push(message.text());
});
page.on("response", (response) => {
  if (response.status() < 400) return;
  const url = new URL(response.url());
  resourceFailures.push(`${response.status()} ${url.hostname === "localhost" ? url.pathname : "external resource"}`);
});
page.on("requestfailed", (request) => {
  const url = new URL(request.url());
  resourceFailures.push(`${request.failure()?.errorText || "request failed"} ${url.hostname === "localhost" ? url.pathname : "external resource"}`);
});

await page.goto("http://localhost:5173/", { waitUntil: "networkidle", timeout: 30000 });
await page.getByRole("heading", { name: "Built for pace. Styled for the street." }).waitFor();
await page.waitForTimeout(8500);
await page.screenshot({ path: ".ai/screenshots/sneakin-home-desktop.png", fullPage: true });
const desktop = await page.evaluate(() => ({
  width: innerWidth,
  scrollWidth: document.documentElement.scrollWidth,
  images: [...document.images].map((image) => ({ src: image.getAttribute("src"), ok: image.complete && image.naturalWidth > 0 })),
  links: [...document.querySelectorAll("main a")].map((link) => ({ text: link.innerText.trim().slice(0, 50), href: link.getAttribute("href") })),
}));
const desktopA11y = await new AxeBuilder({ page }).analyze();

await page.setViewportSize({ width: 390, height: 844 });
await page.reload({ waitUntil: "networkidle", timeout: 30000 });
await page.getByRole("heading", { name: "Built for pace. Styled for the street." }).waitFor();
await page.waitForTimeout(8500);
await page.screenshot({ path: ".ai/screenshots/sneakin-home-mobile.png", fullPage: true });
const mobile = await page.evaluate(() => ({
  width: innerWidth,
  scrollWidth: document.documentElement.scrollWidth,
  imageCount: document.images.length,
  failedImages: [...document.images].filter((image) => !image.complete || !image.naturalWidth).map((image) => image.src),
}));
const mobileA11y = await new AxeBuilder({ page }).analyze();
await page.getByRole("button", { name: "Open menu" }).click();
await page.getByRole("dialog", { name: "Storefront menu" }).waitFor();
await page.getByRole("link", { name: "Running", exact: true }).click();
const mobileMenuRoute = page.url();

await page.setViewportSize({ width: 1440, height: 900 });
await page.goto("http://localhost:5173/", { waitUntil: "domcontentloaded", timeout: 30000 });
await page.getByRole("button", { name: /Browse & Brands/ }).click();
await page.getByRole("region", { name: "Storefront mega menu" }).waitFor();
const megaMenuVisible = await page.getByRole("region", { name: "Storefront mega menu" }).isVisible();
await page.getByRole("button", { name: "Search catalogue" }).click();
const searchVisible = await page.getByRole("searchbox").isVisible();

await browser.close();
console.log(JSON.stringify({
  desktop: { ...desktop, imageCount: desktop.images.length, failedImages: desktop.images.filter((image) => !image.ok), linkCount: desktop.links.length },
  mobile,
  accessibility: {
    desktopViolations: desktopA11y.violations.map(({ id, impact, description }) => ({ id, impact, description })),
    mobileViolations: mobileA11y.violations.map(({ id, impact, description }) => ({ id, impact, description })),
  },
  mobileMenuRoute,
  megaMenuVisible,
  searchVisible,
  errors,
  resourceFailures: [...new Set(resourceFailures)],
}));
