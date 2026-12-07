import { expect, test } from "@playwright/test";
import { installCatalogueFixture } from "./catalogue-fixture.js";

test.skip(process.env.SEEKIN_E2E_FIXTURES !== "1", "Runs against isolated account fixtures");

test("signed-in customer reaches support from an order without sending an untrusted order ID", async ({ page }) => {
  await installCatalogueFixture(page, { role: "customer", aal: "aal1" });
  await page.goto("/account/orders/local-order");
  await page.getByRole("link", { name: "Get help with this order" }).click();
  await expect(page.getByLabel("Subject")).toHaveValue("Help with order SKN-FIXTURE-01");
  await page.getByLabel("How can we help?").fill("Fixture support request.");
  const request = page.waitForRequest((item) => item.url().endsWith("/storefront_create_support_ticket"));
  await page.getByRole("button", { name: "Submit Support Request" }).click();
  expect((await request).postDataJSON().p_payload).not.toHaveProperty("order_id");
  await expect(page.getByText("TKT-FIXTURE")).toBeVisible();
});

test("customer return request includes only chosen order items and reorder checks live variant stock", async ({ page }) => {
  const state = {
    orderItems: [{
      id: "fixture-order-item", order_id: "local-order", variant_id: "fixture-1-0-0",
      product_title_snapshot: "Studio Runner", variant_label_snapshot: "Pink / UK 8",
      qty: 2, line_total_paise: 599800,
    }],
  };
  await installCatalogueFixture(page, { role: "customer", aal: "aal1" }, state);
  await page.goto("/account/orders/local-order");

  await page.getByRole("button", { name: "Reorder" }).click();
  await expect(page.getByRole("status")).toContainText("Added 1 available item");

  await page.getByLabel("Include Studio Runner (Pink / UK 8)").check();
  await page.getByLabel("Return quantity for Studio Runner").fill("2");
  await page.getByLabel("Request Type").selectOption("size_exchange");
  await page.getByLabel("Reason (unused with original tags)").fill("The size does not fit.");
  await page.getByRole("button", { name: "Submit Return Request" }).click();
  await expect.poll(() => state.returnRequest).toEqual([{ order_item_id: "fixture-order-item", qty: 2 }]);
});

test("MFA-verified staff without order permission cannot load the order page", async ({ page }) => {
  await installCatalogueFixture(page, { role: "staff_inventory", aal: "aal2", status: "active", permissions: ["inventory:read"] });
  const orderReads = [];
  page.on("request", (request) => {
    if (request.url().endsWith("/staff_list_orders")) orderReads.push(request);
  });
  await page.goto("/staff/orders");
  await expect(page).toHaveURL(/\/staff\/access-denied$/);
  expect(orderReads).toHaveLength(0);
  await page.goto("/admin/orders");
  await expect(page.getByRole("heading", { name: "Admin module unavailable" })).toBeVisible();
});

test("owner dashboard exposes the existing inventory and order queues", async ({ page }) => {
  await installCatalogueFixture(page, { role: "owner", aal: "aal2", status: "active" });
  await page.goto("/admin");
  await expect(page.getByRole("heading", { name: "Executive Overview & Reconciled Reports" })).toBeVisible();
  await expect(page.getByRole("link", { name: "Review inventory" })).toHaveAttribute("href", "/admin/inventory");
  await expect(page.getByRole("link", { name: "Review orders" })).toHaveAttribute("href", "/admin/orders");
});
