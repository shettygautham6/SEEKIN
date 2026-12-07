import { ExternalLink } from "lucide-react";
import { Link } from "react-router-dom";

const referenceModels = [
  ["Nike", "Air Force 1 ’07", "CW2288-111", "Men", "White / White", "Leather upper and perforated toe", "https://www.nike.com/au/t/nike-air-force-1-07-mens-shoes-cvS6DOBf/CW2288-111"],
  ["Nike", "Air Force 1 ’07", "CW2288-001", "Men", "Black / Black", "Low-top leather sneaker", "https://www.nike.com/nl/en/t/air-force-1-07-mens-shoes-n8juM1H2/CW2288-001"],
  ["Nike", "Dunk Low Retro", "DD1391-100", "Men", "White / White / Black", "Leather upper, foam midsole and rubber outsole", "https://www.nike.com/gb/t/dunk-low-retro-mens-shoe-2KiB7FF2/DD1391-100"],
  ["Nike", "Dunk Low Retro", "DD1391-102", "Men", "White / White / University Blue", "Leather upper, low-cut padded collar and rubber outsole", "https://www.nike.com/t/dunk-low-retro-se-mens-shoes-5FQWGR/DD1391-102"],
  ["Nike", "P-6000", "CD6404-031", "Sneakers", "Atmosphere Grey / Pencil Point / Vast Grey / Black", "Mesh, leather overlays and foam midsole", "https://www.nike.com/lu/en/t/p-6000-shoes-V04wEyXX/CD6404-031"],
  ["adidas", "Samba OG", "JI2044", "Men", "Cloud White / Crystal White / Green", "Regular fit and lace closure", "https://www.adidas.co.in/samba-og-shoes/JI2044.html"],
  ["adidas", "Samba OG", "B75806", "Sneakers", "Cloud White / Core Black / Clear Granite", "Low-profile Originals sneaker", "https://www.adidas.co.in/samba-og-shoes/B75806.html"],
  ["adidas", "Gazelle", "BB5476", "Unisex", "Core Black / White / Gold Metallic", "Nubuck upper, lace closure and rubber outsole", "https://www.adidas.co.in/gazelle-shoes/BB5476.html"],
  ["adidas", "Campus 00s", "HQ8708", "Sneakers", "Core Black / Cloud White / Off White", "Low-top Originals sneaker", "https://www.adidas.co.in/campus-00s-shoes/HQ8708.html"],
  ["PUMA", "Palermo", "396463_42", "Unisex", "Vine / PUMA White / PUMA Gold", "Suede base and leather Formstrip", "https://in.puma.com/in/en/pd/palermo-unisex-sneakers/396463"],
  ["ASICS", "GEL-1130", "1201A995.200", "Men", "Birch / Dark Taupe", "Synthetic-fibre upper and heel GEL cushioning", "https://www.asics.co.in/1201a995-200-gel-1130.html"],
  ["New Balance", "574 Core", "ML574EVG", "Men and women", "Grey / White", "Suede and mesh upper, lace closure and ENCAP cushioning", "https://www.newbalance.com/pd/574-core/ML574EVG-4E-09.html"],
  ["New Balance", "530", "MR530SG", "Unisex", "White / Natural Indigo", "Mesh and synthetic overlays with ABZORB cushioning", "https://www.newbalance.com/pd/530/MR530SG-D-05.html"],
  ["New Balance", "550", "BB550WT1", "Unisex", "White / Green", "Low-top basketball-derived silhouette", "https://www.newbalance.co.uk/pd/bb550/BB550WT1-D-13.html"],
  ["Reebok", "Club C 85", "AR0456", "Men", "White", "Leather upper, rubber outsole and lace closure", "https://reebok.abfrl.in/p/mens-reebok-classics-club-c-85-shoes-767035.html"],
  ["Converse", "Chuck Taylor All Star Canvas High Top", "M9160", "Unisex", "Black", "Canvas upper, rubber outsole and OrthoLite cushioning", "https://www.converse.com/shop/p/chuck-taylor-all-star-canvas-unisex-high-top-shoe/M9160.html"],
];

export function SneakerReferencePage() {
  return (
    <div className="mx-auto max-w-[1440px] space-y-8 px-4 py-10 md:px-8 lg:px-12">
      <div className="max-w-2xl space-y-3">
        <Link to="/shop" className="inline-flex min-h-11 items-center font-semibold underline">Browse demo shop</Link>
        <h1 className="font-display text-5xl font-bold uppercase">Sneaker reference guide</h1>
        <p className="text-[var(--muted-text)]">{referenceModels.length} model and colourway references. See the manufacturer pages for imagery. SNEAKIN stock, sale prices and photo rights are awaiting confirmation.</p>
      </div>
      <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
        {referenceModels.map(([brand, name, code, gender, colour, details, source]) => (
          <article key={code} className="flex flex-col gap-3 rounded-2xl border border-[var(--subtle-border)] bg-[var(--soft-surface)] p-5">
            <p className="text-xs font-bold uppercase tracking-wider">{brand}</p>
            <h2 className="font-display text-3xl font-bold">{name}</h2>
            <dl className="grid grid-cols-[auto_1fr] gap-x-3 gap-y-1 text-sm">
              <dt>Style</dt><dd>{code}</dd>
              <dt>Colourway</dt><dd>{colour}</dd>
              <dt>Category</dt><dd>{gender}</dd>
            </dl>
            <p className="text-sm text-[var(--muted-text)]">{details}</p>
            <a href={source} className="mt-auto inline-flex min-h-11 items-center gap-2 font-semibold underline">
              Official {brand} reference <ExternalLink size={16} aria-hidden="true" />
            </a>
          </article>
        ))}
      </div>
    </div>
  );
}
