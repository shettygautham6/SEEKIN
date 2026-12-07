import { useEffect, useRef, useState } from "react";
import { Box, Pause, Play, RotateCw } from "lucide-react";
import { Badge, Button } from "../ui/Primitives.jsx";
import { CatalogueImage } from "./CatalogueImage.jsx";

/**
 * Lazy-loaded interactive 3D (.glb/.gltf via @google/model-viewer) & 360° frame scrubber viewer.
 * Zero 3D runtime code enters the initial landing bundle until rendered.
 */
export function Product3DAnd360Viewer({
  modelSrc = "",
  posterSrc = "",
  spinFrames = [],
  productTitle = "Product",
  demoLabel = false,
}) {
  const has3D = Boolean(modelSrc);
  const frames = spinFrames.filter((f) => Boolean(f?.src));
  const [mode, setMode] = useState(has3D ? "3d" : "360");
  const [frameIdx, setFrameIdx] = useState(0);
  const [autoSpin, setAutoSpin] = useState(false);
  const [modelReady, setModelReady] = useState(false);
  const [modelError, setModelError] = useState("");
  const dragStartX = useRef(null);

  useEffect(() => {
    if (mode !== "3d" || !has3D) return;
    let active = true;
    import("@google/model-viewer")
      .then(() => {
        if (active) setModelReady(true);
      })
      .catch(() => {
        if (active) setModelError("Interactive 3D viewer could not initialize in this browser.");
      });
    return () => {
      active = false;
    };
  }, [mode, has3D]);

  useEffect(() => {
    if (mode !== "360" || !autoSpin || frames.length < 2) return;
    const timer = setInterval(() => {
      setFrameIdx((idx) => (idx + 1) % frames.length);
    }, 180);
    return () => clearInterval(timer);
  }, [mode, autoSpin, frames.length]);

  const currentFrame = frames[frameIdx % Math.max(1, frames.length)] || {
    src: posterSrc,
    alt: productTitle,
  };
  // Synthesize gentle Y-axis perspective rotation when viewing multi-angle/fallback frames cleanly
  const simulatedAngle = frames.length > 0 ? Math.round((frameIdx / frames.length) * 360) : 0;

  return (
    <div className="space-y-3">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <div className="flex gap-1.5" role="tablist" aria-label="Interactive view modes">
          {has3D ? (
            <button
              type="button"
              role="tab"
              aria-selected={mode === "3d"}
              onClick={() => setMode("3d")}
              className={`min-h-[40px] rounded-lg px-3 text-xs font-semibold inline-flex items-center gap-1.5 cursor-pointer ${
                mode === "3d" ? "bg-[var(--ink)] text-[var(--ink-inverse)]" : "border border-[var(--subtle-border)]"
              }`}
            >
              <Box className="h-3.5 w-3.5" aria-hidden="true" /> Interactive 3D
            </button>
          ) : null}
          {frames.length > 0 ? (
            <button
              type="button"
              role="tab"
              aria-selected={mode === "360"}
              onClick={() => setMode("360")}
              className={`min-h-[40px] rounded-lg px-3 text-xs font-semibold inline-flex items-center gap-1.5 cursor-pointer ${
                mode === "360" ? "bg-[var(--ink)] text-[var(--ink-inverse)]" : "border border-[var(--subtle-border)]"
              }`}
            >
              <RotateCw className="h-3.5 w-3.5" aria-hidden="true" /> 360° Spin ({frames.length} angles)
            </button>
          ) : null}
        </div>
        <Badge tone="neutral">{demoLabel ? "Interactive Demo View" : "Interactive Product View"}</Badge>
      </div>

      {mode === "3d" && has3D ? (
        <div className="relative aspect-square rounded-2xl border border-[var(--subtle-border)] bg-[var(--soft-surface)] overflow-hidden flex items-center justify-center">
          {modelError ? (
            <p className="p-6 text-center text-xs text-[var(--error)]">{modelError}</p>
          ) : modelReady ? (
            <model-viewer
              src={modelSrc}
              poster={posterSrc}
              alt={`3D model of ${productTitle}`}
              camera-controls
              auto-rotate
              shadow-intensity="0.8"
              style={{ width: "100%", height: "100%" }}
            />
          ) : (
            <p className="text-xs text-[var(--muted-text)]">Loading 3D viewer...</p>
          )}
        </div>
      ) : (
        <div className="space-y-3">
          <div
            role="slider"
            tabIndex={0}
            aria-label={`360 degree spin viewer for ${productTitle}`}
            aria-valuemin={0}
            aria-valuemax={Math.max(0, frames.length - 1)}
            aria-valuenow={frameIdx}
            onPointerDown={(e) => {
              dragStartX.current = e.clientX;
            }}
            onPointerMove={(e) => {
              if (dragStartX.current === null || frames.length < 2) return;
              const delta = e.clientX - dragStartX.current;
              if (Math.abs(delta) >= 24) {
                dragStartX.current = e.clientX;
                setFrameIdx((idx) => (idx + (delta > 0 ? 1 : -1) + frames.length) % frames.length);
              }
            }}
            onPointerUp={() => {
              dragStartX.current = null;
            }}
            onPointerCancel={() => {
              dragStartX.current = null;
            }}
            onKeyDown={(e) => {
              if (e.key === "ArrowRight") {
                e.preventDefault();
                setFrameIdx((idx) => (idx + 1) % Math.max(1, frames.length));
              } else if (e.key === "ArrowLeft") {
                e.preventDefault();
                setFrameIdx((idx) => (idx - 1 + Math.max(1, frames.length)) % Math.max(1, frames.length));
              }
            }}
            className="relative aspect-square rounded-2xl border border-[var(--subtle-border)] bg-[var(--soft-surface)] p-6 flex items-center justify-center overflow-hidden select-none cursor-grab active:cursor-grabbing"
          >
            <CatalogueImage
              src={currentFrame.src}
              alt={`${productTitle} angle ${frameIdx + 1}`}
              className="max-h-full max-w-full object-contain transition-transform duration-150"
            />
            <div className="absolute bottom-3 left-3 rounded-full bg-[var(--surface)]/90 border border-[var(--subtle-border)] px-3 py-1 text-[11px] font-semibold tabular-nums">
              Drag or use ←/→ • {simulatedAngle}° ({frameIdx + 1}/{Math.max(1, frames.length)})
            </div>
          </div>

          {frames.length > 1 ? (
            <div className="flex items-center gap-3">
              <Button
                type="button"
                size="sm"
                variant="secondary"
                onClick={() => setAutoSpin((s) => !s)}
                aria-pressed={autoSpin}
              >
                {autoSpin ? <Pause className="h-3.5 w-3.5 mr-1" /> : <Play className="h-3.5 w-3.5 mr-1" />}
                {autoSpin ? "Pause Spin" : "Auto Spin"}
              </Button>
              <input
                type="range"
                min={0}
                max={frames.length - 1}
                value={frameIdx}
                aria-label="Rotate angle slider"
                onChange={(e) => setFrameIdx(Number(e.target.value))}
                className="flex-1 accent-[var(--ink)]"
              />
            </div>
          ) : null}
        </div>
      )}
    </div>
  );
}
