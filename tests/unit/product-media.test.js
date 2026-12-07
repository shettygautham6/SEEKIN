import { describe, expect, it } from "vitest";
import { describeMediaFilename, inspectProductMediaFile } from "@/lib/productMedia.js";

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
