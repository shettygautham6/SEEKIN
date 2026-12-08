# SNEAKIN — Immersive 3D Web Implementation Architecture

**Last Updated:** 2026-12-07T22:25:00+05:30 (Asia/Kolkata)  
**Skill Applied:** [`.agents/skills/3d-web-experience/SKILL.md`](../.agents/skills/3d-web-experience/SKILL.md) (incl. `stack-selection.md`, `model-pipeline.md`, `performance.md`, `validation-checks.md`; audited & verified read-only `scripts/verify.sh`)

---

## 1. Technologies Selected & Rationale

| Layer | Technology Choice | Rationale (Aligned with Phase 2 & `3d-web-experience`) |
|---|---|---|
| **3D Rendering Engine** | `@google/model-viewer` (`^4.4.0`, built on `three`) | Already in `package.json`; supports `.glb`/`.gltf`, `KHR_draco_mesh_compression`, `EXT_texture_webp`, `KHR_materials_variants`, studio lighting (`tone-mapping="neutral"`, `shadow-intensity="0.85"`), `slot="hotspot-*"`, touch/pinch gestures, fullscreen, and lazy dynamic import — avoiding duplicate Three.js + React Three Fiber (`@react-three/fiber` / `@react-three/drei`) engines or React 19 peer dependency bloat. |
| **Compression & Asset Pipeline** | `@gltf-transform/cli` (`optimize --compress draco --texture-compress webp --texture-size 1024`) | Reduced Khronos/Shopify `MaterialsVariantsShoe.glb` from `7.83 MB` (`5 × 2048×2048` JPEGs, `68,100` render verts) down to **`485.15 KB`** (`60,924` render verts, `5 × 1024×1024` WebPs, preserving `KHR_materials_variants` `midnight`/`beach`/`street`). |
| **Offline Draco Decoding** | Local `/draco/` (`draco_decoder.js`, `draco_decoder.wasm`, `draco_wasm_wrapper.js`) | Served from `public/draco/` via `window.ModelViewerElement.dracoDecoderLocation = "/draco/"`, removing external `gstatic.com` runtime failure risk. |
| **Photographic 360° Engine** | Custom [`Photographic360Viewer.jsx`](../src/components/storefront/Photographic360Viewer.jsx) | Explicitly validates `12`, `24`, and `36`-frame ordered colourway sequences via `classify360Sequence`, supports frame preloading with progress bar, pointer/touch drag, keyboard (`ArrowLeft`/`ArrowRight`/`Home`/`End`), zoom `1x`/`1.75x`, fullscreen, and offscreen/reduced-motion pause without ever mislabelling 6 gallery photos as a full 360° spin. |

---

## 2. Implemented Files & Components

### New Files
- [`src/lib/web3d.js`](../src/lib/web3d.js) — `detectWebGLSupport()`, `getDevice3DProfile()` (DPR & reduced-motion/saveData constraints), `classify360Sequence()` (`12`/`24`/`36`-frame classification), `parseCameraOrbit()` / `formatCameraOrbit()`, `CAMERA_ORBIT_PRESETS`, `loadModelViewerOnce()`, `STUDIO_DEMO_HOTSPOTS`.
- [`src/components/storefront/Hero3DShowcase.jsx`](../src/components/storefront/Hero3DShowcase.jsx) — Deferred lazy `<model-viewer>` hero stage with mouse-responsive parallax orbit (`mousemove` dampened), `Midnight`/`Beach`/`Street` finish switching, Pause/Resume rotation, `IntersectionObserver` offscreen pause, reduced-motion respect, and static `.webp` fallback on non-WebGL / `saveData` browsers.
- [`src/components/storefront/Photographic360Viewer.jsx`](../src/components/storefront/Photographic360Viewer.jsx) — Reusable `12`/`24`/`36`-frame ordered photographic rotation viewer with preloader progress bar, zoom, fullscreen, range slider, keyboard navigation, and auto-spin.
- [`seekin_3d_experience_upgrade.sql`](../seekin_3d_experience_upgrade.sql) — Non-destructive additive Supabase migration (`4.3.0-immersive-3d-viewer`) extending `product_media`, `storefront_get_product_detail`, and seeding `seekin-3d-studio-demo`.
- [`tests/unit/web3d.test.js`](../tests/unit/web3d.test.js) — Targeted unit tests for sequence tiers, orbit clamping, binary `.glb` header (`glTF`) & `.gltf` JSON validation, and local 3D showcase hydration.
- `public/models/seekin-studio-sneaker-demo.glb` (`485,148` bytes) + `public/draco/*` + `66` colourway-accurate studio WebP angles & 360° frames under `public/product-media/products/seekin-3d-studio-demo/{midnight,street,beach}/`.

### Modified Files
- [`src/features/storefront/home/HomePage.jsx`](../src/features/storefront/home/HomePage.jsx) — Upgraded Hero into responsive split showcase pairing H1, `"Shop Now"`, `"Explore Collection"`, and `"Inspect 3D Lab"` CTAs with lazy `Hero3DShowcase`.
- [`src/components/storefront/Product3DAnd360Viewer.jsx`](../src/components/storefront/Product3DAnd360Viewer.jsx) — Upgraded into full True 3D (`<model-viewer>`) + Photographic 360° wrapper with loading progress, Zoom In/Out, Reset Camera, scroll-safe lock/enable zoom toggle, Fullscreen, verified interactive 3D hotspots, colourway `KHR_materials_variants` sync, offscreen pause, WebGL fallback, and CC-BY 4.0 attribution.
- [`src/features/storefront/product/ProductDetailPage.jsx`](../src/features/storefront/product/ProductDetailPage.jsx) — Exposes all 3 distinct viewing modes (`Gallery`, `360° Interactive View`, `Interactive 3D View`) strictly when their matching colourway assets exist, syncing Photos, Sizes, Inventory, 360° Sequences, and 3D `material_variant_name` on every swatch click.
- [`src/lib/localProductMedia.js`](../src/lib/localProductMedia.js) — Hydrates `seekin-3d-studio-demo` studio WebPs (`18` gallery), `spin_360` (`24f` Midnight / `12f` Street / `12f` Beach), `model_3d` GLB variant configs, and `buildLocal3DShowcaseFallback()` before SQL execution.
- [`src/lib/productMedia.js`](../src/lib/productMedia.js) & [`src/services/adminApi.js`](../src/services/adminApi.js) — Added `validateUploadedAssetContents()` (`.glb` `glTF` magic-byte check & `.gltf` JSON schema check), `licensed_sample_demo` classification, and `computeExtendedMediaStats()`.
- [`src/features/admin/catalogue/CataloguePage.jsx`](../src/features/admin/catalogue/CataloguePage.jsx) — Extended Admin Media Manager for `.glb`/`.gltf` & ordered `12/24/36`-frame `spin_360` uploads, colour variant association across 3D/360°/photos, `viewer_enabled` toggle, `default_camera_orbit` presets, `auto_rotate` config, `material_variant_name`, attribution tracking, `.glb` replace, inline `Preview 3D` modal, and `3D GLB` / `360°` table badges.
- [`eslint.config.js`](../eslint.config.js), [`tests/e2e/catalogue-fixture.js`](../tests/e2e/catalogue-fixture.js), [`tests/e2e/extensions.spec.js`](../tests/e2e/extensions.spec.js) — Third-party `public/draco/**` lint exclusion + 3D Lab & WebGL fallback E2E regression tests.

---

## 3. Verified 3D Asset & Licence Inventory

| Asset | Source & Creator | Licence & Attribution | Formats & Optimisation | Association |
|---|---|---|---|---|
| `public/models/seekin-studio-sneaker-demo.glb` | [Khronos glTF-Sample-Assets (`MaterialsVariantsShoe`)](https://github.com/KhronosGroup/glTF-Sample-Assets/tree/main/Models/MaterialsVariantsShoe) — © 2021 Shopify | **CC-BY 4.0** (`© 2021 Shopify (Khronos glTF-Sample-Assets) — CC-BY 4.0 Technical Demo`) | `7.83 MB` -> **`485.15 KB`** (Draco mesh compression + `1024×1024` WebP textures, `60,924` verts, `KHR_materials_variants`: `midnight`, `beach`, `street`) | Homepage Hero Showcase & flagship PDP `seekin-3d-studio-demo` **only** (never attached to third-party Nike/Adidas/etc. products) |
| Studio WebP Gallery (`18`) & 360° Frames (`48`) | Rendered directly from verified `seekin-studio-sneaker-demo.glb` via headless Chromium WebGL + Pillow WebP | CC-BY 4.0 derivative of Shopify `MaterialsVariantsShoe` | `66` WebPs totaling `815.5 KB` (`~12 KB`/file) | Colourway-matched to `Midnight` (`6` gallery + `24` spin), `Street` (`6` gallery + `12` spin), `Beach` (`6` gallery + `12` spin) |

---

## 4. Performance Profile

- **Bundle Splitting (`pnpm build`):** Main `index` chunk stays lean (`230.96 kB` / `63.57 kB` gzip); `Hero3DShowcase` (`5.38 kB`), `Product3DAnd360Viewer` (`18.37 kB`), and `model-viewer` (`1,024.82 kB` / `290.40 kB` gzip) only download lazily when 3D initializes (`requestIdleCallback` on hero / mode click on PDP).
- **Card Grid Protection:** `ProductCard.jsx` renders 0 WebGL canvases (strictly static 2D images + CSS hover swap).
- **Offscreen & Low-Power Guards:** `IntersectionObserver` pauses auto-rotation offscreen; `prefers-reduced-motion` disables parallax and auto-spin; `saveData` keeps static campaign WebP hero without downloading GLB.
