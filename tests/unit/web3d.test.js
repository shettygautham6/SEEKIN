import { describe, expect, it } from "vitest";
import {
  classify360Sequence,
  formatCameraOrbit,
  parseCameraOrbit,
  STUDIO_DEMO_HOTSPOTS,
} from "@/lib/web3d.js";
import { validateUploadedAssetContents } from "@/lib/productMedia.js";
import { buildLocal3DShowcaseFallback, mergeLocalHybridGallery } from "@/lib/localProductMedia.js";

describe("web3d sequence & camera helpers", () => {
  it("classifies 12-, 24-, and 36-frame photographic 360° sequences distinctly from 6 gallery photos", () => {
    const makeFrames = (n) => Array.from({ length: n }, (_, i) => ({ src: `/f-${i}.webp` }));
    expect(classify360Sequence(makeFrames(6))).toMatchObject({ count: 6, tier: "incomplete", isComplete: false });
    expect(classify360Sequence(makeFrames(12))).toMatchObject({ count: 12, tier: "12-frame", isComplete: true });
    expect(classify360Sequence(makeFrames(24))).toMatchObject({ count: 24, tier: "24-frame", isComplete: true });
    expect(classify360Sequence(makeFrames(36))).toMatchObject({ count: 36, tier: "36-frame", isComplete: true });
  });

  it("parses and formats clamped camera orbits safely", () => {
    expect(parseCameraOrbit("45deg 72deg 110%")).toEqual({ thetaDeg: 45, phiDeg: 72, radiusPct: 110 });
    expect(formatCameraOrbit({ thetaDeg: 180, phiDeg: 220, radiusPct: 40 })).toBe("180deg 180deg 60%");
    expect(STUDIO_DEMO_HOTSPOTS).toHaveLength(3);
  });

  it("validates GLB header magic bytes and GLTF JSON asset version", async () => {
    const goodGlb = new File([new Uint8Array([0x67, 0x6c, 0x54, 0x46, 2, 0, 0, 0, 12, 0, 0, 0])], "shoe.glb", {
      type: "model/gltf-binary",
    });
    const badGlb = new File([new Uint8Array([0x00, 0x01, 0x02, 0x03])], "fake.glb", {
      type: "model/gltf-binary",
    });
    const goodGltf = new File([JSON.stringify({ asset: { version: "2.0" } })], "shoe.gltf", {
      type: "model/gltf+json",
    });

    await expect(validateUploadedAssetContents(goodGlb)).resolves.toMatchObject({ type: "model_3d", extension: "glb" });
    await expect(validateUploadedAssetContents(badGlb)).rejects.toThrow(/missing glTF header signature/i);
    await expect(validateUploadedAssetContents(goodGltf)).resolves.toMatchObject({ type: "model_3d", extension: "gltf" });
  });

  it("hydrates colourway-matched 6-angle gallery, 24/12-frame 360°, and GLB variants for seekin-3d-studio-demo", () => {
    const fallback = buildLocal3DShowcaseFallback("seekin-3d-studio-demo");
    expect(fallback.variants.length).toBe(12);
    const hydrated = mergeLocalHybridGallery(fallback.product, [], fallback.variants);
    const images = hydrated.filter((m) => m.media_type === "image");
    const spinMidnight = hydrated.filter((m) => m.media_type === "spin_360" && m.color_name === "Midnight");
    const spinStreet = hydrated.filter((m) => m.media_type === "spin_360" && m.color_name === "Street");
    const models = hydrated.filter((m) => m.media_type === "model_3d");
    expect(images).toHaveLength(18);
    expect(spinMidnight).toHaveLength(24);
    expect(spinStreet).toHaveLength(12);
    expect(models.map((m) => m.material_variant_name)).toEqual(["midnight", "street", "beach"]);
  });
});
