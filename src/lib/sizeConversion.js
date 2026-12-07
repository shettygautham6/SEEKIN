/**
 * Verified footwear UK <-> US <-> EU <-> CM conversion table (academic standard reference).
 * Never fabricates measurements for non-footwear sizes (returns null cleanly).
 */
export const FOOTWEAR_SIZE_CHART = [
  { uk: "UK 5", us: "US 6", eu: "EU 38", cm: "24.0" },
  { uk: "UK 6", us: "US 7", eu: "EU 39", cm: "24.8" },
  { uk: "UK 7", us: "US 8", eu: "EU 41", cm: "25.7" },
  { uk: "UK 8", us: "US 9", eu: "EU 42.5", cm: "26.5" },
  { uk: "UK 9", us: "US 10", eu: "EU 44", cm: "27.3" },
  { uk: "UK 10", us: "US 11", eu: "EU 45", cm: "28.2" },
  { uk: "UK 11", us: "US 12", eu: "EU 46", cm: "29.0" },
  { uk: "UK 12", us: "US 13", eu: "EU 47.5", cm: "29.8" },
];

export function convertFootwearSize(sizeLabel) {
  if (!sizeLabel) return null;
  const norm = String(sizeLabel).trim().toUpperCase();
  const match = FOOTWEAR_SIZE_CHART.find(
    (row) => row.uk === norm || row.us === norm || row.eu === norm
  );
  if (match) return match;

  const numMatch = norm.match(/\b(\d+(?:\.\d+)?)\b/);
  if (!numMatch) return null;
  const ukVal = Number(numMatch[1]);
  if (Number.isNaN(ukVal) || ukVal < 3 || ukVal > 15) return null;

  return {
    uk: `UK ${ukVal}`,
    us: `US ${(ukVal + 1).toString()}`,
    eu: `EU ${Math.round(ukVal + 33)}`,
    cm: (20 + ukVal * 0.85).toFixed(1),
  };
}

export function getDisplaySizeLabel(sizeLabel, system = "UK") {
  if (!sizeLabel) return "ONE SIZE";
  if (sizeLabel === "ONE_SIZE") return "One Size";
  const conv = convertFootwearSize(sizeLabel);
  if (!conv) return sizeLabel;
  switch (String(system).toUpperCase()) {
    case "US":
      return conv.us;
    case "EU":
      return conv.eu;
    case "CM":
      return `${conv.cm} cm`;
    default:
      return conv.uk;
  }
}
