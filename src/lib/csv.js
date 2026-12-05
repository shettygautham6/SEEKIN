/**
 * Spreadsheet-safe CSV export and RFC-4180-compatible CSV parser.
 * Neutralizes Excel/Google Sheets formula injection (=, +, -, @, \t, \r) by prefixing an apostrophe.
 */

const FORMULA_TRIGGER = /^[=+\-@\t\r]/;

export function sanitizeCsvCell(value) {
  if (value === null || value === undefined) return "";
  const raw = String(value);
  const neutralized = FORMULA_TRIGGER.test(raw) ? `'${raw}` : raw;
  const escaped = neutralized.replace(/"/g, '""');
  if (/[",\n\r]/.test(escaped) || FORMULA_TRIGGER.test(raw)) {
    return `"${escaped}"`;
  }
  return escaped;
}

export function toSafeCsv(headers, rows) {
  const headerLine = headers.map((h) => sanitizeCsvCell(h)).join(",");
  const dataLines = rows.map((row) =>
    headers.map((key) => sanitizeCsvCell(row[key])).join(",")
  );
  return [headerLine, ...dataLines].join("\r\n");
}

export function downloadSafeCsv(filename, headers, rows) {
  const csv = toSafeCsv(headers, rows);
  const blob = new Blob([csv], { type: "text/csv;charset=utf-8;" });
  const url = URL.createObjectURL(blob);
  const link = document.createElement("a");
  link.href = url;
  link.download = filename;
  document.body.appendChild(link);
  link.click();
  document.body.removeChild(link);
  URL.revokeObjectURL(url);
}

export function parseCsvText(text) {
  const rows = [];
  let row = [];
  let cell = "";
  let inQuotes = false;

  for (let i = 0; i < text.length; i += 1) {
    const ch = text[i];
    const next = text[i + 1];
    if (inQuotes) {
      if (ch === '"' && next === '"') {
        cell += '"';
        i += 1;
      } else if (ch === '"') {
        inQuotes = false;
      } else {
        cell += ch;
      }
    } else if (ch === '"') {
      inQuotes = true;
    } else if (ch === ",") {
      row.push(cell.trim());
      cell = "";
    } else if (ch === "\n" || ch === "\r") {
      if (ch === "\r" && next === "\n") i += 1;
      row.push(cell.trim());
      if (row.some((c) => c !== "")) rows.push(row);
      row = [];
      cell = "";
    } else {
      cell += ch;
    }
  }
  row.push(cell.trim());
  if (row.some((c) => c !== "")) rows.push(row);

  if (rows.length === 0) return { headers: [], records: [] };
  const headers = rows[0].map((h) => h.toLowerCase());
  const records = rows.slice(1).map((vals, idx) => {
    const obj = { _rowNumber: idx + 2 };
    headers.forEach((h, colIdx) => {
      obj[h] = vals[colIdx] ?? "";
    });
    return obj;
  });
  return { headers, records };
}
