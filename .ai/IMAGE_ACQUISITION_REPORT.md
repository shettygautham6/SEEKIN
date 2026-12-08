# SNEAKIN — Genuine Branded Product Photograph Acquisition Report

> **Post-Report Update (2026-12-09 IST):** Both `CC0 1.0` branded photographs (`demo-seed-p-036` adidas Samba OG `B75806` -> `1200×729` WebP; `demo-seed-p-048` New Balance 574 Core `ML574EVG` -> `1200×699` WebP) are optimized into `public/product-media/products/`, wired in [`src/lib/localProductMedia.js`](../src/lib/localProductMedia.js) (`genuine_licensed`), and packaged in [`cc0_and_seekin_media_upgrade.sql`](../cc0_and_seekin_media_upgrade.sql) (`4.3.2`). Across two SEEKIN studio batches, **`21` new fictional SEEKIN `ai_demonstration` primary WebPs** (`1200×1200`: `13` initial + `8` for `demo-seed-p-011`–`018` in [`seekin_series_11_18_media_upgrade.sql`](../seekin_series_11_18_media_upgrade.sql) `4.3.3`) were added before hitting `gemini-3.1-flash-image`'s `40h30m37s` rolling quota cap, bringing `product-media/products/` to `34` files and `public/product-media/products/` to `100` files (including `66` 3D-Lab WebPs). Code & storefront checks pass cleanly (`lint` `0`, `vitest` `57/57`, `vite build`, Playwright `40/40`).

**Date:** 2026-12-08 (Asia/Kolkata)  
**Target Directory:** `C:\ecommerce\product-media\products`  
**Restrictions Enforced:** Zero source code (`src/`) modifications, zero Supabase modifications, zero deletions of existing photographs, zero anti-bot bypasses, and zero unauthorized commercial downloads from copyright-restricted retail pages.

---

## 1. Summary Counts (Verified on Disk & Manifests)

| Metric | Count | Details |
|---|---:|---|
| **Total products inspected** | **174** | `102` in `product-media/image-manifest.csv` (`71` branded + `31` SEEKIN) + `72` in `product-media/category-expansion-manifest.csv` (`68` branded + `4` SEEKIN); excludes the separate 3D Lab folder in `public/product-media/products/seekin-3d-studio-demo/`. |
| **Total third-party branded products inspected** | **139** | `71` in `image-manifest.csv` (`67` verified models + `4` flagged category mismatches) + `68` in `category-expansion-manifest.csv`. |
| **New genuine branded photographs downloaded** | **2** | Verified `CC0 1.0` Public Domain high-resolution JPEGs (`>= 3,136 px` wide), physically opened & inspected. |
| **Total physical files in `product-media/products/`** | **13** | `11` pre-existing SEEKIN demo WebPs + `2` newly acquired CC0 branded JPEGs across `102` on-disk folders. |
| **Products with complete galleries (`6/6`)** | **1** | `seekin-apex-runner-demo` (`6` WebP angles; pre-existing SEEKIN AI demo). *(Branded complete `6/6` galleries: `0`.)* |
| **Products with incomplete galleries (`1/6`)** | **7** | **Branded (`2`):** `demo-seed-p-036` (`1`), `demo-seed-p-048` (`1`). **SEEKIN (`5`):** `demo-seed-p-001`, `002`, `003`, `004`, `009` (`1` each). |
| **Products with no photographs (`0/6`)** | **166** | `94` empty directories in `product-media/products/` + `72` expansion items without directories/images yet. |

---

## 2. Downloaded Genuine Branded Photographs & Permissions

1. **`demo-seed-p-036` — `adidas Samba OG` (`B75806`)** *(First test download verified end-to-end)*
   - **Local Path:** `C:\ecommerce\product-media\products\demo-seed-p-036\01-side.jpg`
   - **File Size & Dimensions:** `1,642,474` bytes | `4,000 × 2,431` px (`image/jpeg`, opened & visually verified clean/unworn)
   - **Source Page:** https://commons.wikimedia.org/wiki/File:Adidas_Samba_OG.jpg
   - **Direct File URL:** https://upload.wikimedia.org/wikipedia/commons/f/fa/Adidas_Samba_OG.jpg
   - **Reuse Permission:** **CC0 1.0 Universal (Public Domain Dedication)** — Author: `LeDroider` (commercial use permitted without attribution or restrictions).
   - **Colourway Note:** Photograph matches official style code `B75806` (`Cloud White / Core Black / Gum`); update `demo_seed`'s synthetic colour label (`Sky Pulse`) in Admin/SQL before publishing to the live storefront.

2. **`demo-seed-p-048` — `New Balance 574 Core` (`ML574EVG`)**
   - **Local Path:** `C:\ecommerce\product-media\products\demo-seed-p-048\01-side.jpg`
   - **File Size & Dimensions:** `2,070,797` bytes | `3,136 × 1,826` px (`image/jpeg`, opened & visually verified clean/unworn)
   - **Source Page:** https://commons.wikimedia.org/wiki/File:New_Balance_574.jpg
   - **Direct File URL:** https://upload.wikimedia.org/wikipedia/commons/2/22/New_Balance_574.jpg
   - **Reuse Permission:** **CC0 1.0 Universal (Public Domain Dedication)** — Author: `LeDroider`.
   - **Colourway Note:** Photograph matches official style code `ML574EVG` (`Grey / White`); update `demo_seed`'s synthetic colour label (`Ultraviolet`) before attaching in Admin/SQL.

---

## 3. Inspected Sources Rejected or Blocked

| Source / Candidate | Product / Brand Affected | Reason Rejected / Blocker |
|---|---|---|
| `https://www.adidas.co.in/samba-og-shoes/B75806.html` | Adidas catalogue | **HTTP 403 Forbidden** (anti-bot security block; no bypass attempted) + proprietary commercial terms prohibit unauthorized scraping/reuse. |
| `https://www.nike.com/nl/en/t/air-force-1-07-mens-shoes-n8juM1H2/CW2288-001` | Nike catalogue (`CW2288-001`, etc.) | Loaded HTTP 200, **but Terms of Use explicitly restrict photos to personal, non-commercial use only** and prohibit commercial reuse without written authorization. |
| Manufacturer retail pages (`puma.com`, `newbalance.com`, `asics.co.in`, `reebok.in`, `vans.com`, `converse.com`, `skechers.in`, `wearcomet.com`, `gullylabs.com`, etc.) | All 139 branded SKUs (`65` remaining `image-manifest` + `68` `category-expansion`) | Proprietary copyright; no commercial reuse license without written brand/distributor authorization or authorized B2B DAM portal access. |
| Wikimedia `File:Vans_Authentic_schwarz.jpg` (`5184×3456`, `CC BY-SA 4.0`) | `demo-seed-p-044` (Vans Authentic `VN000Z4PBLK`) | Visually inspected: **rejected** (outdoor concrete paving + visible scuffs/wear on toe bumper & laces). |
| Wikimedia `File:Vans_Old_School.jpg` (`583×583`, `CC BY-SA 4.0`) | `demo-seed-p-035` / `053` (Vans Old Skool) | **Rejected**: resolution `583 × 583` is below the `1000 × 1000` requirement. |
| Wikimedia `File:Nike_air_Force_1_white_on_white.jpg`, `File:Nike_Air_Force_1_Low_Flax_2019.jpg`, `File:Nike_Dunk_Low.jpg` | `demo-seed-p-049`, `022`, `031` | **Rejected**: outdoor court/clutter, worn scuffs, shoebox tissue clutter, and colourway mismatches (`CW2288-001` Black vs White/Flax; `DD1391-100/102` vs Grey Fog). |
| Wikimedia `File:Adidas_Gazelle.jpg`, `File:Adidas_Campus_00s.jpg`, `File:Puma_Suede.jpg`, `File:Reebok_Royal_Glide_Ripple_Clip_shoe.jpg`, `File:Asics_Gel-1130.jpg` | `demo-seed-p-027`, `045`, `054`, `023`, `024`, etc. | **Rejected**: hangtag/case glare & wrong colourway (Gazelle yellow vs `IH9648`/`IH9647`), indoor cinderblock clutter & wrong colourway (Campus brown vs `HQ8708`), model mismatch (`Suede Classic` vs `Suede XL`, `Royal Glide` vs `Club C`, `Gel-1130` not matching expansion kids/socks/bags). |
| `demo-seed-p-073`, `074`, `082`, `083` (`Comet` / `Gully Labs` T-Shirts) | `4` `image-manifest` rows | Flagged `flagged_category_mismatch` (footwear brands paired with synthetic T-shirt rows). |

---

## 4. Remaining Blockers
1. **Commercial Brand Licensing (`137` remaining branded SKUs + secondary angles for `036`/`048`):** Official Nike, Adidas, Puma, ASICS, New Balance, Reebok, Vans, Converse, Skechers, Comet, Gully Labs, HRX, Campus, Asian, Sparx, and Red Tape B2B/DAM partner image licenses are required before acquiring full `6/6` studio sets for genuine branded listings.
2. **Wikimedia Commons `429` for CLI Scripts:** Direct non-browser downloads from `upload.wikimedia.org` returned HTTP `429` (`cp5028`), whereas browser downloads succeeded cleanly for permitted `CC0` assets.
3. **SEEKIN Fictional Demo Assets (`30` remaining SEEKIN SKUs):** `seekin` items await image-generation quota reset (`gemini-3.1-flash-image` `HTTP 429`) to complete their remaining `175` queued studio slots in `product-media/ai-photo-prompts.md`.
