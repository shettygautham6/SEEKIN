import { describe, expect, it } from "vitest";
import {
  computeProductMediaStats,
  describeMediaFilename,
  inspectProductMediaFile,
  MEDIA_CLASSIFICATIONS,
  summarizeCatalogueMediaCompletion,
} from "@/lib/productMedia.js";
import { mergeLocalHybridGallery, resolveCardMediaPaths } from "@/lib/localProductMedia.js";

describe("product media upload validation", () => {
  it("accepts supported image types and identifies them as images", () => {
    expect(inspectProductMediaFile({ name: "front-view.webp", type: "image/webp", size: 1024 })).toMatchObject({
      type: "image",
      mime: "image/webp",
    });
  });

  it("rejects unsupported extensions and MIME/extension mismatches", () => {
    expect(() => inspectProductMediaFile({ name: "photo.svg", type: "image/svg+xml", size: 1024 })).toThrow(/Unsupported file type/);
    expect(() => inspectProductMediaFile({ name: "photo.jpg", type: "text/html", size: 1024 })).toThrow(/does not match/);
  });

  it("enforces the image and model size limits", () => {
    expect(() => inspectProductMediaFile({ name: "large.png", type: "image/png", size: 10 * 1024 * 1024 + 1 })).toThrow(/10 MB/);
    expect(inspectProductMediaFile({ name: "model.GLB", type: "application/octet-stream", size: 1024 }).mime).toBe("model/gltf-binary");
    expect(() => inspectProductMediaFile({ name: "large.glb", type: "model/gltf-binary", size: 20 * 1024 * 1024 + 1 })).toThrow(/20 MB/);
  });

  it("creates readable photo descriptions from filenames", () => {
    expect(describeMediaFilename("AF1_white_side-profile.webp")).toBe("AF1 white side profile");
  });
});

describe("product media completion & local AI asset hydration", () => {
  it("computes per-product 6-image completion stats and catalogue summary", () => {
    const products = [{ id: "p1" }, { id: "p2" }, { id: "p3" }];
    const media = [
      ...Array.from({ length: 6 }, (_, i) => ({ id: `m1-${i}`, product_id: "p1", media_type: "image" })),
      { id: "m2-0", product_id: "p2", media_type: "image" },
      { id: "m2-vid", product_id: "p2", media_type: "video" },
    ];
    expect(computeProductMediaStats(media.filter((m) => m.product_id === "p1"))).toEqual({
      count: 6,
      target: 6,
      missing: 0,
      percent: 100,
      status: "complete",
    });
    expect(summarizeCatalogueMediaCompletion(products, media)).toEqual({
      totalProducts: 3,
      completeProducts: 1,
      partialProducts: 1,
      missingProducts: 1,
      totalImages: 7,
      targetImages: 18,
      overallPercent: 39,
    });
    expect(MEDIA_CLASSIFICATIONS.map((c) => c.value)).toContain("ai_demonstration");
  });

  it("hydrates local 1200x1200 WebP AI assets for legacy demo SVG paths without overriding genuine DB uploads", () => {
    const card = resolveCardMediaPaths({
      slug: "seekin-apex-runner-demo",
      title: "SEEKIN Apex Runner (DEMO)",
      image_path: "/demo-assets/sneakers-obsidian.svg",
    });
    expect(card.imagePath).toBe("/product-media/products/seekin-apex-runner-demo/01-side.webp");
    expect(card.hoverPath).toBe("/product-media/products/seekin-apex-runner-demo/02-three-quarter.webp");
    expect(card.isAiDemo).toBe(true);

    const gallery = mergeLocalHybridGallery({ slug: "seekin-apex-runner-demo" }, [
      { id: "old", media_type: "image", storage_path: "/demo-assets/sneakers-obsidian.svg" },
    ]);
    expect(gallery).toHaveLength(6);
    expect(gallery[5].storage_path).toBe("/product-media/products/seekin-apex-runner-demo/06-outsole.webp");

    const genuineDb = [{ id: "db-1", media_type: "image", storage_path: "products/p1/custom.webp" }];
    expect(mergeLocalHybridGallery({ slug: "seekin-apex-runner-demo" }, genuineDb)).toEqual(genuineDb);
  });

  it("does not use generic demo shoe art to represent another brand's product", () => {
    const nike = {
      slug: "nike-dunk-low-demo",
      title: "Nike Dunk Low",
      brand_slug: "nike",
      image_path: "/demo-assets/sneakers-violet.svg",
    };
    expect(resolveCardMediaPaths(nike).imagePath).toBe("");
    expect(mergeLocalHybridGallery(nike, [
      { id: "svg", media_type: "image", storage_path: "/demo-assets/sneakers-violet.svg" },
      { id: "video", media_type: "video", storage_path: "products/nike/clip.mp4" },
    ])).toEqual([{ id: "video", media_type: "video", storage_path: "products/nike/clip.mp4" }]);
  });
});
