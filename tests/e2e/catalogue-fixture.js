const items = [
  { id: "fixture-1", slug: "studio-runner", title: "Studio Runner", image_path: "/demo-assets/sneakers-pink.svg" },
  { id: "fixture-2", slug: "track-runner", title: "Track Runner", image_path: "/demo-assets/sneakers-sky.svg" },
].map((item) => ({
  ...item, brand_name: "SEEKIN", brand_slug: "seekin", department: "men", product_type_slug: "sneakers",
  product_type_name: "Sneakers", subtitle: "Demonstration footwear", is_demo_data: true,
  min_price_paise: 299900, max_price_paise: 329900, max_mrp_paise: 329900, total_available_qty: 30,
}));

function variants(product) {
  return ["Pink", "Blue"].flatMap((colour, colourIndex) => ["UK 8", "UK 9"].map((size, sizeIndex) => ({
    id: `${product.id}-${colourIndex}-${sizeIndex}`,
    sku: `LOCAL-${colourIndex}-${sizeIndex}`,
    size_label: size, size_system: "UK",
    color_name: colour, color_hex: colourIndex ? "#397dd1" : "#de4381",
    mrp_paise: 329900, selling_price_paise: colourIndex ? 329900 : 299900,
    available_qty: sizeIndex ? 0 : 30,
  })));
}

export async function installCatalogueFixture(page, identity, state = {}) {
  const user = {
    id: "c17ff9a4-3f1e-4e2d-9670-e349f75170c0", aud: "authenticated",
    role: "authenticated", app_metadata: {}, user_metadata: {}, factors: [],
  };
  if (identity) {
    const expiry = Math.floor(Date.now() / 1000) + 3600;
    const encode = (value) => Buffer.from(JSON.stringify(value)).toString("base64url");
    const token = `${encode({ alg: "HS256", typ: "JWT" })}.${encode({
      sub: user.id, exp: expiry, aal: identity.aal, role: "authenticated",
    })}.fixture`;
    await page.addInitScript((session) => {
      localStorage.setItem("sb-seekin-test-auth-token", JSON.stringify(session));
    }, { access_token: token, refresh_token: "fixture-refresh", expires_at: expiry, expires_in: 3600, token_type: "bearer", user });
  }
  await page.route("https://seekin-test.invalid/**", async (route) => {
    const request = route.request();
    const rpc = new URL(request.url()).pathname.split("/").at(-1);
    const body = request.postDataJSON() || {};
    let result;
    switch (rpc) {
      case "user":
        result = user;
        break;
      case "admin_get_my_access":
        result = { profile: { id: user.id, is_active: true }, roles: [identity.role],
          permissions: identity.permissions || [], aal: identity.aal,
          staff_profile: identity.status ? { status: identity.status } : null,
          staff_active: identity.status === "active" };
        break;
      case "storefront_sync_cart":
      case "storefront_sync_wishlist":
        result = { items: [] };
        break;
      case "orders": {
        const order = { id: "local-order", order_number: "SKN-FIXTURE-01", order_status: "delivered",
          payment_status: "paid", fulfilment_status: "fulfilled", created_at: "2026-12-01T12:00:00Z",
          subtotal_paise: 299900, total_paise: 299900 };
        const orders = state.order ? [state.order, order] : [order];
        result = request.headers().accept?.includes("vnd.pgrst.object") ? order : orders;
        break;
      }
      case "order_items":
        result = state.orderItems || [];
        break;
      case "order_addresses":
      case "payment_records":
      case "manual_payment_submissions":
      case "order_status_history":
      case "shipments":
      case "invoices":
      case "returns":
      case "refunds":
      case "settings":
      case "notifications":
      case "expenses":
      case "inventory_balances":
      case "customers":
      case "stock_locations":
      case "variants":
      case "reconciliation_records":
        result = [];
        break;
      case "storefront_create_support_ticket":
        result = { ticket_ref: "TKT-FIXTURE" };
        break;
      case "storefront_request_return":
        state.returnRequest = body.p_items;
        result = "fixture-return-id";
        break;
      case "storefront_get_home_payload":
        result = { new_arrivals: items, bestsellers: [], shipping_summary: { is_configured: true, free_threshold_paise: 599900 } };
        break;
      case "storefront_browse_products": {
        const params = body.p_params || {};
        const query = params.q?.toLowerCase() || "";
        const filtered = items.filter((item) => item.title.toLowerCase().includes(query) &&
          (!params.brand || item.brand_slug === params.brand) &&
          variants(item).some((variant) => (!params.size || variant.size_label === params.size) &&
            (!params.color || variant.color_name === params.color) && (!params.in_stock || variant.available_qty > 0)));
        result = { items: filtered, total_count: filtered.length, facets: {
          sizes: ["UK 8", "UK 9"], colors: [{ name: "Pink", hex: "#de4381" }, { name: "Blue", hex: "#397dd1" }],
          brands: [{ name: "SEEKIN", slug: "seekin" }],
        } };
        break;
      }
      case "storefront_get_product_detail": {
        if (body.p_slug === "seekin-apex-runner-demo") {
          result = {
            product: {
              id: "fixture-apex",
              slug: "seekin-apex-runner-demo",
              title: "SEEKIN Apex Runner (DEMO)",
              subtitle: "Original studio runner demonstration",
              brand_name: "SEEKIN",
              brand_slug: "seekin",
              department: "men",
              product_type_name: "Sneakers",
              product_type_slug: "sneakers",
              requires_shoe_size: true,
              is_demo_data: true,
              size_chart: { name: "Size guide", rows: [{ size: "UK 8", cm: 26 }] },
            },
            media: [],
            variants: [
              { id: "apex-uk8", sku: "APEX-OBS-8", size_label: "UK 8", size_system: "UK", color_name: "Obsidian", color_hex: "#161616", mrp_paise: 499900, selling_price_paise: 399900, available_qty: 12 },
            ],
            wholesale_tiers: [],
          };
          break;
        }
        const product = items.find((item) => item.slug === body.p_slug);
        result = product ? {
          product: { ...product, requires_shoe_size: true, size_chart: { name: "Size guide", rows: [{ size: "UK 8", cm: 26 }] } },
          media: [
            { id: "pink-view", storage_path: "/demo-assets/sneakers-pink.svg", media_type: "image", variant_id: `${product.id}-0-0`, alt_text: "Pink demonstration sneaker" },
            { id: "blue-view", storage_path: "/demo-assets/sneakers-sky.svg", media_type: "image", variant_id: `${product.id}-1-0`, alt_text: "Blue demonstration sneaker" },
            ...Array.from({ length: 12 }, (_, idx) => ({
              id: `spin-${product.id}-${idx}`,
              storage_path: idx % 2 === 0 ? "/demo-assets/sneakers-pink.svg" : "/demo-assets/sneakers-sky.svg",
              media_type: "spin_360",
              variant_id: null,
              sort_order: idx,
              alt_text: `${product.title} 360 frame ${idx + 1}`,
            })),
          ],
          variants: variants(product),
          wholesale_tiers: [{ id: "fixture-tier", min_qty: 20, unit_price_paise: 249900 }],
        } : null;
        break;
      }
      case "storefront_resolve_variants":
        result = items.flatMap((product) => variants(product).map((variant) => ({
          ...variant, variant_id: variant.id, product_id: product.id, product_title: product.title,
          product_slug: product.slug, image_path: product.image_path, is_available: variant.available_qty > 0,
        }))).filter((variant) => body.p_variant_ids.includes(variant.variant_id));
        break;
      case "storefront_check_pincode": {
        const mumbai = body.p_pincode === "400001";
        result = { valid: true, serviceable: true, cod_available: !mumbai, pincode: body.p_pincode,
          city: mumbai ? "Mumbai" : "Bengaluru", state: mumbai ? "Maharashtra" : "Karnataka", eta_min_days: 3, eta_max_days: 7 };
        break;
      }
      case "storefront_quote_checkout": {
        const requestQuote = body.p_payload;
        const mumbai = requestQuote.pincode === "400001";
        const wholesale = requestQuote.checkout_mode === "wholesale";
        const subtotal = requestQuote.items.reduce((sum, item) => sum + item.qty * (wholesale ? 249900 : 299900), 0);
        if (requestQuote.coupon_code && requestQuote.coupon_code !== "LOCAL10") {
          await route.fulfill({ status: 400, json: { message: "Invalid or expired coupon" } });
          return;
        }
        const discount = requestQuote.coupon_code ? Math.floor(subtotal / 10) : 0;
        result = { ready: true, currency: "INR", subtotal_paise: subtotal, total_paise: subtotal + 4900 - discount,
          coupon_code: requestQuote.coupon_code, discount_paise: discount,
          shipping_paise: 4900, shipping_type: "fixed", is_gst_registered: false, cod_available: !mumbai,
          manual_upi_enabled: true, eta_min_days: 3, eta_max_days: 7,
          place_of_supply_city: mumbai ? "Mumbai" : "Bengaluru", place_of_supply_state: mumbai ? "Maharashtra" : "Karnataka" };
        break;
      }
      case "storefront_place_order":
        state.order = { id: "fixture-checkout", order_number: "SKN-FIXTURE-02", order_status: "confirmed",
          payment_status: "cod_pending", channel: "website", place_of_supply_state: "Karnataka",
          total_paise: 274810, is_demo_order: true, created_at: "2026-12-07T08:00:00Z" };
        result = { order_number: "SKN-FIXTURE-02", order_id: "fixture-checkout" };
        break;
      case "admin_transition_order":
        if (identity?.role !== "owner" || identity?.aal !== "aal2" || state.order?.id !== body.p_order_id) {
          await route.fulfill({ status: 403, json: { message: "Fixture access denied" } });
          return;
        }
        state.order.order_status = body.p_new_order_status;
        result = null;
        break;
      case "storefront_get_public_offers":
        result = [];
        break;
      default:
        await route.fulfill({ status: 501, json: { message: "Unexpected fixture request" } });
        return;
    }
    await route.fulfill({ json: result ?? null });
  });
}
