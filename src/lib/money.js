/**
 * Integer-paise money utilities (1 INR = 100 paise).
 * Avoids IEEE-754 floating-point drift across prices, discounts, GST, and invoices.
 */

export function inrToPaise(inrAmount) {
  const num = Number(inrAmount);
  if (!Number.isFinite(num)) {
    throw new RangeError("Invalid INR amount");
  }
  return Math.round(num * 100);
}

export function paiseToInr(paise) {
  if (!Number.isInteger(paise)) {
    throw new RangeError("Paise must be an integer");
  }
  return paise / 100;
}

export function formatInrFromPaise(paise) {
  const safe = Number.isInteger(paise) ? paise : Math.round(Number(paise || 0));
  return new Intl.NumberFormat("en-IN", {
    style: "currency",
    currency: "INR",
    minimumFractionDigits: 2,
    maximumFractionDigits: 2,
  }).format(safe / 100);
}

export function applyBps(amountPaise, bps) {
  if (!Number.isInteger(amountPaise) || !Number.isInteger(bps)) {
    throw new RangeError("Amount and basis points must be integers");
  }
  return Math.round((amountPaise * bps) / 10000);
}
