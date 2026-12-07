import { useMemo, useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Archive, ArrowDown, ArrowUp, Download, Image as ImageIcon, Plus, Trash2, Upload } from "lucide-react";
import {
  Badge,
  Button,
  Card,
  ConfirmDialog,
  EmptyState,
  ErrorState,
  Input,
  Modal,
  PageHeader,
  Select,
} from "../../../components/ui/Primitives.jsx";
import {
  callRpc,
  getPublicMediaUrl,
  removeProductMediaObject,
  requireClient,
  runQuery,
  uploadProductMediaFile,
} from "../../../services/adminApi.js";
import { formatInrFromPaise, inrToPaise, paiseToInr } from "../../../lib/money.js";
import { downloadSafeCsv, parseCsvText } from "../../../lib/csv.js";
import { brandSchema, categorySchema, productVariantSchema } from "../../../lib/validators.js";
import { useAuth } from "../../../app/AuthContext.jsx";

export function CataloguePage() {
  const auth = useAuth();
  const qc = useQueryClient();
  const [tab, setTab] = useState("products");
  const [search, setSearch] = useState("");
  const [statusFilter, setStatusFilter] = useState("all");
  const [opError, setOpError] = useState("");
  const [editingProduct, setEditingProduct] = useState(null);
  const [archiveTarget, setArchiveTarget] = useState(null);
  const [mediaProductId, setMediaProductId] = useState("");
  const [mediaFilterProductId, setMediaFilterProductId] = useState("all");
  const [mediaKind, setMediaKind] = useState("auto");
  const [pendingModalFile, setPendingModalFile] = useState(null);
  const [modalUploading, setModalUploading] = useState(false);

  // Brand & Category form state
  const [brandForm, setBrandForm] = useState({ name: "", slug: "", is_own_brand: false });
  const [catForm, setCatForm] = useState({ name: "", slug: "", department: "men", parent_id: "" });

  // Bulk import preview state
  const [importFilename, setImportFilename] = useState("");
  const [importPreview, setImportPreview] = useState(null);

  const catQuery = useQuery({
    queryKey: ["admin-catalogue"],
    queryFn: async () => {
      const sb = requireClient();
      const [products, variants, brands, categories, productTypes, activities, taxClasses, sizeCharts, media] =
        await Promise.all([
          runQuery(sb.from("products").select("*, brands(name), product_types(name, slug, requires_shoe_size)").order("created_at", { ascending: false })),
          runQuery(sb.from("variants").select("*").order("sku")),
          runQuery(sb.from("brands").select("*").order("name")),
          runQuery(sb.from("categories").select("*").order("sort_order")),
          runQuery(sb.from("product_types").select("*").order("name")),
          runQuery(sb.from("activities").select("*").order("name")),
          runQuery(sb.from("tax_classes").select("*").order("code")),
          runQuery(sb.from("size_charts").select("*").order("name")),
          runQuery(sb.from("product_media").select("*").order("sort_order")),
        ]);
      return { products, variants, brands, categories, productTypes, activities, taxClasses, sizeCharts, media };
    },
  });

  async function uploadAndAttachMedia(productId, file, forcedType = "auto") {
    const storagePath = await uploadProductMediaFile(productId, file);
    const sb = requireClient();
    const existingCount = (catQuery.data?.media || []).filter((m) => m.product_id === productId).length;
    const isModel = /\.(glb|gltf)$/i.test(file.name) || file.type.startsWith("model/");
    const resolvedType =
      forcedType && forcedType !== "auto"
        ? forcedType
        : isModel
          ? "model_3d"
          : file.type.startsWith("video/")
            ? "video"
            : "image";
    await runQuery(
      sb.from("product_media").insert({
        product_id: productId,
        media_type: resolvedType,
        storage_bucket: "product-media",
        storage_path: storagePath,
        alt_text: file.name.replace(/\.[^.]+$/, ""),
        is_primary: resolvedType === "image" && existingCount === 0,
        sort_order: existingCount,
      })
    );
  }

  const saveProductMutation = useMutation({
    mutationFn: async ({ payload, photoFile }) => {
      const savedProductId = await callRpc("admin_upsert_product_bundle", { p_payload: payload });
      if (photoFile && savedProductId) {
        await uploadAndAttachMedia(savedProductId, photoFile);
      }
      return savedProductId;
    },
    onSuccess: () => {
      setOpError("");
      setEditingProduct(null);
      setPendingModalFile(null);
      qc.invalidateQueries({ queryKey: ["admin-catalogue"] });
    },
    onError: (err) => setOpError(err.message),
  });

  const archiveMutation = useMutation({
    mutationFn: async (productId) => {
      const sb = requireClient();
      return runQuery(sb.from("products").update({ listing_status: "archived" }).eq("id", productId));
    },
    onSuccess: () => {
      setArchiveTarget(null);
      qc.invalidateQueries({ queryKey: ["admin-catalogue"] });
    },
    onError: (err) => {
      setOpError(err.message);
      setArchiveTarget(null);
    },
  });

  const createBrandMutation = useMutation({
    mutationFn: async (values) => {
      const parsed = brandSchema.parse(values);
      const sb = requireClient();
      return runQuery(sb.from("brands").insert(parsed));
    },
    onSuccess: () => {
      setBrandForm({ name: "", slug: "", is_own_brand: false });
      setOpError("");
      qc.invalidateQueries({ queryKey: ["admin-catalogue"] });
    },
    onError: (err) => setOpError(err.message),
  });

  const createCategoryMutation = useMutation({
    mutationFn: async (values) => {
      const parsed = categorySchema.parse({ ...values, parent_id: values.parent_id || null });
      const sb = requireClient();
      return runQuery(sb.from("categories").insert(parsed));
    },
    onSuccess: () => {
      setCatForm({ name: "", slug: "", department: "men", parent_id: "" });
      setOpError("");
      qc.invalidateQueries({ queryKey: ["admin-catalogue"] });
    },
    onError: (err) => setOpError(err.message),
  });

  const commitImportMutation = useMutation({
    mutationFn: ({ filename, rows }) => callRpc("admin_commit_import_batch", { p_filename: filename, p_rows: rows }),
    onSuccess: () => {
      setOpError("");
      setImportPreview(null);
      setImportFilename("");
      qc.invalidateQueries({ queryKey: ["admin-catalogue"] });
    },
    onError: (err) => setOpError(err.message),
  });

  const mediaByProduct = useMemo(() => {
    const grouped = new Map();
    for (const item of catQuery.data?.media || []) {
      if (!grouped.has(item.product_id)) grouped.set(item.product_id, []);
      grouped.get(item.product_id).push(item);
    }
    for (const list of grouped.values()) {
      list.sort((a, b) => Number(b.is_primary) - Number(a.is_primary) || (a.sort_order ?? 0) - (b.sort_order ?? 0));
    }
    return grouped;
  }, [catQuery.data]);

  const productTitleMap = useMemo(() => {
    const map = new Map();
    for (const p of catQuery.data?.products || []) map.set(p.id, p.title);
    return map;
  }, [catQuery.data]);

  function resolveProductPhoto(product) {
    const items = mediaByProduct.get(product.id) || [];
    const primary = items[0];
    if (primary) {
      return {
        src: getPublicMediaUrl(primary.storage_path),
        alt: primary.alt_text || product.title,
        count: items.length,
        isFallback: false,
      };
    }
    const knownTypes = new Set(["sneakers", "shoes", "sandals", "t-shirts", "accessories"]);
    const typeSlug = knownTypes.has(product.product_types?.slug) ? product.product_types.slug : "sneakers";
    return {
      src: `/demo-assets/${typeSlug}-obsidian.svg`,
      alt: product.title,
      count: 0,
      isFallback: true,
    };
  }

  const filteredProducts = useMemo(() => {
    const list = catQuery.data?.products || [];
    return list.filter((p) => {
      const matchesStatus = statusFilter === "all" || p.listing_status === statusFilter;
      const q = search.trim().toLowerCase();
      const matchesQ =
        !q ||
        p.title.toLowerCase().includes(q) ||
        p.slug.toLowerCase().includes(q) ||
        (p.brands?.name || "").toLowerCase().includes(q);
      return matchesStatus && matchesQ;
    });
  }, [catQuery.data, search, statusFilter]);

  if (catQuery.isLoading) return <p className="text-sm text-[var(--muted-text)]">Loading catalogue...</p>;
  if (catQuery.isError) return <ErrorState message={catQuery.error.message} onRetry={catQuery.refetch} />;

  const { products, variants, brands, categories, productTypes, taxClasses, sizeCharts, media } = catQuery.data;

  function openNewProductModal() {
    setOpError("");
    setPendingModalFile(null);
    setEditingProduct({
      id: "",
      title: "",
      slug: "",
      subtitle: "",
      description: "",
      brand_id: brands[0]?.id || "",
      product_type_id: productTypes[0]?.id || "",
      department: "men",
      ownership_mode: "own_brand",
      tax_class_id: taxClasses[0]?.id || "",
      size_chart_id: sizeCharts[0]?.id || "",
      material: "",
      listing_status: "draft",
      seo_title: "",
      seo_description: "",
      variants: [
        {
          id: "",
          sku: "",
          barcode: "",
          size_label: "UK 8",
          size_system: "UK",
          color_name: "Obsidian",
          color_hex: "#161616",
          mrp_inr: 4999,
          selling_price_inr: 4499,
          cost_inr: 2200,
          is_active: true,
        },
      ],
    });
  }

  function openEditProductModal(product) {
    setOpError("");
    setPendingModalFile(null);
    const prodVars = variants.filter((v) => v.product_id === product.id);
    setEditingProduct({
      ...product,
      variants: prodVars.map((v) => ({
        id: v.id,
        sku: v.sku,
        barcode: v.barcode || "",
        size_label: v.size_label || "",
        size_system: v.size_system || "ONE_SIZE",
        color_name: v.color_name,
        color_hex: v.color_hex,
        mrp_inr: paiseToInr(v.mrp_paise),
        selling_price_inr: paiseToInr(v.selling_price_paise),
        cost_inr: v.cost_paise !== null ? paiseToInr(v.cost_paise) : "",
        is_active: v.is_active,
      })),
    });
  }

  function handleSaveProduct(e) {
    e.preventDefault();
    setOpError("");
    try {
      const pType = productTypes.find((pt) => pt.id === editingProduct.product_type_id);
      const formattedVariants = editingProduct.variants.map((raw) => {
        const parsed = productVariantSchema.parse(raw);
        if (pType?.requires_shoe_size && !parsed.size_label) {
          throw new Error(`Product type '${pType.name}' requires a size label on SKU ${parsed.sku}`);
        }
        const canonicalKey = `${parsed.size_label || "ONE_SIZE"}|${parsed.color_name}`;
        return {
          id: parsed.id || undefined,
          sku: parsed.sku,
          barcode: parsed.barcode || null,
          canonical_option_key: canonicalKey,
          size_label: parsed.size_label || null,
          size_system: parsed.size_system || null,
          color_name: parsed.color_name,
          color_hex: parsed.color_hex,
          mrp_paise: inrToPaise(parsed.mrp_inr),
          selling_price_paise: inrToPaise(parsed.selling_price_inr),
          cost_paise: parsed.cost_inr === "" ? null : inrToPaise(parsed.cost_inr),
          is_active: parsed.is_active,
        };
      });

      saveProductMutation.mutate({
        payload: {
          ...editingProduct,
          variants: formattedVariants,
        },
        photoFile: editingProduct.id ? null : pendingModalFile,
      });
    } catch (err) {
      setOpError(err.message);
    }
  }

  async function handleCsvUpload(file) {
    if (!file) return;
    setOpError("");
    const text = await file.text();
    const { records } = parseCsvText(text);
    const existingSkus = new Set(variants.map((v) => v.sku.toLowerCase()));
    const seenSkus = new Set();

    const validated = records.map((rec) => {
      const errors = [];
      const brand = brands.find((b) => b.slug === rec.brand_slug || b.name.toLowerCase() === (rec.brand_slug || "").toLowerCase());
      const pType = productTypes.find((pt) => pt.slug === rec.product_type_slug);
      if (!rec.slug) errors.push("Missing slug");
      if (!rec.title) errors.push("Missing title");
      if (!brand) errors.push(`Unknown brand '${rec.brand_slug}'`);
      if (!pType) errors.push(`Unknown product_type '${rec.product_type_slug}'`);
      if (!rec.sku) errors.push("Missing sku");
      if (rec.sku && (existingSkus.has(rec.sku.toLowerCase()) || seenSkus.has(rec.sku.toLowerCase()))) {
        errors.push(`Duplicate SKU '${rec.sku}'`);
      }
      if (rec.sku) seenSkus.add(rec.sku.toLowerCase());

      const mrp = Number(rec.mrp_inr);
      const sell = Number(rec.selling_price_inr);
      if (!Number.isFinite(mrp) || mrp <= 0) errors.push("Invalid mrp_inr");
      if (!Number.isFinite(sell) || sell <= 0 || sell > mrp) errors.push("selling_price_inr must be > 0 and <= mrp_inr");
      if (pType?.requires_shoe_size && !rec.size_label) errors.push("Shoe size_label required");

      return {
        rowNumber: rec._rowNumber,
        raw: rec,
        errors,
        payload:
          errors.length === 0
            ? {
                slug: rec.slug,
                title: rec.title,
                description: rec.description || `${rec.title} synthetic catalogue import`,
                brand_id: brand.id,
                product_type_id: pType.id,
                department: rec.department || "men",
                ownership_mode: "retailer_owned",
                tax_class_id: taxClasses[0]?.id || null,
                listing_status: "draft",
                is_demo_data: true,
                variants: [
                  {
                    sku: rec.sku,
                    canonical_option_key: `${rec.size_label || "ONE_SIZE"}|${rec.color_name || "Default"}`,
                    size_label: rec.size_label || null,
                    size_system: rec.size_system || (pType.requires_shoe_size ? "UK" : "ONE_SIZE"),
                    color_name: rec.color_name || "Default",
                    color_hex: rec.color_hex || "#161616",
                    mrp_paise: inrToPaise(mrp),
                    selling_price_paise: inrToPaise(sell),
                    is_active: true,
                  },
                ],
              }
            : null,
      };
    });

    setImportFilename(file.name);
    setImportPreview(validated);
  }

  async function handleMediaUploadForProduct(productId, fileOrList, forcedType = "auto") {
    if (!fileOrList || !productId) return;
    const files = Array.isArray(fileOrList) ? fileOrList : [fileOrList];
    if (files.length === 0) return;
    setOpError("");
    setModalUploading(true);
    try {
      for (const f of files) {
        await uploadAndAttachMedia(productId, f, forcedType);
      }
      qc.invalidateQueries({ queryKey: ["admin-catalogue"] });
    } catch (err) {
      setOpError(err.message);
    } finally {
      setModalUploading(false);
    }
  }

  async function handleMoveMediaOrder(m, delta) {
    setOpError("");
    try {
      const sb = requireClient();
      await runQuery(
        sb.from("product_media").update({ sort_order: Math.max(0, Number(m.sort_order || 0) + delta) }).eq("id", m.id)
      );
      qc.invalidateQueries({ queryKey: ["admin-catalogue"] });
    } catch (err) {
      setOpError(err.message);
    }
  }

  async function handleSetPrimaryMedia(m) {
    setOpError("");
    try {
      const sb = requireClient();
      await runQuery(sb.from("product_media").update({ is_primary: false }).eq("product_id", m.product_id));
      await runQuery(sb.from("product_media").update({ is_primary: true, sort_order: 0 }).eq("id", m.id));
      qc.invalidateQueries({ queryKey: ["admin-catalogue"] });
    } catch (err) {
      setOpError(err.message);
    }
  }

  async function handleMediaDelete(m) {
    setOpError("");
    try {
      const sb = requireClient();
      await runQuery(sb.from("product_media").delete().eq("id", m.id));
      await removeProductMediaObject(m.storage_path);
      qc.invalidateQueries({ queryKey: ["admin-catalogue"] });
    } catch (err) {
      setOpError(err.message);
    }
  }

  return (
    <div className="space-y-6">
      <PageHeader
        breadcrumb="Module C • Catalogue & Media"
        title="Catalogue, Variants & Bulk Import"
        description="Manage 50–200 parent products, SKU variant matrices, Supabase Storage media, taxonomy, and validated CSV imports."
        actions={
          <div className="flex flex-wrap gap-2">
            <Button
              variant="secondary"
              onClick={() => {
                const headers = ["slug", "title", "brand", "department", "listing_status", "sku", "color", "size", "mrp_inr", "selling_inr"];
                const exportRows = variants.map((v) => {
                  const p = products.find((pr) => pr.id === v.product_id) || {};
                  return {
                    slug: p.slug || "",
                    title: p.title || "",
                    brand: p.brands?.name || "",
                    department: p.department || "",
                    listing_status: p.listing_status || "",
                    sku: v.sku,
                    color: v.color_name,
                    size: v.size_label || "ONE_SIZE",
                    mrp_inr: paiseToInr(v.mrp_paise),
                    selling_inr: paiseToInr(v.selling_price_paise),
                  };
                });
                downloadSafeCsv("sneakin-catalogue-export.csv", headers, exportRows);
              }}
            >
              <Download className="h-4 w-4" aria-hidden="true" /> Export CSV
            </Button>
            <Button onClick={openNewProductModal} disabled={!auth.can("catalogue:write")}>
              <Plus className="h-4 w-4" aria-hidden="true" /> New Product
            </Button>
          </div>
        }
      />

      {opError ? <ErrorState message={opError} /> : null}

      <div className="flex flex-wrap gap-2 border-b border-[var(--subtle-border)] pb-3">
        {[
          { id: "products", label: `Products (${products.length})` },
          { id: "taxonomy", label: `Brands & Categories (${brands.length} / ${categories.length})` },
          { id: "media", label: `Media Manager (${media.length})` },
          { id: "import", label: "Bulk CSV Import" },
        ].map((t) => (
          <Button
            key={t.id}
            size="sm"
            variant={tab === t.id ? "primary" : "secondary"}
            onClick={() => setTab(t.id)}
          >
            {t.label}
          </Button>
        ))}
      </div>

      {tab === "products" ? (
        <Card>
          <div className="mb-4 grid grid-cols-1 sm:grid-cols-3 gap-3">
            <Input
              id="cat-search"
              placeholder="Search title, slug, brand..."
              value={search}
              onChange={(e) => setSearch(e.target.value)}
            />
            <Select id="cat-status" value={statusFilter} onChange={(e) => setStatusFilter(e.target.value)}>
              <option value="all">All Statuses</option>
              <option value="draft">Draft</option>
              <option value="submitted">Submitted</option>
              <option value="approved">Approved</option>
              <option value="published">Published</option>
              <option value="archived">Archived</option>
            </Select>
          </div>

          {filteredProducts.length === 0 ? (
            <EmptyState title="No products match your filter" />
          ) : (
            <div className="overflow-x-auto">
              <table className="w-full text-left text-sm">
                <thead>
                  <tr className="border-b border-[var(--subtle-border)] text-xs uppercase text-[var(--muted-text)]">
                    <th className="py-3 pr-4">Product</th>
                    <th className="py-3 pr-4">Brand / Type</th>
                    <th className="py-3 pr-4">Variants</th>
                    <th className="py-3 pr-4">Status</th>
                    <th className="py-3 text-right">Actions</th>
                  </tr>
                </thead>
                <tbody>
                  {filteredProducts.map((p) => {
                    const pVars = variants.filter((v) => v.product_id === p.id);
                    const photo = resolveProductPhoto(p);
                    return (
                      <tr key={p.id} className="border-b border-[var(--subtle-border)]">
                        <td className="py-3 pr-4">
                          <div className="flex items-center gap-3">
                            <img
                              src={photo.src}
                              alt={photo.alt}
                              className="h-12 w-12 shrink-0 rounded-xl border border-[var(--subtle-border)] bg-[var(--soft-surface)] object-contain p-0.5"
                            />
                            <div className="min-w-0">
                              <p className="font-semibold truncate">{p.title}</p>
                              <p className="text-xs font-mono text-[var(--muted-text)]">
                                {p.slug} • {photo.count > 0 ? `${photo.count} photo(s)` : "Default preview"}
                              </p>
                            </div>
                          </div>
                        </td>
                        <td className="py-3 pr-4 text-xs">
                          <p>{p.brands?.name}</p>
                          <p className="text-[var(--muted-text)]">{p.department} • {p.product_types?.name}</p>
                        </td>
                        <td className="py-3 pr-4 text-xs tabular-nums">
                          {pVars.length} SKU(s)
                          {pVars[0] ? ` • ${formatInrFromPaise(pVars[0].selling_price_paise)}` : ""}
                        </td>
                        <td className="py-3 pr-4">
                          <Badge tone={p.listing_status === "published" ? "success" : p.listing_status === "archived" ? "neutral" : "warning"}>
                            {p.listing_status}
                          </Badge>
                        </td>
                        <td className="py-3 text-right space-x-2 whitespace-nowrap">
                          <Button
                            size="sm"
                            variant="ghost"
                            title="Manage photos"
                            onClick={() => {
                              setMediaProductId(p.id);
                              setMediaFilterProductId(p.id);
                              setTab("media");
                            }}
                          >
                            <ImageIcon className="h-3.5 w-3.5" aria-hidden="true" /> Photos
                          </Button>
                          <Button size="sm" variant="secondary" onClick={() => openEditProductModal(p)}>
                            Edit
                          </Button>
                          {p.listing_status !== "archived" ? (
                            <Button
                              size="sm"
                              variant="ghost"
                              disabled={!auth.can("catalogue:write")}
                              onClick={() => setArchiveTarget(p)}
                            >
                              <Archive className="h-3.5 w-3.5" aria-hidden="true" />
                            </Button>
                          ) : null}
                        </td>
                      </tr>
                    );
                  })}
                </tbody>
              </table>
            </div>
          )}
        </Card>
      ) : null}

      {tab === "taxonomy" ? (
        <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
          <Card title="Brands">
            <form
              onSubmit={(e) => {
                e.preventDefault();
                createBrandMutation.mutate(brandForm);
              }}
              className="mb-4 grid grid-cols-1 sm:grid-cols-3 gap-2 items-end"
            >
              <Input
                id="b-name"
                label="Name"
                value={brandForm.name}
                onChange={(e) => setBrandForm({ ...brandForm, name: e.target.value })}
              />
              <Input
                id="b-slug"
                label="Slug"
                value={brandForm.slug}
                onChange={(e) => setBrandForm({ ...brandForm, slug: e.target.value })}
              />
              <Button type="submit" disabled={!auth.can("catalogue:write")}>Add Brand</Button>
            </form>
            <ul className="divide-y divide-[var(--subtle-border)] text-sm">
              {brands.map((b) => (
                <li key={b.id} className="py-2 flex justify-between">
                  <span>{b.name} {b.is_own_brand ? <Badge tone="accent">Own Brand</Badge> : null}</span>
                  <span className="font-mono text-xs text-[var(--muted-text)]">{b.slug}</span>
                </li>
              ))}
            </ul>
          </Card>

          <Card title="Hierarchical Categories (Cycle-Protected)">
            <form
              onSubmit={(e) => {
                e.preventDefault();
                createCategoryMutation.mutate(catForm);
              }}
              className="mb-4 grid grid-cols-1 sm:grid-cols-2 gap-2 items-end"
            >
              <Input
                id="c-name"
                label="Category Name"
                value={catForm.name}
                onChange={(e) => setCatForm({ ...catForm, name: e.target.value })}
              />
              <Input
                id="c-slug"
                label="Slug"
                value={catForm.slug}
                onChange={(e) => setCatForm({ ...catForm, slug: e.target.value })}
              />
              <Select
                id="c-dept"
                label="Department"
                value={catForm.department}
                onChange={(e) => setCatForm({ ...catForm, department: e.target.value })}
              >
                <option value="men">Men</option>
                <option value="women">Women</option>
                <option value="kids">Kids</option>
                <option value="accessories">Accessories</option>
                <option value="unisex">Unisex</option>
              </Select>
              <Select
                id="c-parent"
                label="Parent Category"
                value={catForm.parent_id}
                onChange={(e) => setCatForm({ ...catForm, parent_id: e.target.value })}
              >
                <option value="">None (Root)</option>
                {categories.map((c) => (
                  <option key={c.id} value={c.id}>{c.name}</option>
                ))}
              </Select>
              <Button type="submit" disabled={!auth.can("catalogue:write")} className="sm:col-span-2">
                Add Category
              </Button>
            </form>
            <ul className="divide-y divide-[var(--subtle-border)] text-sm">
              {categories.map((c) => (
                <li key={c.id} className="py-2 flex justify-between">
                  <span>{c.name} <span className="text-xs text-[var(--muted-text)]">({c.department})</span></span>
                  <span className="font-mono text-xs text-[var(--muted-text)]">{c.slug}</span>
                </li>
              ))}
            </ul>
          </Card>
        </div>
      ) : null}

      {tab === "media" ? (
        <Card
          title="Supabase Storage Product Media (Images, MP4, 3D GLB/GLTF, 360° Sequences)"
          subtitle="Uploads directly to 'product-media' bucket (10 MB media / 20 MB GLB validated) with sort-order control."
        >
          <div className="mb-5 grid grid-cols-1 sm:grid-cols-4 gap-4 items-end">
            <Select
              id="media-product"
              label="Upload Target Product"
              value={mediaProductId}
              onChange={(e) => setMediaProductId(e.target.value)}
            >
              <option value="">Select product...</option>
              {products.map((p) => (
                <option key={p.id} value={p.id}>{p.title}</option>
              ))}
            </Select>
            <Select
              id="media-kind"
              label="Upload Asset Type"
              value={mediaKind}
              onChange={(e) => setMediaKind(e.target.value)}
            >
              <option value="auto">Auto (Image / Video / .GLB 3D)</option>
              <option value="spin_360">360° Spin Frame Sequence (Multi-Image)</option>
              <option value="model_3d">3D Model (.glb / .gltf)</option>
            </Select>
            <Input
              id="media-file"
              type="file"
              multiple={mediaKind === "spin_360"}
              label={mediaKind === "spin_360" ? "Select 360° Frame Files" : "Upload Image, MP4, or 3D GLB"}
              accept="image/jpeg,image/png,image/webp,image/avif,video/mp4,.glb,.gltf"
              disabled={!mediaProductId || modalUploading || !auth.can("catalogue:write")}
              onChange={(e) => {
                const list = [...(e.target.files || [])];
                e.target.value = "";
                handleMediaUploadForProduct(mediaProductId, list, mediaKind);
              }}
            />
            <Select
              id="media-filter"
              label="Filter Grid by Product"
              value={mediaFilterProductId}
              onChange={(e) => setMediaFilterProductId(e.target.value)}
            >
              <option value="all">All Products ({media.length} files)</option>
              {products.map((p) => (
                <option key={p.id} value={p.id}>{p.title}</option>
              ))}
            </Select>
          </div>

          {(() => {
            const visibleMedia =
              mediaFilterProductId === "all"
                ? media
                : media.filter((m) => m.product_id === mediaFilterProductId);
            if (visibleMedia.length === 0) {
              return (
                <EmptyState
                  title="No media uploaded for this filter"
                  description="Select a product under Upload Target Product and upload a JPEG, PNG, WebP, AVIF, or MP4 file."
                />
              );
            }
            return (
              <div className="grid grid-cols-1 sm:grid-cols-3 lg:grid-cols-4 gap-4">
                {visibleMedia.map((m) => (
                  <div key={m.id} className="rounded-xl border border-[var(--subtle-border)] p-3 flex flex-col gap-2">
                    <div className="aspect-square rounded-lg bg-[var(--soft-surface)] overflow-hidden flex items-center justify-center">
                      {m.media_type === "image" ? (
                        <img src={getPublicMediaUrl(m.storage_path)} alt={m.alt_text} className="h-full w-full object-contain" />
                      ) : (
                        <ImageIcon className="h-8 w-8 text-[var(--muted-text)]" />
                      )}
                    </div>
                    <p className="text-xs font-semibold truncate">
                      {productTitleMap.get(m.product_id) || "Product"}{" "}
                      <Badge tone="neutral">{m.media_type}</Badge>
                    </p>
                    <p className="text-xs text-[var(--muted-text)] truncate">Order #{m.sort_order} • {m.alt_text}</p>
                    <div className="flex justify-between items-center gap-1">
                      <div className="flex items-center gap-1">
                        {m.is_primary ? (
                          <Badge tone="accent">Primary</Badge>
                        ) : (
                          <Button
                            size="sm"
                            variant="secondary"
                            onClick={() => handleSetPrimaryMedia(m)}
                            disabled={!auth.can("catalogue:write")}
                          >
                            Set Primary
                          </Button>
                        )}
                        <Button size="sm" variant="ghost" aria-label="Move media earlier" onClick={() => handleMoveMediaOrder(m, -1)} disabled={!auth.can("catalogue:write")}>
                          <ArrowUp className="h-3.5 w-3.5" />
                        </Button>
                        <Button size="sm" variant="ghost" aria-label="Move media later" onClick={() => handleMoveMediaOrder(m, 1)} disabled={!auth.can("catalogue:write")}>
                          <ArrowDown className="h-3.5 w-3.5" />
                        </Button>
                      </div>
                      <Button size="sm" variant="ghost" onClick={() => handleMediaDelete(m)} disabled={!auth.can("catalogue:write")}>
                        <Trash2 className="h-3.5 w-3.5 text-[var(--error)]" />
                      </Button>
                    </div>
                  </div>
                ))}
              </div>
            );
          })()}
        </Card>
      ) : null}

      {tab === "import" ? (
        <Card
          title="Validated Bulk CSV Import (Preview -> Bounded Commit)"
          subtitle="Required columns: slug, title, brand_slug, product_type_slug, department, sku, size_label, color_name, color_hex, mrp_inr, selling_price_inr"
        >
          <Input
            id="csv-upload"
            type="file"
            accept=".csv,text/csv"
            label="Select CSV File (max 200 rows per batch)"
            onChange={(e) => handleCsvUpload(e.target.files?.[0])}
          />

          {importPreview ? (
            <div className="mt-5 space-y-4">
              <div className="flex flex-wrap items-center justify-between gap-3">
                <p className="text-sm font-medium">
                  File: <strong>{importFilename}</strong> — {importPreview.filter((r) => r.errors.length === 0).length} valid,{" "}
                  {importPreview.filter((r) => r.errors.length > 0).length} errors
                </p>
                <Button
                  disabled={
                    !auth.can("catalogue:write") ||
                    commitImportMutation.isPending ||
                    importPreview.some((r) => r.errors.length > 0) ||
                    importPreview.length === 0
                  }
                  onClick={() =>
                    commitImportMutation.mutate({
                      filename: importFilename,
                      rows: importPreview.map((r) => r.payload),
                    })
                  }
                >
                  <Upload className="h-4 w-4" aria-hidden="true" />
                  {commitImportMutation.isPending ? "Committing..." : "Commit Valid Batch"}
                </Button>
              </div>

              <div className="overflow-x-auto max-h-80">
                <table className="w-full text-left text-xs">
                  <thead>
                    <tr className="border-b border-[var(--subtle-border)] uppercase text-[var(--muted-text)]">
                      <th className="py-2 pr-3">Row</th>
                      <th className="py-2 pr-3">SKU</th>
                      <th className="py-2 pr-3">Title</th>
                      <th className="py-2">Validation</th>
                    </tr>
                  </thead>
                  <tbody>
                    {importPreview.map((r) => (
                      <tr key={r.rowNumber} className="border-b border-[var(--subtle-border)]">
                        <td className="py-2 pr-3">{r.rowNumber}</td>
                        <td className="py-2 pr-3 font-mono">{r.raw.sku}</td>
                        <td className="py-2 pr-3">{r.raw.title}</td>
                        <td className="py-2">
                          {r.errors.length === 0 ? (
                            <Badge tone="success">Valid</Badge>
                          ) : (
                            <span className="text-[var(--error)] font-medium">{r.errors.join("; ")}</span>
                          )}
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            </div>
          ) : null}
        </Card>
      ) : null}

      <Modal
        open={Boolean(editingProduct)}
        onClose={() => setEditingProduct(null)}
        title={editingProduct?.id ? "Edit Product & Variants" : "Create Product & Variants"}
        maxWidth="max-w-3xl"
      >
        {editingProduct ? (
          <form onSubmit={handleSaveProduct} className="space-y-4">
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
              <Input
                id="p-title"
                label="Title"
                required
                value={editingProduct.title}
                onChange={(e) => setEditingProduct({ ...editingProduct, title: e.target.value })}
              />
              <Input
                id="p-slug"
                label="Slug"
                required
                value={editingProduct.slug}
                onChange={(e) => setEditingProduct({ ...editingProduct, slug: e.target.value })}
              />
              <Select
                id="p-brand"
                label="Brand"
                value={editingProduct.brand_id}
                onChange={(e) => setEditingProduct({ ...editingProduct, brand_id: e.target.value })}
              >
                {brands.map((b) => (
                  <option key={b.id} value={b.id}>{b.name}</option>
                ))}
              </Select>
              <Select
                id="p-type"
                label="Product Type"
                value={editingProduct.product_type_id}
                onChange={(e) => setEditingProduct({ ...editingProduct, product_type_id: e.target.value })}
              >
                {productTypes.map((pt) => (
                  <option key={pt.id} value={pt.id}>{pt.name}</option>
                ))}
              </Select>
              <Select
                id="p-dept"
                label="Department"
                value={editingProduct.department}
                onChange={(e) => setEditingProduct({ ...editingProduct, department: e.target.value })}
              >
                <option value="men">Men</option>
                <option value="women">Women</option>
                <option value="kids">Kids</option>
                <option value="accessories">Accessories</option>
                <option value="unisex">Unisex</option>
              </Select>
              <Select
                id="p-status"
                label="Listing Status"
                value={editingProduct.listing_status}
                onChange={(e) => setEditingProduct({ ...editingProduct, listing_status: e.target.value })}
              >
                <option value="draft">Draft</option>
                <option value="submitted">Submitted</option>
                <option value="approved">Approved</option>
                <option value="published">Published</option>
                <option value="archived">Archived</option>
              </Select>
            </div>

            <Input
              id="p-desc"
              label="Description"
              required
              value={editingProduct.description}
              onChange={(e) => setEditingProduct({ ...editingProduct, description: e.target.value })}
            />

            <div className="border-t border-[var(--subtle-border)] pt-4 space-y-3">
              <div className="flex items-center justify-between">
                <h3 className="text-sm font-semibold">Variants Matrix</h3>
                <Button
                  size="sm"
                  variant="secondary"
                  onClick={() =>
                    setEditingProduct({
                      ...editingProduct,
                      variants: [
                        ...editingProduct.variants,
                        {
                          id: "",
                          sku: "",
                          barcode: "",
                          size_label: "",
                          size_system: "UK",
                          color_name: "White",
                          color_hex: "#FFFFFF",
                          mrp_inr: 4999,
                          selling_price_inr: 4499,
                          cost_inr: "",
                          is_active: true,
                        },
                      ],
                    })
                  }
                >
                  + Add Variant
                </Button>
              </div>

              {editingProduct.variants.map((v, idx) => (
                <div key={idx} className="grid grid-cols-2 sm:grid-cols-6 gap-2 rounded-xl border border-[var(--subtle-border)] p-3">
                  <Input
                    label="SKU"
                    value={v.sku}
                    onChange={(e) => {
                      const next = [...editingProduct.variants];
                      next[idx].sku = e.target.value;
                      setEditingProduct({ ...editingProduct, variants: next });
                    }}
                  />
                  <Input
                    label="Size"
                    value={v.size_label}
                    onChange={(e) => {
                      const next = [...editingProduct.variants];
                      next[idx].size_label = e.target.value;
                      setEditingProduct({ ...editingProduct, variants: next });
                    }}
                  />
                  <Input
                    label="Color"
                    value={v.color_name}
                    onChange={(e) => {
                      const next = [...editingProduct.variants];
                      next[idx].color_name = e.target.value;
                      setEditingProduct({ ...editingProduct, variants: next });
                    }}
                  />
                  <Input
                    label="Hex"
                    value={v.color_hex}
                    onChange={(e) => {
                      const next = [...editingProduct.variants];
                      next[idx].color_hex = e.target.value;
                      setEditingProduct({ ...editingProduct, variants: next });
                    }}
                  />
                  <Input
                    label="MRP (INR)"
                    type="number"
                    value={v.mrp_inr}
                    onChange={(e) => {
                      const next = [...editingProduct.variants];
                      next[idx].mrp_inr = e.target.value;
                      setEditingProduct({ ...editingProduct, variants: next });
                    }}
                  />
                  <Input
                    label="Sell (INR)"
                    type="number"
                    value={v.selling_price_inr}
                    onChange={(e) => {
                      const next = [...editingProduct.variants];
                      next[idx].selling_price_inr = e.target.value;
                      setEditingProduct({ ...editingProduct, variants: next });
                    }}
                  />
                </div>
              ))}
            </div>

            <div className="border-t border-[var(--subtle-border)] pt-4 space-y-3">
              <div className="flex flex-wrap items-center justify-between gap-2">
                <h3 className="text-sm font-semibold">Product Photos</h3>
                <span className="text-xs text-[var(--muted-text)]">JPEG, PNG, WebP, AVIF, MP4 (max 10 MB)</span>
              </div>

              {editingProduct.id ? (
                <div className="space-y-3">
                  {(mediaByProduct.get(editingProduct.id) || []).length > 0 ? (
                    <div className="flex flex-wrap gap-3">
                      {(mediaByProduct.get(editingProduct.id) || []).map((m) => (
                        <div key={m.id} className="w-28 rounded-xl border border-[var(--subtle-border)] p-2 flex flex-col gap-1.5">
                          <img
                            src={getPublicMediaUrl(m.storage_path)}
                            alt={m.alt_text}
                            className="h-20 w-full rounded-lg bg-[var(--soft-surface)] object-contain"
                          />
                          <div className="flex items-center justify-between gap-1">
                            {m.is_primary ? (
                              <Badge tone="accent">Primary</Badge>
                            ) : (
                              <button
                                type="button"
                                onClick={() => handleSetPrimaryMedia(m)}
                                className="text-[10px] font-semibold text-[var(--accent)] hover:underline"
                              >
                                Make primary
                              </button>
                            )}
                            <button
                              type="button"
                              aria-label="Remove photo"
                              onClick={() => handleMediaDelete(m)}
                              className="text-[var(--error)] hover:opacity-75"
                            >
                              <Trash2 className="h-3.5 w-3.5" />
                            </button>
                          </div>
                        </div>
                      ))}
                    </div>
                  ) : (
                    <p className="text-xs text-[var(--muted-text)]">No uploaded photos yet — add one below.</p>
                  )}

                  <Input
                    id="modal-media-upload"
                    type="file"
                    label={modalUploading ? "Uploading to Supabase Storage..." : "Upload Photo / MP4"}
                    accept="image/jpeg,image/png,image/webp,image/avif,video/mp4"
                    disabled={modalUploading || !auth.can("catalogue:write")}
                    onChange={(e) => {
                      const file = e.target.files?.[0];
                      e.target.value = "";
                      handleMediaUploadForProduct(editingProduct.id, file);
                    }}
                  />
                </div>
              ) : (
                <Input
                  id="modal-media-pending"
                  type="file"
                  label="Primary Photo / MP4 (Optional — uploaded on save)"
                  accept="image/jpeg,image/png,image/webp,image/avif,video/mp4"
                  hint={pendingModalFile ? `Selected: ${pendingModalFile.name}` : undefined}
                  onChange={(e) => setPendingModalFile(e.target.files?.[0] || null)}
                />
              )}
            </div>

            <div className="flex justify-end gap-2 pt-2">
              <Button variant="secondary" onClick={() => setEditingProduct(null)}>Cancel</Button>
              <Button type="submit" disabled={saveProductMutation.isPending || modalUploading}>
                {saveProductMutation.isPending ? "Saving..." : "Save Product Bundle"}
              </Button>
            </div>
          </form>
        ) : null}
      </Modal>

      <ConfirmDialog
        open={Boolean(archiveTarget)}
        title="Archive Product"
        message={`Archive '${archiveTarget?.title}'? Referenced historical orders and stock movements are preserved.`}
        confirmLabel="Archive Product"
        busy={archiveMutation.isPending}
        onCancel={() => setArchiveTarget(null)}
        onConfirm={() => archiveMutation.mutate(archiveTarget.id)}
      />
    </div>
  );
}
