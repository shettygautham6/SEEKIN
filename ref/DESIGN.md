# DESIGN.md — Kinetic Minimalism

Version 1.0 | Design blueprint | Premium footwear commerce

## Source and evidence conventions

Source: Nike Zoom Shoe Design.jpeg, 736 × 552 pixels. This is a static desktop product-detail concept, not a verified live website. Brand name, inventory and market are unconfirmed; premium sneakers are the working category. Do not reproduce Nike branding, proprietary imagery or product copy. Use original brand assets. [OBSERVED] means visible; [ESTIMATED] means approximate screenshot measurement or appearance; [SAMPLED] means a representative JPEG pixel, not an original CSS token; [INFERRED] means unverified behavior; [RECOMMENDED] means a proposed specification. All normative values below are recommendations unless explicitly labeled otherwise. CSS dimensions are design targets, not recovered source values.

## 1. Design philosophy and visual direction

[OBSERVED] A white floating panel on a grey canvas contains a three-region product detail layout: text left, oversized diagonal sneaker center, purchasing controls right. The logo is top left; search, bag and menu are top right. Related cards sit along the bottom, with social icons at left. The image is the dominant visual element. The surrounding canvas has large lavender-grey shapes and small pink dotted decorations. No announcement bar is visible.

[RECOMMENDED] Name the design language Kinetic Minimalism: athletic precision, editorial restraint, tactile product imagery and energetic accents. Prioritize product recognition, price, selection and purchase in that order. Keep approximately 80–90% of interface surfaces neutral; use accent colors for meaningful highlights, not every control. Avoid imitation of the reference logo, exact composition or marketing copy. Preserve the oversized product, asymmetric hierarchy and compact collection strip while improving readability. Build an original signature through feature hotspots and consistent product photography. Do not make the entire store a fixed-height presentation card.

## 2. Color palette

| Token | HEX | Evidence / use |
|---|---|---|
| Surface | #FFFFFF | [SAMPLED] white panel; main surfaces |
| Canvas | #E4E4E4 | [SAMPLED] outer background; optional editorial canvas |
| Decorative lavender | #D2D1D9 | [SAMPLED] outer shapes; decorative only |
| Ink | #161616 | [SAMPLED] CTA interior; primary text and CTA |
| Energy pink | #F04485 | [ESTIMATED] hotspot/swatches; decorative accent |
| Sky | #1EB2F8 | [SAMPLED] representative blue swatch pixel |
| Amber | #EFAA21 | [SAMPLED] representative amber swatch pixel |
| Coral | #F56C64 | [ESTIMATED] related-card panel |
| Violet | #A18AF8 | [ESTIMATED] related-card panel |
| Soft surface | #F7F7F9 | [RECOMMENDED] gallery and secondary sections |
| Muted text | #595B63 | [RECOMMENDED] descriptions |
| Subtle border | #E1E2E6 | [RECOMMENDED] decorative separators |
| Control border | #777982 | [RECOMMENDED] functional boundaries |
| Strong accent | #B51E58 | [RECOMMENDED] accessible accent text |
| Focus | #2459C4 | [RECOMMENDED] focus ring |
| Success | #176B43 | [RECOMMENDED] stock and confirmation |
| Error | #B42318 | [RECOMMENDED] error text |
| Warning | #805400 | [RECOMMENDED] warning text |

Use white on ink for primary CTA; ink on white for secondary. Pink, sky and amber are not default small-text colors. Verify contrast for every foreground/background pair, including gradients and images. Product swatches reflect actual variants, not arbitrary brand colors. Keep semantic status independent of hue. Do not use white text on bright accents without contrast verification.

## 3. Typography system

[OBSERVED] The product heading is tall, condensed, heavy and uppercase; descriptions and labels are compact sans serif. [ESTIMATED] Screenshot title 20–23 px, description 7–8 px, price 16–18 px; exact typeface is unknown. These screenshot sizes are not production targets.

[RECOMMENDED] Use Barlow Condensed 600–700 for display headings, with Inter 400–700 for body and controls. Fallbacks: condensed sans-serif and system sans-serif respectively. Use two families at most; verify font licensing and glyph coverage. Use tabular numerals for prices and totals.

| Role | Desktop size / line height | Mobile size / line height | Weight |
|---|---|---|---|
| Marketing H1 | 72 / 76 px | 44 / 48 px | 700 |
| Product H1 | 48 / 50 px | 36 / 40 px | 700 |
| H2 | 36 / 40 px | 28 / 32 px | 600–700 |
| H3 | 24 / 30 px | 22 / 28 px | 600 |
| Price | 28 / 34 px | 24 / 30 px | 700 |
| Body | 16 / 26 px | 16 / 24 px | 400 |
| Secondary | 14 / 21 px | 14 / 21 px | 400–500 |
| Label | 13 / 18 px | 13 / 18 px | 600 |
| Button | 14 / 20 px | 14 / 20 px | 600 |

Display tracking −0.02em to 0; uppercase labels +0.06em; body normal. Use sentence case for long text, uppercase only for short headings and labels. Limit description line length to roughly 45–70 characters where space allows. Support zoom and long names without clipping.

## 4. Spacing and layout system

[ESTIMATED] Reference panel bounds x30–705, y83–469; approximately 675 × 386 px, radius 10–12 px. Main content begins near x59, product visual spans roughly x210–480, controls start x526. Related strip begins near x245. These are raster approximations, not original layout dimensions.

[RECOMMENDED] Use a 4 px base spacing scale: 4, 8, 12, 16, 20, 24, 32, 40, 48, 64, 80, 96. Use 12–16 px inside cards, 16–24 between controls, 24–32 between content groups, 64–96 between desktop sections and 40–56 on mobile. Max content width 1440 px; desktop gutters 32–48, tablet 24, mobile 16–20. Use 12 desktop columns, 8 tablet, 4 mobile; gaps 24, 20, 16 respectively. PDP at ≥1280: 3/6/3 columns (details/gallery/options), 24 px gaps. At 1024–1279 use two columns, gallery and combined details/options. Maintain alignment with header and related products. Outer editorial shell radius 20 px, optional 24–40 px outer margin on wide screens; no forced viewport height. Full-width backgrounds on narrow screens. Do not clip content or hide controls to preserve proportions.

## 5. Page structure and section layouts

[OBSERVED] Only product-detail composition is shown. All other pages are proposed extensions.

Homepage: optional factual announcement, header, hero with one featured shoe and clear Shop CTA, category links (running, lifestyle, training as applicable), bestseller grid, editorial feature story, new arrivals, genuine reviews if available, newsletter and footer. Hero split 45/55 text/image at desktop, stacked on mobile. Avoid automatic rotating hero banners. Use consistent section headings and a visible View all link.

Product listing: breadcrumb, H1, optional short collection description, result count, sort, filters, grid, pagination or explicit Load more. Desktop filter sidebar 240–280 px when needed; mobile filter sheet. Filters: size, price, color, category, availability; show active chips and Clear all. Preserve filters and scroll on return. Include no-results recovery.

Product detail: breadcrumb; product category, H1, rating only if genuine, short benefit copy, price; central gallery; variant controls, size guide, stock, delivery and CTA. On wide desktop retain reference-inspired three regions, but place primary purchase action near size/color controls; do not require cross-column navigation to buy. Below: feature story, materials/specifications, fit/care, shipping/returns, genuine reviews, related products. Keep the core purchase path above decorative storytelling where possible, without forcing it into one screen.

Cart: editable line items, variant labels, quantity, remove, subtotal, shipping/tax explanation, checkout and continue shopping. Checkout: guest-first contact, delivery, payment, review, confirmation; no unnecessary promotional distractions. Account: orders, tracking, addresses, wishlist and profile. Search: suggestions, results, empty and error states. Footer: shop categories, help, policies, contact and accessible social links. Include order confirmation, 404, offline/error and out-of-stock states. Do not invent reviews, discounts, delivery promises or stock scarcity.

## 6. Navigation and header design

[OBSERVED] Minimal logo left, three small icons right; no visible text navigation or announcement. [INFERRED] Hamburger opens menu; search and bag open their respective experiences.

[RECOMMENDED] Header 72–80 px desktop, 60–64 mobile; logo width 100–140 px or appropriate original wordmark. Desktop show Shop, New Arrivals and relevant categories when catalog warrants; search, account (optional), bag with count and accessible labels. Mobile menu, logo, search and bag; prioritize bag/search. Icon artwork 20–24 px inside ≥44 × 44 px hit areas. Sticky header optional, never obscures focused content. Announcement bar optional 32–40 px, one truthful message, dismissible if persistent. Menu drawer width 360–420 px desktop or full width mobile, with visible close, grouped links and keyboard focus management. Search supports typing, keyboard navigation, suggestions and full results; Escape closes overlays. Bag count updates after confirmed addition. Breadcrumbs on listings/PDP, with current page identified. Use no hover-only navigation.

## 7. Product cards and product display system

[OBSERVED] Related cards combine colorful shoe thumbnails, small title, stars, price and round plus button. Cards are horizontally arranged and the final card is clipped. Large hero shoe is isolated, diagonal, and has three gradient-like hotspot markers. Four thumbnails and two arrow controls appear beside it.

[RECOMMENDED] Standard catalog card: 4:5 image well, object contain for isolated footwear, 12–16 px padding, title 16 px, category/variant summary 14 px, price 16–18 px, optional genuine rating, optional wishlist. Card radius 12–16 px, thin border or soft surface; avoid heavy shadow. Grid 4 columns wide desktop, 3 medium desktop/tablet landscape, 2 tablet/mobile where cards remain ≥140 px, 1 on very narrow or enlarged text if necessary. Card quick-add opens size selection for footwear; never silently chooses size. Product title/image links to PDP; separate accessible wishlist/quick-add buttons, no nested interactive elements.

Related compact card: 260–300 px wide, 104–120 px tall, image panel ~40% width, content remaining, 44 px quick-add target. Horizontal scroll with visible previous/next controls, touch swipe and keyboard access; show partial next card only within intentional carousel viewport. No page-level overflow.

PDP gallery: 1:1 or 4:5 image area, main shoe occupies 75–88% of frame, contain with safe margins; 4–6 thumbnails at 64–80 px desktop, 56–64 mobile. Selected thumbnail uses 2 px ink outline and accessible selected state. Provide front, lateral, medial, heel, outsole and detail photos when available. Arrows 44–48 px; disable at ends or clearly define wrap. Zoom opens accessible dialog with close and keyboard controls. Do not fabricate 360° views; use only if assets exist.

Size selector: 44–48 px minimum height, 8 px gap, responsive grid; explicit sizing system (UK/US/EU) and size guide. No default size unless previously explicitly selected and valid. Selected ink border 2 px plus clear state; unavailable size disabled with label/strike and explanatory text. Color swatches 24–28 px visual circle within 44 px target, selected ring and color name. Update images, availability and price consistently on variant change. Keep selections visible and validate before add-to-cart.

## 8. Buttons, badges, icons and UI components

[OBSERVED] Black rectangular CTA with spaced uppercase text; outlined square sizes; circular swatches, arrow controls and social buttons. [RECOMMENDED] Primary button 52 px high, mobile 52–56, horizontal padding 24, radius 4–8 px, ink fill/white text. Secondary outlined ink; tertiary text link with underline on hover/focus. Icon button 44–48 square, circle for gallery actions. CTA full width in purchase column/mobile. States: default, hover (slightly lighter ink), pressed (darker or subtle scale), focus (2 px ring + 2 px offset), disabled (muted surface with legible text), loading (retain width, spinner plus status). Never disable without communicating reason.

Badges: 12–13 px, 6–8 px radius, padding 4 × 8 px; only factual New, Sale, Sold out, etc. Icons: one consistent outline family, 1.5–2 px strokes, 20–24 px size; decorative icons hidden from assistive tech, actionable icons labeled. Inputs 48–52 px high, radius 8, visible label and help/error text. Avoid placeholder-only labels. Quantity stepper 44 px targets and numeric value. Use consistent focus, hover, pressed, disabled and loading states across all controls.

## 9. Backgrounds, gradients, shadows and depth

[OBSERVED] White panel on neutral grey, large pale lavender shapes, pink dotted motifs, shoe shadow and colorful card image panels. No convincing glassmorphism is visible. [ESTIMATED] Hotspots have pink-to-orange treatment; product shadow soft and directional.

[RECOMMENDED] Canvas #E4E4E4 only for editorial/PDP framing; standard commerce pages white or #F7F7F9. Decorative circles 240–480 px wide, clipped inside section, low contrast and noninteractive. Dotted pattern optional, opacity 0.10–0.18, never behind text. Hotspot gradient #F04485 to #FF9160, 135°; use dark or high-contrast plus symbol with outline if needed. Shadows: card 0 4px 16px rgba(22,22,22,0.06); elevated panel 0 12px 32px rgba(22,22,22,0.12); product contact shadow 0 16px 28px rgba(22,22,22,0.14) as illustrative target, adapt to photo lighting. Overlay black at 40% opacity. Avoid glow except subtle hotspot halo. Glass effects not a core requirement; optional sticky header blur 12 px with ≥90% opaque white and solid fallback. No blur on checkout text or controls. Layering order: content, sticky header, drawer backdrop, drawer/dialog, critical toast; keep focus visible.

## 10. Animation and interaction specifications

[INFERRED] Hotspots likely reveal product features; arrows likely change gallery; thumbnails likely select views; related strip likely scrolls. Static screenshot proves none of these behaviors.

[RECOMMENDED] Motion is responsive feedback, not a prerequisite to access content. Default easing ease-out; enter/exit use smooth deceleration/acceleration respectively. Button feedback 120–160 ms, color/border hover 150–200 ms, card image scale to 1.03 over 220–280 ms, gallery crossfade 200–280 ms, drawer 240–320 ms, accordion 180–240 ms, section reveal 300–450 ms with 8–16 px translation. Optional hero entrance 450–600 ms once, no blocking loader. Avoid scroll hijacking, autoplay carousels, continuous floating shoes or mandatory custom cursors.

Signature hotspots: 20–24 px visible marker with ≥44 px hit area, placed relative to image coordinates for each actual product view; show short feature title and verified description on click/tap or keyboard activation. One open at a time; close on Escape, outside interaction or explicit close. Position popover within viewport, avoid covering CTA. On mobile offer equivalent feature list below image. Optional gentle pulse only once or twice, never continuous. Gallery changes keep aspect ratio and preserve layout. Add-to-cart shows pending state then confirmed feedback and bag count; optionally opens drawer, never shows success on failure. Respect reduced motion: remove transforms, parallax and nonessential transitions; retain immediate state changes. Pause or omit any optional looping motion.

## 11. Responsive rules and breakpoints

All breakpoints are proposed, not observed. 0–479 compact mobile: 4-column grid, 16 px gutters, stacked PDP, 2 catalog cards if legible. 480–767 large mobile: 4 columns, 20 px gutters. 768–1023 tablet: 8 columns, 24 px gutters, two-column PDP only if controls fit; otherwise stack. 1024–1279 desktop: 12 columns, 32 px gutters, two-column PDP. 1280–1535 wide desktop: 12 columns, 40 px gutters, 3/6/3 PDP. ≥1536: max content 1440 px centered, 48 px outer gutters minimum where possible. Break earlier if content or localization requires. Test widths 320, 375, 390, 768, 1024, 1280, 1440, 1920. Support portrait/landscape and 200% zoom; at 320 CSS px no horizontal page scroll except genuinely two-dimensional content. Images remain contained; avoid fixed text heights. Gallery and purchase controls must remain usable with long product names and large text.

## 12. Mobile-specific UI/UX

[RECOMMENDED] Mobile PDP order: header/breadcrumb, title and price, swipeable gallery with count and accessible arrows, color, size/guide, stock/delivery, CTA, short description, feature details, reviews, related products. Sticky bottom purchase bar after main CTA leaves viewport, shows price and Add to bag; when size missing, scroll/focus size selection and explain. Respect safe-area inset; reserve bottom space and hide bar when keyboard or checkout dialog requires it. No duplicate focus traps. Mobile filters as full-height sheet with Apply and Clear; preserve pending choices until apply. Cart drawer full screen or near-full with close and checkout visible. Use touch targets ≥44 px, avoid hover-only features, support native scrolling and swipe alternatives. Keep checkout keyboard types appropriate to fields and avoid forced account creation. Use concise content and accordions with meaningful headings.

## 13. Image and asset guidelines

[OBSERVED] Main shoe uses a diagonal three-quarter/side presentation, pale upper, vivid sole, white backdrop and soft shadow. Related cards use distinct colored panels. [RECOMMENDED] Original product photos or licensed assets only; do not reuse reference imagery or logo. Main gallery source 1600–2000 px square or 4:5; card derivatives 480–800 px; thumbnails 160–240 px. Use AVIF/WebP with appropriate fallback; responsive variants and explicit dimensions. Aim for hero ≤350 KB and card ≤120 KB where quality permits; budgets are targets, not hard guarantees. Prioritize first visible hero, lazy-load below fold. Consistent lighting, neutral backgrounds, accurate colors and scale; no fake product features or misleading retouching. Maintain consistent diagonal composition only where it flatters the product; include conventional side views for comparison. Alt text describes product, color and view; decorative motifs empty alt. Avoid text baked into images. Asset naming uses product ID, variant, view and size; maintain rights and attribution records.

## 14. Component design specifications

| Component | Dimensions / appearance | Behavior and states |
|---|---|---|
| Header | 72–80 desktop; 60–64 mobile | Default, sticky, menu/search open |
| Product gallery | 1:1 or 4:5; radius 16 | Selected view, loading, error, zoom |
| Hotspot | 24 visual / 44 hit | Closed, open, focus; feature list fallback |
| Size tile | ≥44 high; radius 4–6 | Available, selected, unavailable, focus |
| Color swatch | 24–28 visual / 44 hit | Named selected/unavailable states |
| Primary CTA | 52–56 high; radius 4–8 | Pending, success, failure, disabled |
| Catalog card | 4:5 image; radius 12–16 | Hover, focus, unavailable, quick-add |
| Compact card | 260–300 × 104–120 | Scroll, quick-add size dialog |
| Drawer | 400–480 wide desktop; full mobile | Open/close, focus trap, Escape |
| Dialog | 480–640 wide; max viewport minus 32 | Focus restore, scroll content |
| Toast | 320–400 wide; mobile fit | Status announcement, dismiss; no essential info only in toast |
| Accordion | ≥48 header height | Expanded/collapsed, keyboard |
| Form field | 48–52 high; radius 8 | Focus, error, valid, disabled |
| Skeleton | Same footprint as final content | Static reduced-motion fallback |

All dimensions px unless stated. Use shared tokens, not per-page arbitrary styles. Product cards, galleries, selection controls, price display, navigation, dialogs, feedback and forms are reusable primitives/compositions. Define empty, loading, error and success states before implementation. Drawers and dialogs must not stack unnecessarily. Keep variant, price, cart and availability synchronized; never display stale success. Product ratings, reviews, stock and promotions must come from verified data.

## 15. Accessibility and usability

[OBSERVED] Reference has very small labels, faint borders, tiny icons and color-only swatches; actual accessibility cannot be certified from a screenshot. [RECOMMENDED] Target WCAG 2.2 AA: normal text contrast ≥4.5:1, large text ≥3:1, essential UI boundaries and focus indicators ≥3:1 against adjacent colors where applicable. Use ≥44 × 44 px targets as project standard. Semantic landmarks, skip link, one descriptive H1, logical headings and keyboard order matching visual reading order. All actions accessible by keyboard; visible focus never hidden by sticky elements. Dialog focus trap and restore; Escape close; announce cart updates and errors without moving focus unnecessarily. Use labels for icon controls, swatches, sizes and fields; never rely on color alone. Inline validation with specific errors and recovery. Support screen readers, 200% text zoom, reduced motion, high contrast and reflow. Avoid deceptive scarcity, hidden fees, preselected paid extras or misleading discounts. Display currency, total, delivery, returns and sizing clearly; choose locale and currency after market confirmation. If India is selected, use INR and relevant UK sizing/payment options only when supported. Test with keyboard, screen reader and real touch device; automated checks alone are insufficient.

## 16. Frontend implementation recommendations (no code)

Use a component-based architecture with shared design tokens for color, typography, spacing, radius, elevation, motion and breakpoints. A framework such as Next.js or another SSR-capable storefront is optional, not mandated. Prefer semantic native controls; accessible headless primitives for complex dialogs/menus; CSS-based transitions for simple motion, animation library only for justified advanced effects. Use responsive image delivery, font subsets, minimal font weights, deferred nonessential scripts and stable image dimensions. Keep product pages indexable with meaningful metadata and structured product information where accurate. Separate catalog/variant data from presentation. Cart and checkout must reflect server-confirmed inventory and pricing; do not treat mock UI as functional commerce. Use progressive enhancement: essential browsing and purchasing controls should not depend on decorative animation. Target LCP ≤2.5 s, INP ≤200 ms, CLS ≤0.1 at 75th percentile in field data when available; measure on representative mobile devices and connections. Design QA includes visual regression, responsive screenshots, keyboard testing and real purchase-flow testing. No code, stack lock-in or implementation prompt is provided here.

## 17. Design quality checklist

- [ ] Original brand identity and licensed imagery replace reference assets.
- [ ] Oversized product photography remains dominant without obscuring purchase controls.
- [ ] Typography, spacing, color and component states follow shared tokens.
- [ ] Desktop three-region layout adapts to two-column and stacked layouts.
- [ ] All sizes/colors clearly named, selected and unavailable states distinguishable.
- [ ] Gallery, hotspots and related products work with keyboard and touch.
- [ ] Quick-add requires valid variant selection; cart totals and stock are accurate.
- [ ] Search, filters, empty states, errors, checkout and confirmation designed.
- [ ] Contrast, focus, target sizes, zoom and reduced motion verified.
- [ ] No horizontal page overflow, clipped text or obscured sticky controls.
- [ ] Image quality, loading performance and layout stability measured.
- [ ] Genuine reviews, transparent pricing and truthful policies only.
- [ ] Mobile purchase journey tested end to end.
- [ ] No copied logo, proprietary copy or misleading product representation.

## 18. Implementation priorities

P0 — Foundation: confirm brand, catalog, market, original imagery and sizing; establish tokens, responsive grid, typography, header/footer, accessibility baseline and component states. Acceptance: consistent tokens and accessible controls at target widths.

P1 — Core commerce: homepage, listing/search/filter, PDP gallery and variants, cart, guest checkout, confirmation, error/empty states. Acceptance: customer can find a product, select valid variant and complete purchase on mobile and desktop without decorative motion.

P2 — Premium identity: original editorial photography, compact related cards, feature hotspots, subtle transitions, feature storytelling and refined surfaces. Acceptance: interactions accessible, meaningful and do not degrade performance or conversion path.

P3 — Optional enhancements: genuine reviews, wishlist/account refinements, product comparison, 360° gallery if assets exist, advanced editorial campaigns. Acceptance: each enhancement has a business purpose and meets accessibility/performance targets.

### Open decisions and limitations

Brand name, actual products, target customer, currency, shipping/returns, payment options, image assets and platform remain unconfirmed. The screenshot does not establish exact fonts, CSS values, responsive layouts, animation timing or functional behavior. The sampled colors are JPEG pixels, not recovered design tokens. All other proposed pages, breakpoints, component sizes and interaction specifications are design decisions made to extend the reference responsibly. Validate these with the actual catalog and brand before production. No live website was audited and no website code was generated.
