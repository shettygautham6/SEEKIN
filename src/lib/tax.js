import { applyBps } from "./money.js";

/**
 * Deterministic Indian GST breakdown in integer paise.
 * Supports tax-inclusive and tax-exclusive pricing, intra-state (CGST+SGST) vs inter-state (IGST).
 * Remainder paise on odd CGST+SGST splits are assigned deterministically to CGST so cgst + sgst === totalTax.
 *
 * @param {object} params
 * @param {number} params.lineTotalPaise - Net line amount after discount (inclusive or exclusive per isInclusive)
 * @param {number} params.rateBps - GST rate in basis points (e.g. 1200 = 12%, 1800 = 18%)
 * @param {boolean} params.isIntraState - True when seller/origin state === place of supply state
 * @param {boolean} [params.isInclusive=true] - Whether lineTotalPaise already includes GST
 */
export function calculateGstBreakdown({
  lineTotalPaise,
  rateBps,
  isIntraState,
  isInclusive = true,
}) {
  if (!Number.isInteger(lineTotalPaise) || lineTotalPaise < 0) {
    throw new RangeError("lineTotalPaise must be a non-negative integer");
  }
  if (!Number.isInteger(rateBps) || rateBps < 0 || rateBps > 4000) {
    throw new RangeError("rateBps must be an integer between 0 and 4000");
  }

  let taxablePaise;
  let taxPaise;
  let grandTotalPaise;

  if (isInclusive) {
    taxablePaise = Math.round((lineTotalPaise * 10000) / (10000 + rateBps));
    taxPaise = lineTotalPaise - taxablePaise;
    grandTotalPaise = lineTotalPaise;
  } else {
    taxablePaise = lineTotalPaise;
    taxPaise = applyBps(taxablePaise, rateBps);
    grandTotalPaise = taxablePaise + taxPaise;
  }

  let cgstPaise = 0;
  let sgstPaise = 0;
  let igstPaise = 0;

  if (isIntraState) {
    sgstPaise = Math.floor(taxPaise / 2);
    cgstPaise = taxPaise - sgstPaise;
  } else {
    igstPaise = taxPaise;
  }

  return {
    taxablePaise,
    taxPaise,
    cgstPaise,
    sgstPaise,
    igstPaise,
    grandTotalPaise,
  };
}
