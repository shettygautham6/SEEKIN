# SNEAKIN Product Asset Sources and Rights Log

**Updated:** 2026-12-08 (Asia/Kolkata)  
**Scope:** Exact-product identification and image clearance for the academic B2C prototype.

## CC0 1.0 Branded Acquisitions & SEEKIN Studio Media — 2026-12-08 (IST)

- **Verified `CC0 1.0` Public Domain Acquisitions (`2` Branded SKUs):**
  - `demo-seed-p-036` — `adidas Samba OG` (`B75806`, `Cloud White / Core Black / Gum`): Wikimedia Commons [`File:Adidas_Samba_OG.jpg`](https://commons.wikimedia.org/wiki/File:Adidas_Samba_OG.jpg) (`CC0 1.0 Universal`, author `LeDroider`; raw `4,000×2,431` JPEG in `product-media/products/demo-seed-p-036/01-side.jpg`, web derivative `1,200×729` WebP in `public/product-media/products/demo-seed-p-036/01-side.webp`).
  - `demo-seed-p-048` — `New Balance 574 Core` (`ML574EVG`, `Grey / White`): Wikimedia Commons [`File:New_Balance_574.jpg`](https://commons.wikimedia.org/wiki/File:New_Balance_574.jpg) (`CC0 1.0 Universal`, author `LeDroider`; raw `3,136×1,826` JPEG in `product-media/products/demo-seed-p-048/01-side.jpg`, web derivative `1,200×699` WebP in `public/product-media/products/demo-seed-p-048/01-side.webp`).
- **SEEKIN Fictional Store-Brand AI Studio Photos (`13` New Primary WebPs):** Generated `1,200×1,200` `ai_demonstration` studio assets for `demo-seed-p-005`, `006`, `007`, `008`, `010`, `079`, `088`, `097`, `seekin-pro-laces-demo`, `care-seekin-essential-cleaning-kit`, `care-seekin-magnetic-shoe-storage-box`, `kids-tee-seekin-kinetic-oversized`, and `men-tee-seekin-oversized-tech-mesh`. Zero third-party trademarks or AI-fabricated branded shoes were created.
- **SQL Migration:** Wired locally via `src/lib/localProductMedia.js` and packaged cleanly for manual Supabase SQL Editor execution in `cc0_and_seekin_media_upgrade.sql` (`4.3.2-cc0-and-seekin-media`). Remaining `137` branded SKUs (`16` guide records + catalogue items without CC0/authorized photos) remain `blocked_license` until distributor/brand assets are uploaded in `/admin/catalogue`.

## Current verified state

- The visible storefront catalogue is read from Supabase RPCs (`storefront_get_home_payload`, `storefront_browse_products`, and `storefront_get_product_detail`) through `src/services/storefrontApi.js`. On the locally running site, the homepage currently renders synthetic rows such as `SEEKIN Apex Runner (DEMO)` and `Apex Sneakers Series 34 (DEMO)` with SVG illustrations from `/demo-assets/`.
- The 16 records below are factual manufacturer/product references shown at `/sneaker-guide`; they are **not** the live purchasable catalogue. No live catalogue records or Storage objects were changed for this work.
- The repo contains no genuine sneaker photography for these references. `/ref/Dynamic Sneaker Logo Banner.png` is a brand reference only. `public/demo-assets/*.svg` is synthetic demonstration art and must never be assigned to a real branded style.
- Official and retailer product pages contain photographs, but a public product page is not a reuse licence. No written authorization or permissive licence was found for those images. None were downloaded, hotlinked, modified, or added to the application.
- Exact style-code image searches in Wikimedia Commons did not return a verified match. Search results from retail, resale and comparison sites were not adopted because their permissions were not established.
- **Authorized exact-product photo coverage: 0/16.** Product identity links are useful for verification only. There are no local image paths for these records.

## Verified product references and photo status

| Brand | Model | Manufacturer style code | Colourway | Product reference | Asset / licence status | Local path |
|---|---|---|---|---|---|---|
| Nike | Air Force 1 '07 | CW2288-111 | White / White | [Nike AU](https://www.nike.com/au/t/nike-air-force-1-07-mens-shoes-cvS6DOBf/CW2288-111) | Exact identity page; image reuse permission not documented | None |
| Nike | Air Force 1 '07 | CW2288-001 | Black / Black | [Nike NL](https://www.nike.com/nl/en/t/air-force-1-07-mens-shoes-n8juM1H2/CW2288-001) | Exact identity page; image reuse permission not documented | None |
| Nike | Dunk Low Retro | DD1391-100 | White / White / Black | [Nike UK](https://www.nike.com/gb/t/dunk-low-retro-mens-shoe-2KiB7FF2/DD1391-100) | Exact identity reference; page could not be opened in this verification tool; image reuse permission not documented | None |
| Nike | Dunk Low Retro | DD1391-102 | White / White / University Blue | [Nike](https://www.nike.com/t/dunk-low-retro-se-mens-shoes-5FQWGR/DD1391-102) | Exact model/style and colour identified on linked page; image reuse permission not documented | None |
| Nike | P-6000 | CD6404-031 | Atmosphere Grey / Pencil Point / Vast Grey / Black | [Nike LU](https://www.nike.com/lu/en/t/p-6000-shoes-V04wEyXX/CD6404-031) | Exact model, style and colour identified on linked page; image reuse permission not documented | None |
| adidas | Samba OG | JI2044 | Cloud White / Crystal White / Green | [adidas India](https://www.adidas.co.in/samba-og-shoes/JI2044.html) | Exact identity reference; image reuse permission not documented | None |
| adidas | Samba OG | B75806 | Cloud White / Core Black / Clear Granite | [adidas India](https://www.adidas.co.in/samba-og-shoes/B75806.html) | Exact model/style and colour identified on linked page; image reuse permission not documented | None |
| adidas | Gazelle | BB5476 | Core Black / White / Gold Metallic | [adidas India](https://www.adidas.co.in/gazelle-shoes/BB5476.html) | Exact model/style reference; audience and exact colour need recheck against a current manufacturer listing; image reuse permission not documented | None |
| adidas | Campus 00s | HQ8708 | Core Black / Cloud White / Off White | [adidas India](https://www.adidas.co.in/campus-00s-shoes/HQ8708.html) | Exact model/style and colour identified on linked page; image reuse permission not documented | None |
| PUMA | Palermo | 396463_42 | Vine / PUMA White / PUMA Gold | [PUMA India](https://in.puma.com/in/en/pd/palermo-unisex-sneakers/396463) | Linked page identifies Palermo family; suffix/colour mapping should be confirmed from a current PUMA variant page; image reuse permission not documented | None |
| ASICS | GEL-1130 | 1201A995.200 | Birch / Dark Taupe | [ASICS India](https://www.asics.co.in/1201a995-200-gel-1130.html) | Official linked page identifies men's GEL-1130; image reuse permission not documented | None |
| New Balance | 574 Core | ML574EVG | Grey / White | [New Balance US](https://www.newbalance.com/pd/574-core/ML574EVG-4E-09.html) | Exact style reference; page/region details and colour should be rechecked before listing; image reuse permission not documented | None |
| New Balance | 530 | MR530SG | White / Natural Indigo | [New Balance US](https://www.newbalance.com/pd/530/MR530SG-D-05.html) | Exact model/style and colour identified on linked page; image reuse permission not documented | None |
| New Balance | 550 | BB550WT1 | White / Green | [New Balance UK](https://www.newbalance.co.uk/pd/bb550/BB550WT1-D-13.html) | Exact style reference; page/region details and colour should be rechecked before listing; image reuse permission not documented | None |
| Reebok | Club C 85 | AR0456 | White | [ABFRL / Reebok India listing](https://reebok.abfrl.in/p/mens-reebok-classics-club-c-85-shoes-767035.html) | Retailer listing, not a manufacturer-hosted asset licence; image reuse permission not documented | None |
| Converse | Chuck Taylor All Star Canvas High Top | M9160 | Black | [Converse](https://www.converse.com/shop/p/chuck-taylor-all-star-canvas-unisex-high-top-shoe/M9160.html) | Exact identity reference; image reuse permission not documented | None |

Descriptions and audiences shown in the guide are conservative paraphrases of linked product references. Where an official page does not clearly state audience/material or a legacy page is unavailable, the guide avoids presenting the field as confirmed. Do not infer current price, discount, UK sizes, stock, delivery or retailer authorization from manufacturer pages.

## Approved-asset intake checklist

For each incoming image, record an exact style-code and colourway match, a supplier/owner authorization reference or licence URL, the original source, the local/Supabase path, a specific alt description/view, and image dimensions. Check the photo against the cited style and colour before adding it to a product variant. Keep the original; use optimized responsive derivatives only after permitted processing is confirmed. Do not use generated branded images, generic illustrations, unofficial hotlinks, watermarked images, or assets whose rights cannot be established.

## Promotional campaign artwork (not product media)

The local files `public/promo/hero-campaign-desktop.jpg`, `hero-campaign-mobile.jpg`, `promo-running-track.jpg`, and `promo-court-cream.jpg` are generic campaign visuals used only in homepage editorial banners. Their visible subjects are unbranded concepts; they must not be attached to branded product records or used to imply exact SKU photography. Existing progress notes describe these as project-generated promotional artwork. The original prompt/source metadata is not separately archived, so treat them as promotional-only and keep exact-product rights status separate. No extra campaign image was added in this checkpoint because the existing set already covers desktop, mobile, running and court concepts.

The Admin Catalogue media manager now stages multiple photos for local preview, validates extension/MIME/size, supports variant association and alt text, and requires an asset-source note plus explicit usage-rights confirmation before upload. Source note and confirmation are recorded in `product_media.metadata_json`. Supabase RLS/Storage policies remain authoritative. This front-end confirmation is an operational record, not independent proof of a licence.

## Blocker and next action

- **Immersive 3D Technical Demo Assets (`2026-12-07`):**
  - Integrated Shopify `MaterialsVariantsShoe` from Khronos Group `glTF-Sample-Assets` (**Creative Commons Attribution 4.0 International — CC-BY 4.0**, © 2021 Shopify; `https://github.com/KhronosGroup/glTF-Sample-Assets/tree/main/Models/MaterialsVariantsShoe`) optimized cleanly with `@gltf-transform/cli` (Draco + `1024×1024` WebP, `7.83 MB` -> `485.15 KB`) into [`public/models/seekin-studio-sneaker-demo.glb`](../public/models/seekin-studio-sneaker-demo.glb), plus `66` derivative studio WebPs (`18` 6-angle gallery + `24f` Midnight / `12f` Street / `12f` Beach 360° frames = `815.5 KB`). Used strictly on Homepage 3D Hero Demo and `/product/seekin-3d-studio-demo` with visible CC-BY 4.0 attribution; never assigned to third-party branded products.
- **Hybrid Product Photography Update (`2026-12-07`):**
  - Completed Phase 1 model verification & category audit across all `71` third-party branded products (`67` mapped to verified manufacturer families/style codes under `blocked_license`; `4` flagged `flagged_category_mismatch` — see [BRANDED_MODEL_IDENTIFICATION.md](BRANDED_MODEL_IDENTIFICATION.md)).
  - Generated and converted **`11` `1200×1200` studio WebP** AI Demonstration images (`seekin-apex-runner-demo` complete `6/6` gallery + `01-side.webp` for `demo-seed-p-001`..`004`, `demo-seed-p-009`) under `public/product-media/` and `product-media/`. Remaining `175` SEEKIN AI slots are queued in `product-media/ai-photo-prompts.md` (`queued_quota_exhausted` after `gemini-3.1-flash-image` `HTTP 429` ~2h20m reset).
  - Run [hybrid_product_photography_upgrade.sql](../hybrid_product_photography_upgrade.sql) in Supabase SQL Editor and upload assets to the `product-media` bucket when ready, after securing brand/supplier licenses for third-party branded SKUs.
