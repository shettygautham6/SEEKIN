import { useMemo, useState } from "react";
import { useQuery } from "@tanstack/react-query";
import { Link } from "react-router-dom";
import { Download } from "lucide-react";
import { Bar, BarChart, CartesianGrid, ResponsiveContainer, Tooltip, XAxis, YAxis } from "recharts";
import { Badge, Button, Card, ErrorState, PageHeader, Select } from "../../../components/ui/Primitives.jsx";
import { requireClient, runQuery } from "../../../services/adminApi.js";
import { formatInrFromPaise, paiseToInr } from "../../../lib/money.js";
import { downloadSafeCsv } from "../../../lib/csv.js";
import { useAuth } from "../../../app/AuthContext.jsx";

export function DashboardPage() {
  const auth = useAuth();
  const [rangeDays, setRangeDays] = useState("30");

  const dashQuery = useQuery({
    queryKey: ["admin-dashboard", rangeDays],
    queryFn: async () => {
      const sb = requireClient();
      const sinceIso = new Date(Date.now() - Number(rangeDays) * 86400 * 1000).toISOString();
      const [orders, orderItems, refunds, expenses, balances, returns, payments] = await Promise.all([
        runQuery(sb.from("orders").select("*").gte("created_at", sinceIso).order("created_at", { ascending: false })),
        runQuery(sb.from("order_items").select("*").gte("created_at", sinceIso)),
        runQuery(sb.from("refunds").select("*").eq("status", "recorded").gte("created_at", sinceIso)),
        runQuery(sb.from("expenses").select("*")),
        runQuery(sb.from("inventory_balances").select("on_hand_qty, reserved_qty, low_stock_threshold, variants(sku)")),
        runQuery(sb.from("returns").select("id, status")),
        runQuery(sb.from("payment_records").select("method, amount_paise, status")),
      ]);
      return { orders, orderItems, refunds, expenses, balances, returns, payments };
    },
  });

  const metrics = useMemo(() => {
    if (!dashQuery.data) return null;
    const { orders, orderItems, refunds, expenses, balances, returns, payments } = dashQuery.data;

    // §6A Revenue Guard: Exclude cancelled AND unpaid pending_payment orders from confirmed GMV/sales
    const confirmedOrders = orders.filter(
      (o) => o.order_status !== "cancelled" && o.order_status !== "pending_payment"
    );
    const pendingPaymentOrders = orders.filter((o) => o.order_status === "pending_payment");
    const pendingVerificationPaise = pendingPaymentOrders.reduce((acc, o) => acc + o.total_paise, 0);

    const confirmedIds = new Set(confirmedOrders.map((o) => o.id));
    const confirmedItems = orderItems.filter((oi) => confirmedIds.has(oi.order_id));

    const gmvPaise = confirmedOrders.reduce((acc, o) => acc + o.total_paise, 0);
    const liveOnlyGmvPaise = confirmedOrders
      .filter((o) => !o.is_demo_order)
      .reduce((acc, o) => acc + o.total_paise, 0);
    const refundPaise = refunds.reduce((acc, r) => acc + r.amount_paise, 0);
    const netSalesPaise = gmvPaise - refundPaise;

    // Platform revenue excludes third-party seller gross minus commission (if any)
    const sellerGrossPaise = confirmedItems
      .filter((oi) => oi.seller_id)
      .reduce((acc, oi) => acc + oi.line_total_paise, 0);
    const platformRevenuePaise = netSalesPaise - sellerGrossPaise;

    const allItemsHaveCost = confirmedItems.length > 0 && confirmedItems.every((oi) => oi.cost_basis_paise !== null);
    const cogsPaise = confirmedItems.reduce((acc, oi) => acc + (oi.cost_basis_paise || 0) * oi.qty, 0);
    const expensesPaise = expenses.reduce((acc, e) => acc + e.amount_paise, 0);
    const estimatedProfitPaise = allItemsHaveCost ? netSalesPaise - cogsPaise - expensesPaise : null;

    const lowStockCount = balances.filter((b) => b.on_hand_qty - b.reserved_qty <= b.low_stock_threshold).length;
    const pendingOrdersCount = orders.filter((o) => ["pending_payment", "confirmed", "processing"].includes(o.order_status)).length;
    const pendingReturnsCount = returns.filter((r) => ["requested", "approved", "received"].includes(r.status)).length;

    // Bestsellers chart data (confirmed non-cancelled/non-pending_payment items)
    const skuMap = new Map();
    for (const oi of confirmedItems) {
      const prev = skuMap.get(oi.sku_snapshot) || { sku: oi.sku_snapshot, qty: 0, revenueInr: 0 };
      prev.qty += oi.qty;
      prev.revenueInr += paiseToInr(oi.line_total_paise);
      skuMap.set(oi.sku_snapshot, prev);
    }

    // Payment method breakdown: count verified/collected payments only (exclude pending/rejected)
    const payMap = new Map();
    for (const p of payments) {
      if (!["captured", "cod_collected"].includes(p.status)) continue;
      const prev = payMap.get(p.method) || { method: p.method, totalPaise: 0 };
      prev.totalPaise += p.amount_paise;
      payMap.set(p.method, prev);
    }

    return {
      orderCount: confirmedOrders.length,
      pendingPaymentCount: pendingPaymentOrders.length,
      pendingVerificationPaise,
      gmvPaise,
      liveOnlyGmvPaise,
      refundPaise,
      netSalesPaise,
      platformRevenuePaise,
      estimatedProfitPaise,
      allItemsHaveCost,
      lowStockCount,
      pendingOrdersCount,
      pendingReturnsCount,
      bestsellers: Array.from(skuMap.values()).sort((a, b) => b.revenueInr - a.revenueInr || a.sku.localeCompare(b.sku)).slice(0, 6),
      paymentBreakdown: Array.from(payMap.values()),
    };
  }, [dashQuery.data]);

  if (dashQuery.isLoading) return <p className="text-sm text-[var(--muted-text)]">Loading reconciled dashboard...</p>;
  if (dashQuery.isError) return <ErrorState message={dashQuery.error.message} onRetry={dashQuery.refetch} />;

  const { orders } = dashQuery.data;

  function exportOrdersCsv() {
    downloadSafeCsv(
      `seekin-orders-${rangeDays}d.csv`,
      ["order_number", "channel", "order_status", "payment_status", "total_inr", "tax_inr", "created_at"],
      orders.map((o) => ({
        order_number: o.order_number,
        channel: o.channel,
        order_status: o.order_status,
        payment_status: o.payment_status,
        total_inr: paiseToInr(o.total_paise),
        tax_inr: paiseToInr(o.tax_paise),
        created_at: o.created_at,
      }))
    );
  }

  return (
    <div className="space-y-6">
      <PageHeader
        breadcrumb="Module B • Dashboard & Reporting"
        title="Executive Overview & Reconciled Reports"
        description="Timezone: Asia/Kolkata (IST). Cancelled orders excluded from GMV. Profit displays only when all sold items have cost snapshots."
        actions={
          <>
            <Select id="dash-range" aria-label="Reporting period" value={rangeDays} onChange={(e) => setRangeDays(e.target.value)}>
              <option value="7">Last 7 Days</option>
              <option value="30">Last 30 Days</option>
              <option value="90">Last 90 Days</option>
              <option value="180">Last 180 Days</option>
            </Select>
            <Button variant="secondary" onClick={exportOrdersCsv}>
              <Download className="h-4 w-4" aria-hidden="true" /> Export Orders CSV
            </Button>
          </>
        }
      />

      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <Card>
          <p className="text-xs font-semibold uppercase text-[var(--muted-text)]">Confirmed GMV (Excl. Pending)</p>
          <p className="mt-2 font-display text-3xl font-bold tabular-nums">{formatInrFromPaise(metrics.gmvPaise)}</p>
          <p className="mt-1 text-xs text-[var(--muted-text)]">
            {metrics.orderCount} confirmed • Live non-demo: {formatInrFromPaise(metrics.liveOnlyGmvPaise)}
          </p>
        </Card>
        <Card>
          <p className="text-xs font-semibold uppercase text-[var(--muted-text)]">Net Sales (Less Refunds)</p>
          <p className="mt-2 font-display text-3xl font-bold tabular-nums">{formatInrFromPaise(metrics.netSalesPaise)}</p>
          <p className="mt-1 text-xs text-[var(--muted-text)]">Refunds: {formatInrFromPaise(metrics.refundPaise)}</p>
        </Card>
        <Card>
          <p className="text-xs font-semibold uppercase text-[var(--muted-text)]">Platform Revenue</p>
          <p className="mt-2 font-display text-3xl font-bold tabular-nums">{formatInrFromPaise(metrics.platformRevenuePaise)}</p>
          <p className="mt-1 text-xs text-[var(--muted-text)]">Excludes seller gross pass-through</p>
        </Card>
        <Card>
          <p className="text-xs font-semibold uppercase text-[var(--muted-text)]">Pending Verification (Excluded)</p>
          <p className="mt-2 font-display text-3xl font-bold tabular-nums text-[var(--warning)]">
            {formatInrFromPaise(metrics.pendingVerificationPaise)}
          </p>
          <p className="mt-1 text-xs text-[var(--muted-text)]">
            {metrics.pendingPaymentCount} awaiting UPI verification
          </p>
        </Card>
      </div>

      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <Card>
          <p className="text-xs font-semibold uppercase text-[var(--muted-text)]">Profit (Costed Orders)</p>
          <p className="mt-1 text-xl font-bold tabular-nums">
            {metrics.estimatedProfitPaise !== null ? formatInrFromPaise(metrics.estimatedProfitPaise) : "Cost incomplete"}
          </p>
          <p className="mt-1 text-[11px] text-[var(--muted-text)]">
            {metrics.allItemsHaveCost ? "Net sales minus COGS & expenses" : "Missing cost basis on one or more items"}
          </p>
        </Card>
        <Card>
          <p className="text-xs font-semibold uppercase text-[var(--muted-text)]">Low Stock Alerts</p>
          <p className="mt-1 text-2xl font-bold">{metrics.lowStockCount}</p>
          {auth.can("inventory:read") && <Link to="/admin/inventory" className="inline-flex min-h-11 items-center text-sm font-semibold underline">Review inventory</Link>}
        </Card>
        <Card>
          <p className="text-xs font-semibold uppercase text-[var(--muted-text)]">Pending Orders / Returns</p>
          <p className="mt-1 text-2xl font-bold">{metrics.pendingOrdersCount} / {metrics.pendingReturnsCount}</p>
          {auth.can("orders:read") && <Link to="/admin/orders" className="inline-flex min-h-11 items-center text-sm font-semibold underline">Review orders</Link>}
        </Card>
        <Card>
          <p className="text-xs font-semibold uppercase text-[var(--muted-text)]">Traffic, Conversion & Abandoned Carts</p>
          <div className="mt-2 flex items-center gap-2">
            <Badge tone="warning">Not collected</Badge>
            <span className="text-xs text-[var(--muted-text)]">Analytics events deferred</span>
          </div>
        </Card>
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <Card title="Bestsellers by SKU Revenue (INR)">
          {metrics.bestsellers.length === 0 ? (
            <p className="text-xs text-[var(--muted-text)]">No order items in selected date range.</p>
          ) : (
            <div className="h-64 w-full">
              <ResponsiveContainer width="100%" height="100%">
                <BarChart data={metrics.bestsellers}>
                  <CartesianGrid strokeDasharray="3 3" stroke="var(--subtle-border)" />
                  <XAxis dataKey="sku" tick={{ fontSize: 11 }} />
                  <YAxis tick={{ fontSize: 11 }} />
                  <Tooltip />
                  <Bar dataKey="revenueInr" fill="#B51E58" radius={[6, 6, 0, 0]} />
                </BarChart>
              </ResponsiveContainer>
            </div>
          )}
        </Card>

        <Card title="Payment Method Breakdown">
          <ul className="divide-y divide-[var(--subtle-border)] text-sm">
            {metrics.paymentBreakdown.map((pm) => (
              <li key={pm.method} className="py-3 flex justify-between">
                <span className="font-mono text-xs">{pm.method}</span>
                <span className="font-semibold tabular-nums">{formatInrFromPaise(pm.totalPaise)}</span>
              </li>
            ))}
          </ul>
        </Card>
      </div>
    </div>
  );
}
