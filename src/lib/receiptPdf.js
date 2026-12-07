function asciiSafe(str) {
  return String(str || "")
    .replace(/₹/g, "Rs. ")
    .replace(/[^\x20-\x7E]/g, "-")
    .replace(/\\/g, "\\\\")
    .replace(/\(/g, "\\(")
    .replace(/\)/g, "\\)");
}

function formatRs(paise) {
  const num = (Number(paise || 0) / 100).toFixed(2);
  return `Rs. ${num}`;
}

/**
 * Generates a valid, self-contained binary PDF 1.4 order receipt document for SNEAKIN demonstration orders.
 */
export function buildOrderReceiptPdfBytes({ order = {}, items = [], shipAddr = null, shipments = [] } = {}) {
  const lines = [
    { text: "SNEAKIN - BEST OR NOTHING", size: 15, bold: true },
    { text: "ACADEMIC DEMONSTRATION ORDER RECEIPT (NOT A TAX INVOICE)", size: 10, bold: true },
    { text: "--------------------------------------------------------------------------------", size: 9 },
    { text: `Order Number: ${order.order_number || "DEMO-ORDER"}`, size: 10, bold: true },
    { text: `Placed On: ${order.created_at ? new Date(order.created_at).toISOString().slice(0, 16).replace("T", " ") + " UTC" : "N/A"}`, size: 9 },
    { text: `Order Status: ${String(order.order_status || "confirmed").toUpperCase()}  |  Payment: ${String(order.payment_status || "pending").toUpperCase()} (Demo/Test)`, size: 9 },
    ...(shipments?.[0]?.carrier ? [{ text: `Shipment (Demo): ${shipments[0].carrier} - ${shipments[0].status || "scheduled"}`, size: 9 }] : []),
    ...(shipAddr
      ? [
          {
            text: `Deliver To: ${shipAddr.recipient_name || "Customer"}, ${shipAddr.line1 || ""}, ${shipAddr.city || ""}, ${shipAddr.state || ""} - ${shipAddr.pincode || ""}`,
            size: 9,
          },
        ]
      : []),
    { text: "--------------------------------------------------------------------------------", size: 9 },
    { text: "ITEMS ORDERED", size: 10, bold: true },
    ...(items.length > 0
      ? items.map((oi) => ({
          text: `- ${oi.product_title_snapshot || "Sneaker"} (${oi.variant_label_snapshot || "Standard"}) x ${oi.qty || 1} : ${formatRs(oi.line_total_paise)}`,
          size: 9,
        }))
      : [{ text: "- No line items recorded", size: 9 }]),
    { text: "--------------------------------------------------------------------------------", size: 9 },
    { text: `Subtotal: ${formatRs(order.subtotal_paise)}`, size: 9 },
    { text: `Discount: -${formatRs(order.discount_paise)}`, size: 9 },
    { text: `Shipping: ${formatRs(order.shipping_paise)}`, size: 9 },
    { text: `GST (Demo): ${formatRs(order.tax_paise)}`, size: 9 },
    { text: `Grand Total: ${formatRs(order.total_paise)}`, size: 11, bold: true },
    { text: "--------------------------------------------------------------------------------", size: 9 },
    { text: "Notice: All transactions, payments, and shipping milestones in this MCA build are simulated demonstrations.", size: 8 },
  ];

  let y = 760;
  const ops = [];
  for (const line of lines) {
    if (y < 48) break;
    const font = line.bold ? "/F2" : "/F1";
    ops.push(`BT ${font} ${line.size} Tf 48 ${y} Td (${asciiSafe(line.text)}) Tj ET`);
    y -= line.size >= 14 ? 22 : line.size >= 11 ? 18 : 15;
  }
  const streamBody = ops.join("\n");

  const objects = [
    "1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n",
    "2 0 obj\n<< /Type /Pages /Kids [3 0 R] /Count 1 >>\nendobj\n",
    "3 0 obj\n<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Resources << /Font << /F1 4 0 R /F2 5 0 R >> >> /Contents 6 0 R >>\nendobj\n",
    "4 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>\nendobj\n",
    "5 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold /Encoding /WinAnsiEncoding >>\nendobj\n",
    `6 0 obj\n<< /Length ${streamBody.length} >>\nstream\n${streamBody}\nendstream\nendobj\n`,
  ];

  let pdf = "%PDF-1.4\n";
  const offsets = [0];
  for (const obj of objects) {
    offsets.push(pdf.length);
    pdf += obj;
  }
  const xrefStart = pdf.length;
  pdf += `xref\n0 ${objects.length + 1}\n0000000000 65535 f \n`;
  for (let i = 1; i <= objects.length; i += 1) {
    pdf += `${String(offsets[i]).padStart(10, "0")} 00000 n \n`;
  }
  pdf += `trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\nstartxref\n${xrefStart}\n%%EOF\n`;

  return new TextEncoder().encode(pdf);
}

export function downloadOrderReceiptPdf(receiptPayload) {
  const bytes = buildOrderReceiptPdfBytes(receiptPayload);
  const blob = new Blob([bytes], { type: "application/pdf" });
  const url = URL.createObjectURL(blob);
  const a = document.createElement("a");
  const safeNo = String(receiptPayload?.order?.order_number || "DEMO").replace(/[^a-zA-Z0-9_-]/g, "_");
  a.href = url;
  a.download = `SNEAKIN-DEMO-Receipt-${safeNo}.pdf`;
  document.body.appendChild(a);
  a.click();
  a.remove();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}
