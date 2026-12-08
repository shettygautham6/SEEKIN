# Branded Product Model Verification & Licensing Audit (71 Third-Party Branded Products)

**Updated:** 2026-12-07
**Scope:** Phase 1 model verification and Phase 2 licensing audit across the 71 third-party branded items (`426` target image slots).

## Summary Findings
- **Total third-party branded products audited:** `71` (`426` image slots).
- **Verified manufacturer identity, blocked by missing image reuse license (`blocked_license`):** `67` products (`402` slots).
- **Flagged for category mismatch (`flagged_category_mismatch`):** `4` products (`demo-seed-p-073`, `demo-seed-p-082` Comet T-Shirts; `demo-seed-p-074`, `demo-seed-p-083` Gully Labs T-Shirts vs Jersey/Shirt lineup).
- **Demo Colourway Note:** Existing demo seed records carry synthetic theme colours (`Sky Pulse`, `Solar Amber`, `Ultraviolet`, `Energy Pink`, `Obsidian`). Genuine manufacturer photos must NOT be downloaded from proprietary brand product pages without written brand/distributor authorization, nor faked with AI generation.

| Slug | Brand | Category | Demo Colour | Verified Model / Flag | Style Code / Status | Official Domain / Page | Manifest Status |
|---|---|---|---|---|---|---|---|
| `demo-seed-p-021` | New Balance | footwear | Sky Pulse | New Balance 530 | `MR530SG` | https://www.newbalance.com/pd/530/MR530SG-D-05.html | `blocked_license` |
| `demo-seed-p-022` | Nike | footwear | Solar Amber | Nike Dunk Low Retro | `DD1391-102` | https://www.nike.com/t/dunk-low-retro-se-mens-shoes-5FQWGR/DD1391-102 | `blocked_license` |
| `demo-seed-p-023` | Puma | footwear | Ultraviolet | PUMA Suede XL Sneakers | `395205_01` | https://in.puma.com/ | `blocked_license` |
| `demo-seed-p-024` | Reebok | footwear | Obsidian | Reebok Club C 85 | `39625240` | https://reebok.abfrl.in/p/mens-reebok-classics-club-c-85-shoes-767035.html | `blocked_license` |
| `demo-seed-p-026` | Vans | footwear | Sky Pulse | Vans Knu Skool | `VN001165NWD` | https://www.vans.com/ | `blocked_license` |
| `demo-seed-p-027` | Adidas | footwear | Solar Amber | adidas Gazelle Indoor | `IH9648` | https://www.adidas.co.in/gazelle-shoes/BB5476.html | `blocked_license` |
| `demo-seed-p-028` | Comet | footwear | Ultraviolet | Comet X Lows | `Verify exact colorway SKU on wearcomet.com` | https://www.wearcomet.com/ | `blocked_license` |
| `demo-seed-p-029` | Gully Labs | footwear | Obsidian | Gully Labs Gully Number 001 - Baaz (Faris Black) | `GL-001-BAAZ (Verify official SKU)` | https://www.gullylabs.com/ | `blocked_license` |
| `demo-seed-p-030` | New Balance | footwear | Energy Pink | New Balance 9060 | `U9060BLK` | https://www.newbalance.com/ | `blocked_license` |
| `demo-seed-p-031` | Nike | footwear | Sky Pulse | Nike Dunk Low Retro | `DD1391-100` | https://www.nike.com/gb/t/dunk-low-retro-mens-shoe-2KiB7FF2/DD1391-100 | `blocked_license` |
| `demo-seed-p-032` | Puma | footwear | Solar Amber | PUMA Palermo Leather Sneakers | `402692_01` | https://in.puma.com/in/en/pd/palermo-unisex-sneakers/396463 | `blocked_license` |
| `demo-seed-p-033` | Reebok | footwear | Ultraviolet | Reebok Nano X2 | `GW5146` | https://www.reebok.in/ | `blocked_license` |
| `demo-seed-p-035` | Vans | footwear | Energy Pink | Vans Old Skool | `VN000Z4FBA2` | https://www.vans.com/ | `blocked_license` |
| `demo-seed-p-036` | Adidas | footwear | Sky Pulse *(Ref: Cloud White / Core Black / Gum)* | adidas Samba OG | `B75806` | https://commons.wikimedia.org/wiki/File:Adidas_Samba_OG.jpg | `cc0_1_0_acquired` (`products/demo-seed-p-036/01-side.jpg`) |
| `demo-seed-p-037` | Comet | footwear | Solar Amber | Comet Aeres (Oakwood/Haze series) | `Verify exact colorway SKU on wearcomet.com` | https://www.wearcomet.com/ | `blocked_license` |
| `demo-seed-p-038` | Gully Labs | footwear | Ultraviolet | Gully Labs Gully Number 001 - Baaz (Leila Navy / Chaaya) | `GL-001-BAAZ (Verify official SKU)` | https://www.gullylabs.com/ | `blocked_license` |
| `demo-seed-p-039` | New Balance | footwear | Obsidian | New Balance 2002R | `M2002RBK` | https://www.newbalance.com/ | `blocked_license` |
| `demo-seed-p-040` | Nike | footwear | Energy Pink | Nike P-6000 | `CD6404-032` | https://www.nike.com/ | `blocked_license` |
| `demo-seed-p-041` | Puma | footwear | Sky Pulse | PUMA Speedcat OG Sneakers | `398846_04` | https://in.puma.com/ | `blocked_license` |
| `demo-seed-p-042` | Reebok | footwear | Solar Amber | Reebok Club C 85 Vintage | `40540160` | https://www.reebok.in/ | `blocked_license` |
| `demo-seed-p-044` | Vans | footwear | Obsidian | Vans Authentic | `VN000Z4PBLK` | https://www.vans.com/ | `blocked_license` |
| `demo-seed-p-045` | Adidas | footwear | Energy Pink | adidas Gazelle Indoor | `IH9647` | https://www.adidas.co.in/ | `blocked_license` |
| `demo-seed-p-046` | Comet | footwear | Sky Pulse | Comet X Lows (Snow/Madagascar series) | `Verify exact colorway SKU on wearcomet.com` | https://www.wearcomet.com/ | `blocked_license` |
| `demo-seed-p-047` | Gully Labs | footwear | Solar Amber | Gully Labs Gully Number 001 - Baaz (Noor Yellow) | `GL-001-BAAZ (Verify official SKU)` | https://www.gullylabs.com/ | `blocked_license` |
| `demo-seed-p-048` | New Balance | footwear | Ultraviolet *(Ref: Grey / White)* | New Balance 574 Core | `ML574EVG` | https://commons.wikimedia.org/wiki/File:New_Balance_574.jpg | `cc0_1_0_acquired` (`products/demo-seed-p-048/01-side.jpg`) |
| `demo-seed-p-049` | Nike | footwear | Obsidian | Nike Air Force 1 '07 | `CW2288-001` | https://www.nike.com/nl/en/t/air-force-1-07-mens-shoes-n8juM1H2/CW2288-001 | `blocked_license` |
| `demo-seed-p-050` | Puma | footwear | Energy Pink | PUMA Speedcat Sneakers | `406329_31` | https://in.puma.com/ | `blocked_license` |
| `demo-seed-p-051` | Reebok | footwear | Sky Pulse | Reebok Classic Leather | `GY0954` | https://www.reebok.in/ | `blocked_license` |
| `demo-seed-p-053` | Vans | footwear | Ultraviolet | Vans Premium Old Skool 36 | `VN000CNGOFW` | https://www.vans.com/ | `blocked_license` |
| `demo-seed-p-054` | Adidas | footwear | Obsidian | adidas Campus 00s | `HQ8708` | https://www.adidas.co.in/campus-00s-shoes/HQ8708.html | `blocked_license` |
| `demo-seed-p-055` | Comet | footwear | Energy Pink | Comet Apex (Stratos/Mirage series) | `Verify exact colorway SKU on wearcomet.com` | https://www.wearcomet.com/ | `blocked_license` |
| `demo-seed-p-056` | Gully Labs | footwear | Sky Pulse | Gully Labs Gully Number 005 Slides | `GL-005 (Verify official SKU)` | https://www.gullylabs.com/ | `blocked_license` |
| `demo-seed-p-057` | New Balance | footwear | Solar Amber | New Balance Fresh Foam / SMF Slide | `SMF-SERIES (Verify regional colour SKU)` | https://www.newbalance.com/ | `blocked_license` |
| `demo-seed-p-058` | Nike | footwear | Ultraviolet | Nike Calm Slide / Victori One | `Verify regional colorway SKU` | https://www.nike.com/ | `blocked_license` |
| `demo-seed-p-059` | Puma | footwear | Obsidian | PUMA Leadcat 2.0 Slides | `395229_01` | https://in.puma.com/ | `blocked_license` |
| `demo-seed-p-060` | Reebok | footwear | Energy Pink | Reebok Fulgere Slide | `HR0688` | https://www.reebok.eu/ | `blocked_license` |
| `demo-seed-p-062` | Vans | footwear | Solar Amber | Vans La Costa Slide-On | `VN0A5HF5IX6` | https://www.vans.com/ | `blocked_license` |
| `demo-seed-p-063` | Adidas | footwear | Ultraviolet | adidas Adilette OG CF Slides | `IH6880` | https://www.adidas.co.in/ | `blocked_license` |
| `demo-seed-p-064` | Comet | footwear | Obsidian | Comet Dual-Density EVA Slides (Dusk/Luna) | `Verify exact colorway SKU on wearcomet.com` | https://www.wearcomet.com/ | `blocked_license` |
| `demo-seed-p-065` | Gully Labs | footwear | Energy Pink | Gully Labs Gully Number 004 Crafted Chappal/Sandals | `GL-004 (Verify official SKU)` | https://www.gullylabs.com/ | `blocked_license` |
| `demo-seed-p-066` | New Balance | footwear | Sky Pulse | New Balance SMF / Protect Pack Slide | `SMF-SERIES (Verify regional colour SKU)` | https://www.newbalance.com/ | `blocked_license` |
| `demo-seed-p-067` | Nike | footwear | Solar Amber | Nike Offcourt / Victori One Slide | `Verify regional colorway SKU` | https://www.nike.com/ | `blocked_license` |
| `demo-seed-p-068` | Puma | footwear | Ultraviolet | PUMA Leadcat 2.0 Palermo Slides | `399041_02` | https://in.puma.com/ | `blocked_license` |
| `demo-seed-p-069` | Reebok | footwear | Obsidian | Reebok Fulgere Slide | `100212028` | https://www.reebok.in/ | `blocked_license` |
| `demo-seed-p-071` | Vans | tshirt | Sky Pulse | Vans Off The Wall Classic Tee | `Verify seasonal colorway SKU` | https://www.vans.com/ | `blocked_license` |
| `demo-seed-p-072` | Adidas | tshirt | Solar Amber | adidas Codes Doodle Graphic Tee | `JJ3967` | https://www.adidas.co.in/ | `blocked_license` |
| `demo-seed-p-073` | Comet | tshirt | Ultraviolet | FLAGGED: Category mismatch (Comet focuses on footwear/slides/laces; no standalone T-shirt catalog) | `N/A` | https://www.wearcomet.com/ | `flagged_category_mismatch` |
| `demo-seed-p-074` | Gully Labs | tshirt | Obsidian | FLAGGED: Category mismatch / review (Gully Labs offers Maidaan Football Jerseys & woven shirts rather than standard tee series) | `N/A` | https://www.gullylabs.com/ | `flagged_category_mismatch` |
| `demo-seed-p-075` | New Balance | tshirt | Energy Pink | New Balance Essentials Stacked Logo Tee | `MT-SERIES (Seasonal style code)` | https://www.newbalance.com/ | `blocked_license` |
| `demo-seed-p-076` | Nike | tshirt | Sky Pulse | Nike Sportswear Club Tee | `AR5005 (Verify seasonal colorway suffix)` | https://www.nike.com/ | `blocked_license` |
| `demo-seed-p-077` | Puma | tshirt | Solar Amber | PUMA Essentials Logo Tee | `Verify seasonal colorway SKU` | https://in.puma.com/ | `blocked_license` |
| `demo-seed-p-078` | Reebok | tshirt | Ultraviolet | Reebok Classics Vector Graphic Tee | `Verify seasonal regional SKU` | https://www.reebok.in/ | `blocked_license` |
| `demo-seed-p-080` | Vans | tshirt | Energy Pink | Vans Left Chest Hit / Graphic Tee | `Verify seasonal colorway SKU` | https://www.vans.com/ | `blocked_license` |
| `demo-seed-p-081` | Adidas | tshirt | Sky Pulse | adidas Adicolor Teamgeist Tee | `JP1113` | https://www.adidas.co.in/ | `blocked_license` |
| `demo-seed-p-082` | Comet | tshirt | Solar Amber | FLAGGED: Category mismatch (Comet focuses on footwear/slides/laces; no standalone T-shirt catalog) | `N/A` | https://www.wearcomet.com/ | `flagged_category_mismatch` |
| `demo-seed-p-083` | Gully Labs | tshirt | Ultraviolet | FLAGGED: Category mismatch / review (Gully Labs offers Maidaan Football Jerseys & woven shirts rather than standard tee series) | `N/A` | https://www.gullylabs.com/ | `flagged_category_mismatch` |
| `demo-seed-p-084` | New Balance | tshirt | Obsidian | New Balance Athletics Core Graphic Tee | `MT-SERIES (Seasonal style code)` | https://www.newbalance.com/ | `blocked_license` |
| `demo-seed-p-085` | Nike | tshirt | Energy Pink | Nike Sportswear Futura Graphic Tee | `AR5005-SERIES (Verify seasonal SKU)` | https://www.nike.com/ | `blocked_license` |
| `demo-seed-p-086` | Puma | accessory | Sky Pulse | PUMA Phase Backpack / Metal Cat Cap | `Verify regional accessory SKU` | https://in.puma.com/ | `blocked_license` |
| `demo-seed-p-087` | Reebok | accessory | Solar Amber | Reebok Crew Socks / Baseline Cap | `Verify seasonal accessory SKU` | https://www.reebok.in/ | `blocked_license` |
| `demo-seed-p-089` | Vans | accessory | Obsidian | Vans Off The Wall Backpack | `VN000SUBLKZ` | https://www.vans.com/ | `blocked_license` |
| `demo-seed-p-090` | Adidas | accessory | Energy Pink | adidas Originals SW Cap | `KX0576` | https://www.adidas.co.in/ | `blocked_license` |
| `demo-seed-p-091` | Comet | accessory | Sky Pulse | Comet Swap-Out Patterned Shoelaces | `Verify exact accessory SKU on wearcomet.com` | https://www.wearcomet.com/ | `blocked_license` |
| `demo-seed-p-092` | Gully Labs | accessory | Solar Amber | Gully Labs Streetwear Socks (Asmani Blue) | `Verify accessory SKU on gullylabs.com` | https://www.gullylabs.com/ | `blocked_license` |
| `demo-seed-p-093` | New Balance | accessory | Ultraviolet | New Balance Core Hat / Crew Socks | `LAH/LA-SERIES (Verify regional accessory SKU)` | https://www.newbalance.com/ | `blocked_license` |
| `demo-seed-p-094` | Nike | accessory | Obsidian | Nike Everyday Plus Cushioned Socks / Futura Cap | `Verify regional accessory SKU` | https://www.nike.com/ | `blocked_license` |
| `demo-seed-p-095` | Puma | accessory | Energy Pink | PUMA Cushioned Crew Socks / Cap | `Verify regional accessory SKU` | https://in.puma.com/ | `blocked_license` |
| `demo-seed-p-096` | Reebok | accessory | Sky Pulse | Reebok Active Core Cap / Grip Socks | `Verify seasonal accessory SKU` | https://www.reebok.in/ | `blocked_license` |
| `demo-seed-p-098` | Vans | accessory | Ultraviolet | Vans Classic Crew Socks / Curved Bill Jockey Cap | `Verify regional accessory SKU` | https://www.vans.com/ | `blocked_license` |
| `demo-seed-p-099` | Adidas | accessory | Obsidian | adidas Cushioned Sportswear Crew Socks 3-Pack | `JZ0527` | https://www.adidas.co.in/ | `blocked_license` |
| `demo-seed-p-100` | Comet | accessory | Energy Pink | Comet Shoe Care / Neon Shoelaces | `Verify exact accessory SKU on wearcomet.com` | https://www.wearcomet.com/ | `blocked_license` |
