import { useEffect, useRef, useState } from "react";
import { Expand, Minimize2, Pause, Play, RotateCcw, RotateCw, ZoomIn, ZoomOut } from "lucide-react";
import { Badge, Button } from "../ui/Primitives.jsx";
import { CatalogueImage } from "./CatalogueImage.jsx";
import { classify360Sequence, getDevice3DProfile } from "../../lib/web3d.js";

/**
 * Reusable Photographic 360-Degree Rotation Viewer for ordered 12-, 24-, and 36-frame sequences.
 * Clearly distinguishes photographic frame rotation from true geometric 3D WebGL viewing.
 */
export function Photographic360Viewer({
  frames = [],
  posterSrc = "",
  productTitle = "Product",
  colorLabel = "",
  demoLabel = false,
}) {
  const validFrames = (Array.isArray(frames) ? frames : []).filter((f) => Boolean(f?.src));
  const sequence = classify360Sequence(validFrames);
  const profile = getDevice3DProfile();

  const framesKey = validFrames.map((f) => f.src).join("|");
  const [frameState, setFrameState] = useState({ key: framesKey, idx: 0 });
  const [autoRotate, setAutoRotate] = useState(false);
  const [zoomed, setZoomed] = useState(false);
  const [isFullscreen, setIsFullscreen] = useState(false);
  const [loadedState, setLoadedState] = useState({ key: framesKey, count: 0 });
  const [inView, setInView] = useState(true);

  const frameIdx = frameState.key === framesKey ? frameState.idx : 0;
  const loadedCount = loadedState.key === framesKey ? loadedState.count : 0;
  const setFrameIdx = (valOrFn) =>
    setFrameState((prev) => {
      const cur = prev.key === framesKey ? prev.idx : 0;
      return { key: framesKey, idx: typeof valOrFn === "function" ? valOrFn(cur) : valOrFn };
    });

  const stageRef = useRef(null);
  const dragStartX = useRef(null);

  // Preload ordered sequence frames smoothly so dragging is lag-free
  useEffect(() => {
    let cancelled = false;
    if (validFrames.length === 0) return undefined;

    let done = 0;
    for (const frame of validFrames) {
      const img = new Image();
      img.onload = img.onerror = () => {
        done += 1;
        if (!cancelled) setLoadedState({ key: framesKey, count: done });
      };
      img.src = frame.src;
    }
    return () => {
      cancelled = true;
    };
  }, [framesKey, validFrames]);

  // Pause auto-rotation cleanly when offscreen
  useEffect(() => {
    const el = stageRef.current;
    if (!el || typeof IntersectionObserver === "undefined") return undefined;
    const io = new IntersectionObserver(
      (entries) => setInView(entries[0]?.isIntersecting ?? true),
      { threshold: 0.15 }
    );
    io.observe(el);
    return () => io.disconnect();
  }, []);

  useEffect(() => {
    if (!autoRotate || !inView || profile.reducedMotion || validFrames.length < 2) return undefined;
    const intervalMs = validFrames.length >= 24 ? 110 : 180;
    const timer = window.setInterval(() => {
      setFrameState((prev) => {
        const cur = prev.key === framesKey ? prev.idx : 0;
        return { key: framesKey, idx: (cur + 1) % validFrames.length };
      });
    }, intervalMs);
    return () => window.clearInterval(timer);
  }, [autoRotate, inView, profile.reducedMotion, validFrames.length, framesKey]);

  useEffect(() => {
    function onFsChange() {
      setIsFullscreen(Boolean(document.fullscreenElement));
    }
    document.addEventListener("fullscreenchange", onFsChange);
    return () => document.removeEventListener("fullscreenchange", onFsChange);
  }, []);

  async function toggleFullscreen() {
    const el = stageRef.current;
    if (!el) return;
    try {
      if (!document.fullscreenElement && el.requestFullscreen) {
        await el.requestFullscreen();
      } else if (document.fullscreenElement && document.exitFullscreen) {
        await document.exitFullscreen();
      }
    } catch {
      // Fallback ignored if browser disallows fullscreen in sandboxed mode
    }
  }

  const total = Math.max(1, validFrames.length);
  const safeIdx = frameIdx % total;
  const currentFrame = validFrames[safeIdx] || { src: posterSrc, alt: productTitle };
  const angleDeg = validFrames.length > 0 ? Math.round((safeIdx / validFrames.length) * 360) : 0;
  const preloadPct = validFrames.length > 0 ? Math.min(100, Math.round((loadedCount / validFrames.length) * 100)) : 100;

  return (
    <div ref={stageRef} className={`space-y-3 ${isFullscreen ? "bg-[var(--surface)] p-4 flex flex-col justify-center" : ""}`}>
      <div className="flex flex-wrap items-center justify-between gap-2">
        <div className="flex flex-wrap items-center gap-2">
          <Badge tone="neutral">
            <RotateCw className="mr-1 inline h-3 w-3" aria-hidden="true" />
            Photographic 360° ({sequence.tier})
          </Badge>
          {colorLabel ? <span className="text-xs font-medium text-[var(--muted-text)]">{colorLabel}</span> : null}
        </div>
        {demoLabel ? <Badge tone="neutral">Studio Demo Sequence</Badge> : null}
      </div>

      {!sequence.isComplete && validFrames.length > 0 ? (
        <p className="rounded-lg border border-[var(--subtle-border)] bg-[var(--soft-surface)] px-3 py-2 text-xs text-[var(--muted-text)]">
          Partial frame sequence ({validFrames.length} frames). Full photographic 360° requires 12, 24, or 36 ordered views.
        </p>
      ) : null}

      <div
        role="slider"
        tabIndex={0}
        aria-label={`Photographic 360 degree spin viewer for ${productTitle}${colorLabel ? ` (${colorLabel})` : ""}`}
        aria-valuemin={0}
        aria-valuemax={Math.max(0, validFrames.length - 1)}
        aria-valuenow={safeIdx}
        aria-valuetext={`${angleDeg} degrees, frame ${safeIdx + 1} of ${total}`}
        onPointerDown={(e) => {
          dragStartX.current = e.clientX;
        }}
        onPointerMove={(e) => {
          if (dragStartX.current === null || validFrames.length < 2) return;
          const stepPx = validFrames.length >= 24 ? 14 : 24;
          const delta = e.clientX - dragStartX.current;
          if (Math.abs(delta) >= stepPx) {
            dragStartX.current = e.clientX;
            setFrameIdx((idx) => (idx + (delta > 0 ? 1 : -1) + validFrames.length) % validFrames.length);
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
            setFrameIdx((idx) => (idx + 1) % total);
          } else if (e.key === "ArrowLeft") {
            e.preventDefault();
            setFrameIdx((idx) => (idx - 1 + total) % total);
          } else if (e.key === "Home") {
            e.preventDefault();
            setFrameIdx(0);
          } else if (e.key === "End") {
            e.preventDefault();
            setFrameIdx(total - 1);
          }
        }}
        className={`relative aspect-square rounded-2xl border border-[var(--subtle-border)] bg-[#f3f4f6] flex items-center justify-center overflow-hidden select-none touch-pan-y ${
          zoomed ? "cursor-zoom-out" : "cursor-grab active:cursor-grabbing"
        }`}
      >
        <CatalogueImage
          priority
          src={currentFrame.src}
          alt={currentFrame.alt || `${productTitle} 360 degree view at ${angleDeg} degrees`}
          className={`max-h-full max-w-full object-contain transition-transform duration-200 ease-out ${
            zoomed ? "scale-150" : "scale-100"
          }`}
        />

        {preloadPct < 100 ? (
          <div
            aria-live="polite"
            className="absolute top-3 left-3 right-3 rounded-lg bg-[var(--surface)]/95 border border-[var(--subtle-border)] px-3 py-1.5 text-[11px] font-medium"
          >
            <div className="flex justify-between mb-1">
              <span>Preloading 360° frames...</span>
              <span className="tabular-nums">{preloadPct}%</span>
            </div>
            <div className="h-1 w-full rounded-full bg-[var(--soft-surface)] overflow-hidden">
              <div className="h-full bg-[var(--ink)] transition-all duration-150" style={{ width: `${preloadPct}%` }} />
            </div>
          </div>
        ) : null}

        <div className="absolute bottom-3 left-3 rounded-full bg-[var(--surface)]/95 border border-[var(--subtle-border)] px-3 py-1 text-[11px] font-semibold tabular-nums shadow-sm">
          Drag / ←→ • {angleDeg}° ({safeIdx + 1}/{total})
        </div>

        <div className="absolute bottom-3 right-3 flex items-center gap-1.5">
          <button
            type="button"
            onClick={() => setZoomed((z) => !z)}
            aria-label={zoomed ? "Zoom out 360 view" : "Zoom in 360 view"}
            className="inline-flex h-10 w-10 items-center justify-center rounded-full border border-[var(--subtle-border)] bg-[var(--surface)]/95 shadow-sm cursor-pointer"
          >
            {zoomed ? <ZoomOut className="h-4 w-4" aria-hidden="true" /> : <ZoomIn className="h-4 w-4" aria-hidden="true" />}
          </button>
          <button
            type="button"
            onClick={toggleFullscreen}
            aria-label={isFullscreen ? "Exit fullscreen" : "Enter fullscreen"}
            className="inline-flex h-10 w-10 items-center justify-center rounded-full border border-[var(--subtle-border)] bg-[var(--surface)]/95 shadow-sm cursor-pointer"
          >
            {isFullscreen ? <Minimize2 className="h-4 w-4" aria-hidden="true" /> : <Expand className="h-4 w-4" aria-hidden="true" />}
          </button>
        </div>
      </div>

      {validFrames.length > 1 ? (
        <div className="flex flex-wrap items-center gap-2.5">
          <Button
            type="button"
            size="sm"
            variant="secondary"
            disabled={profile.reducedMotion}
            onClick={() => setAutoRotate((s) => !s)}
            aria-pressed={autoRotate}
          >
            {autoRotate ? <Pause className="h-3.5 w-3.5 mr-1" aria-hidden="true" /> : <Play className="h-3.5 w-3.5 mr-1" aria-hidden="true" />}
            {profile.reducedMotion ? "Reduced motion" : autoRotate ? "Pause Spin" : "Auto Spin"}
          </Button>
          <Button
            type="button"
            size="sm"
            variant="ghost"
            onClick={() => {
              setAutoRotate(false);
              setZoomed(false);
              setFrameIdx(0);
            }}
          >
            <RotateCcw className="h-3.5 w-3.5 mr-1" aria-hidden="true" /> Reset
          </Button>
          <input
            type="range"
            min={0}
            max={validFrames.length - 1}
            value={safeIdx}
            aria-label="Rotate 360 frame slider"
            onChange={(e) => setFrameIdx(Number(e.target.value))}
            className="min-w-[120px] flex-1 accent-[var(--ink)]"
          />
        </div>
      ) : null}
    </div>
  );
}
