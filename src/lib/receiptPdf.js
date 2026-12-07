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
 * Generates a valid, self-contained binary PDF 1.4 receipt or GST tax invoice
 * preserving immutable snapshot details from server invoices/order_items rows.
 */
export function buildOrderReceiptPdfBytes({ order = {}, items = [], shipAddr = null, shipments = [], invoice = null } = {}) {
  const isDemo = invoice ? Boolean(invoice.is_demo_invoice) : order.is_demo_order !== false;
  const invNumber = invoice?.invoice_number || null;
  const headerBanner = isDemo
    ? "ACADEMIC DEMONSTRATION ORDER RECEIPT (NOT A TAX INVOICE)"
    : invoice?.issuer_gstin
      ? "TAX INVOICE (GST REGISTERED SUPPLY)"
      : "COMMERCIAL SUPPLY INVOICE";

  const invoiceLines = invoice?.invoice_items?.length ? invoice.invoice_items : null;

  const lines = [
    { text: invoice?.issuer_name || "SNEAKIN - BEST OR NOTHING", size: 14, bold: true },
    ...(invoice?.seller_address_snapshot ? [{ text: `Seller Address: ${invoice.seller_address_snapshot}`, size: 8 }] : []),
    { text: headerBanner, size: 10, bold: true },
    { text: "--------------------------------------------------------------------------------", size: 9 },
    ...(invNumber ? [{ text: `Invoice Number: ${invNumber}  |  Place of Supply: ${invoice.place_of_supply_state || order.place_of_supply_state || "-"}`, size: 9, bold: true }] : []),
    { text: `Order Number: ${order.order_number || invoice?.order_number || "ORDER"}`, size: 10, bold: true },
    { text: `Date: ${(invoice?.issued_at || order.created_at) ? new Date(invoice?.issued_at || order.created_at).toISOString().slice(0, 16).replace("T", " ") + " UTC" : "N/A"}`, size: 9 },
    ...(order.order_status ? [{ text: `Order Status: ${String(order.order_status).toUpperCase()}  |  Payment: ${String(order.payment_status || "pending").toUpperCase()}`, size: 9 }] : []),
    ...(invoice?.issuer_gstin ? [{ text: `Seller GSTIN: ${invoice.issuer_gstin}${invoice.customer_gstin ? `  |  Buyer GSTIN: ${invoice.customer_gstin}` : ""}`, size: 9 }] : []),
    ...(shipments?.[0]?.carrier ? [{ text: `Shipment: ${shipments[0].carrier} (${shipments[0].status || "scheduled"})${shipments[0].awb_number ? ` AWB: ${shipments[0].awb_number}` : ""}`, size: 9 }] : []),
    ...(shipAddr
      ? [
          {
            text: `Deliver To: ${shipAddr.recipient_name || invoice?.buyer_name_snapshot || "Customer"}, ${shipAddr.line1 || ""}, ${shipAddr.city || ""}, ${shipAddr.state || ""} - ${shipAddr.pincode || ""}`,
            size: 9,
          },
        ]
      : invoice?.buyer_name_snapshot
        ? [{ text: `Billed To: ${invoice.buyer_name_snapshot}`, size: 9 }]
        : []),
    { text: "--------------------------------------------------------------------------------", size: 9 },
    { text: "ITEMS & TAX SNAPSHOT", size: 10, bold: true },
    ...(invoiceLines
      ? invoiceLines.map((ii) => ({
          text: `- ${ii.description_snapshot} [HSN ${ii.hsn_snapshot}] x ${ii.qty} | Taxable ${formatRs(ii.taxable_paise)} | Total ${formatRs(ii.line_total_paise)}`,
          size: 8,
        }))
      : items.length > 0
        ? items.map((oi) => ({
            text: `- ${oi.product_title_snapshot || "Sneaker"} (${oi.variant_label_snapshot || "Standard"}) x ${oi.qty || 1} : ${formatRs(oi.line_total_paise)}`,
            size: 9,
          }))
        : [{ text: "- No line items recorded", size: 9 }]),
    { text: "--------------------------------------------------------------------------------", size: 9 },
    { text: `Taxable / Subtotal: ${formatRs(invoice?.subtotal_paise ?? order.subtotal_paise)}`, size: 9 },
    ...((invoice?.discount_paise ?? order.discount_paise) > 0 ? [{ text: `Discount: -${formatRs(invoice?.discount_paise ?? order.discount_paise)}`, size: 9 }] : []),
    ...((invoice?.shipping_paise ?? order.shipping_paise) > 0 ? [{ text: `Shipping: ${formatRs(invoice?.shipping_paise ?? order.shipping_paise)}`, size: 9 }] : []),
    ...(Number(invoice?.cgst_total_paise || 0) > 0 || Number(invoice?.sgst_total_paise || 0) > 0
      ? [{ text: `CGST: ${formatRs(invoice.cgst_total_paise)}  |  SGST: ${formatRs(invoice.sgst_total_paise)}`, size: 9 }]
      : []),
    ...(Number(invoice?.igst_total_paise || 0) > 0 ? [{ text: `IGST: ${formatRs(invoice.igst_total_paise)}`, size: 9 }] : []),
    { text: `Total Tax (GST): ${formatRs(invoice?.tax_paise ?? order.tax_paise)}`, size: 9 },
    { text: `Grand Total: ${formatRs(invoice?.total_paise ?? order.total_paise)}`, size: 11, bold: true },
    { text: "--------------------------------------------------------------------------------", size: 9 },
    {
      text: isDemo
        ? "Notice: All transactions, payments, and shipping milestones in this academic demo build are simulated."
        : "Computer-generated invoice preserving historical pricing and GST snapshot at time of payment.",
      size: 8,
    },
  ];

  let y = 760;
  const ops = [];
  for (const line of lines) {
    if (y < 48) break;
    const font = line.bold ? "/F2" : "/F1";
    ops.push(`BT ${font} ${line.size} Tf 44 ${y} Td (${asciiSafe(line.text)}) Tj ET`);
    y -= line.size >= 14 ? 20 : line.size >= 11 ? 18 : 14;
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
  const safeNo = String(
    receiptPayload?.invoice?.invoice_number || receiptPayload?.order?.order_number || "DEMO"
  ).replace(/[^a-zA-Z0-9_-]/g, "_");
  a.href = url;
  a.download = `SNEAKIN-${receiptPayload?.invoice && !receiptPayload.invoice.is_demo_invoice ? "Invoice" : "DEMO-Receipt"}-${safeNo}.pdf`;
  document.body.appendChild(a);
  a.click();
  a.remove();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}
