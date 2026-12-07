import { describe, expect, it } from "vitest";
import {
  PROTECTED_OWNER_PERMS,
  evaluateEffectivePermissions,
  filterStaffNavItems,
  isStaffEligibleRole,
  mapStaffStatusTone,
  maskEmail,
  maskPhone,
} from "@/lib/staffHelpers.js";

describe("Phase 3 Staff RBAC & Override Evaluation", () => {
  it("explicit DENY overrides role ALLOW, and suspended/inactive staff lose all permissions", () => {
    const activeSet = evaluateEffectivePermissions({
      profileActive: true,
      staffStatus: "active",
      isOwner: false,
      rolePermissions: ["orders:read", "orders:process", "orders:pack"],
      overrides: [
        { code: "orders:pack", effect: "deny" },
        { code: "shipments:read", effect: "allow" },
        // Protected owner-only overrides must never grant access to non-owners
        { code: "finance:verify_payment", effect: "allow" },
        { code: "governance:manage", effect: "allow" },
      ],
    });

    expect(activeSet.has("orders:read")).toBe(true);
    expect(activeSet.has("orders:process")).toBe(true);
    expect(activeSet.has("orders:pack")).toBe(false);
    expect(activeSet.has("shipments:read")).toBe(true);
    expect(activeSet.has("finance:verify_payment")).toBe(false);
    expect(activeSet.has("governance:manage")).toBe(false);

    const suspendedSet = evaluateEffectivePermissions({
      profileActive: true,
      staffStatus: "suspended",
      isOwner: false,
      rolePermissions: ["orders:read", "dashboard:read"],
      overrides: [{ code: "orders:read", effect: "allow" }],
    });
    expect(suspendedSet.size).toBe(0);
  });

  it("blocks owner-only locks in PROTECTED_OWNER_PERMS and evaluates staff eligibility cleanly", () => {
    expect(PROTECTED_OWNER_PERMS.has("finance:verify_payment")).toBe(true);
    expect(PROTECTED_OWNER_PERMS.has("finance:refund")).toBe(true);
    expect(PROTECTED_OWNER_PERMS.has("staff:manage")).toBe(true);

    expect(isStaffEligibleRole(["customer"])).toBe(false);
    expect(isStaffEligibleRole(["seller"])).toBe(false);
    expect(isStaffEligibleRole(["staff_orders"])).toBe(true);
    expect(isStaffEligibleRole(["shipping_coordinator"])).toBe(true);
    expect(isStaffEligibleRole(["owner"])).toBe(true);
  });

  it("filters staff navigation items by permission and masks customer contact PII", () => {
    const nav = [
      { to: "/staff/dashboard", perm: "dashboard:read" },
      { to: "/staff/orders", perm: "orders:read" },
      { to: "/staff/shipments", anyPerms: ["shipments:read", "returns:read"] },
      { to: "/staff/notifications" },
    ];
    const allowed = new Set(["dashboard:read", "returns:read"]);
    const visible = filterStaffNavItems(nav, (p) => allowed.has(p));
    expect(visible.map((v) => v.to)).toEqual([
      "/staff/dashboard",
      "/staff/shipments",
      "/staff/notifications",
    ]);

    expect(maskEmail("ananya.sharma@example.com")).toBe("an***@example.com");
    expect(maskPhone("9876543210")).toBe("******3210");
    expect(mapStaffStatusTone("suspended")).toBe("danger");
    expect(mapStaffStatusTone("active")).toBe("success");
  });
});
