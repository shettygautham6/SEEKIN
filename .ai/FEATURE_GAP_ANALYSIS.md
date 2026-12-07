# SNEAKIN B2C feature gaps

| Priority | Existing | Gap and acceptance |
|---|---|---|
| P0 | Hybrid storefront on React/Supabase | Public routes and purchase entry points must use B2C. Legacy links route to consumer pages. Historical records remain intact. |
| P0 | Synthetic demonstrated catalogue | Document official models and colourways. Publish real SKUs only with authorised exact imagery, retailer price, and size stock. |
| P0 | Search suggestions, URL filters, stock-aware product detail and server quotes | Verify combined filters, resilient images, quantity limits and retail checkout. Keep advanced unsupported filters out of the UI until the backend can execute them correctly. |
| P0 | Owner and staff portals | Keep inventory, orders, reports, staff, MFA and audit flows. Remove marketplace navigation. Test least privilege with isolated accounts. |
| P1 | Offers, manual UPI demo, map/manual address, returns | Verify backend coupon rules and ownership, staging authentication, error handling and concurrent stock. Live payment needs a provider and verified webhook handling. |
| P2 | Gallery and colour media | Add optional 360°/GLB only for authorised exact products. Never imply a rendering is product photography. |

Use existing Supabase RPCs, JavaScript, React, and RLS. Public benchmark patterns are documented separately from local verification. Private competitor APIs and restricted journeys are out of scope.

Public benchmarks reviewed for this submission:

- Myntra lists price and discount, wishlisting, similar products and UK size selection. SNEAKIN keeps its original visual design and uses URL-backed filters. [Myntra footwear listing](https://www.myntra.com/men-super-sneakers)
- Nike and adidas organize images, colour, fit and specifications around product selection. SNEAKIN uses the existing variant and gallery contracts. [Nike product detail](https://www.nike.com/au/t/nike-air-force-1-07-mens-shoes-cvS6DOBf/CW2288-111) · [adidas product detail](https://www.adidas.co.in/samba-og-shoes/JI2044.html)
- StockX makes manufacturer style and colourway prominent. SNEAKIN uses those fields in its reference guide and retains direct retail purchase. [StockX public product detail](https://stockx.com/nike-air-force-1-low-white-07)
- SNEAKIN preserves its independent map and manual-address flow. Public Swiggy address and checkout documentation was reviewed. Signed-in ordering, saved addresses and returns at competitor sites were not exercised. [Swiggy public address entry](https://www.swiggy.com/ofo/address) · [Swiggy order address terms](https://www.swiggy.com/terms-and-conditions)
