import { useEffect, useRef, useState } from "react";
import { Box, Compass, Expand, Minimize2, Pause, Play, RotateCcw, ZoomIn, ZoomOut } from "lucide-react";
import { Badge, Button } from "../ui/Primitives.jsx";
import { CatalogueImage } from "./CatalogueImage.jsx";
import { Photographic360Viewer } from "./Photographic360Viewer.jsx";
import {
  detectWebGLSupport,
  formatCameraOrbit,
  getDevice3DProfile,
  loadModelViewerOnce,
  parseCameraOrbit,
  STUDIO_DEMO_HOTSPOTS,
} from "../../lib/web3d.js";

/**
 * Lazy-loaded interactive 3D (.glb/.gltf via @google/model-viewer) & photographic 360° viewer.
 * Defers WebGL runtime until rendered, handles WebGL absence cleanly, syncs KHR_materials_variants,
 * pauses offscreen auto-rotation, and exposes accessible camera/zoom/hotspot controls.
 */
export function Product3DAnd360Viewer({
  modelSrc = "",
  posterSrc = "",
  spinFrames = [],
  productTitle = "Product",
  colorLabel = "",
  materialVariantName = "",
  defaultCameraOrbit = "35deg 75deg 105%",
  autoRotateDefault = true,
  hotspots = [],
  attributionText = "",
  demoLabel = false,
  preferredMode = "auto",
}) {
  const has3D = Boolean(modelSrc);
  const validSpin = (Array.isArray(spinFrames) ? spinFrames : []).filter((f) => Boolean(f?.src));
  const webglSupported = has3D ? detectWebGLSupport() : false;
  const profile = getDevice3DProfile();

  const resolvedDefaultMode =
    preferredMode === "360" && validSpin.length > 0
      ? "360"
      : preferredMode === "3d" && has3D && webglSupported
        ? "3d"
        : has3D && webglSupported
          ? "3d"
          : "360";

  const [modeOverride, setModeOverride] = useState({ key: `${modelSrc}|${validSpin.length}`, mode: null });
  const modeKey = `${modelSrc}|${validSpin.length}|${preferredMode}`;
  const mode =
    modeOverride.key === modeKey && modeOverride.mode
      ? modeOverride.mode
      : resolvedDefaultMode;
  const setMode = (nextMode) => setModeOverride({ key: modeKey, mode: nextMode });

  const modelLoadKey = `${modelSrc}|${mode}`;
  const [modelReady, setModelReady] = useState(false);
  const [loadState, setLoadState] = useState({ key: modelLoadKey, loaded: false, progress: 0, error: "" });
  const [autoRotate, setAutoRotate] = useState(Boolean(autoRotateDefault && profile.allowAutoRotate));
  const [showHotspots, setShowHotspots] = useState(true);
  const [activeHotspotId, setActiveHotspotId] = useState("");
  const [scrollZoomEnabled, setScrollZoomEnabled] = useState(false);
  const [isFullscreen, setIsFullscreen] = useState(false);
  const [inView, setInView] = useState(true);

  const modelLoaded = loadState.key === modelLoadKey ? loadState.loaded : false;
  const loadProgress = loadState.key === modelLoadKey ? loadState.progress : 0;
  const modelError = loadState.key === modelLoadKey ? loadState.error : "";

  const stageRef = useRef(null);
  const viewerRef = useRef(null);

  const activeHotspots =
    Array.isArray(hotspots) && hotspots.length > 0
      ? hotspots
      : demoLabel && has3D
        ? STUDIO_DEMO_HOTSPOTS
        : [];

  useEffect(() => {
    if (mode !== "3d" || !has3D || !webglSupported) return undefined;
    let active = true;
    loadModelViewerOnce()
      .then(() => {
        if (active) setModelReady(true);
      })
      .catch(() => {
        if (active) {
          setLoadState({
            key: modelLoadKey,
            loaded: false,
            progress: 0,
            error: "Interactive 3D viewer could not initialize in this browser.",
          });
        }
      });
    return () => {
      active = false;
    };
  }, [mode, has3D, webglSupported, modelLoadKey]);

  // Pause auto-rotation when offscreen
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

  // Wire model-viewer progress, load, error & initial KHR_materials_variants
  useEffect(() => {
    const el = viewerRef.current;
    if (!el || !modelReady || mode !== "3d") return undefined;

    const syncVariant = () => {
      if (!materialVariantName) return;
      const available = el.availableVariants || [];
      const match = available.find((v) => v.toLowerCase() === materialVariantName.toLowerCase());
      if (match) el.variantName = match;
    };

    const onProgress = (e) => {
      const ratio = Number(e?.detail?.totalProgress ?? 0);
      setLoadState((prev) => ({
        key: modelLoadKey,
        loaded: prev.key === modelLoadKey ? prev.loaded : false,
        progress: Math.round(Math.min(1, Math.max(0, ratio)) * 100),
        error: "",
      }));
    };
    const onLoad = () => {
      setLoadState({ key: modelLoadKey, loaded: true, progress: 100, error: "" });
      syncVariant();
    };
    const onError = () => {
      setLoadState({
        key: modelLoadKey,
        loaded: false,
        progress: 0,
        error: "Failed to load interactive 3D geometry. Photographic fallback shown.",
      });
    };

    el.addEventListener("progress", onProgress);
    el.addEventListener("load", onLoad);
    el.addEventListener("error", onError);
    if (el.loaded) onLoad();

    return () => {
      el.removeEventListener("progress", onProgress);
      el.removeEventListener("load", onLoad);
      el.removeEventListener("error", onError);
    };
  }, [modelReady, mode, modelSrc, materialVariantName, modelLoadKey]);

  // Live colourway switching on an already-loaded model
  useEffect(() => {
    const el = viewerRef.current;
    if (!el || !modelLoaded || !materialVariantName) return;
    const available = el.availableVariants || [];
    const match = available.find((v) => v.toLowerCase() === materialVariantName.toLowerCase());
    if (match) {
      el.variantName = match;
    }
  }, [modelLoaded, materialVariantName]);

  useEffect(() => {
    function onFsChange() {
      setIsFullscreen(Boolean(document.fullscreenElement));
    }
    document.addEventListener("fullscreenchange", onFsChange);
    return () => document.removeEventListener("fullscreenchange", onFsChange);
  }, []);

  function adjustZoom(deltaPct) {
    const el = viewerRef.current;
    if (!el) return;
    const cur = parseCameraOrbit(el.cameraOrbit || defaultCameraOrbit);
    el.cameraOrbit = formatCameraOrbit({ ...cur, radiusPct: cur.radiusPct + deltaPct });
  }

  function resetCamera() {
    const el = viewerRef.current;
    if (!el) return;
    el.cameraOrbit = defaultCameraOrbit;
    el.fieldOfView = "auto";
    setActiveHotspotId("");
  }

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
      // Ignore fullscreen denial in headless/sandbox environments
    }
  }

  const effectiveAutoRotate = autoRotate && inView && !profile.reducedMotion;

  return (
    <div ref={stageRef} className={`space-y-3 ${isFullscreen ? "bg-[var(--surface)] p-4 flex flex-col justify-center" : ""}`}>
      <div className="flex flex-wrap items-center justify-between gap-2">
        <div className="flex flex-wrap gap-1.5" role="tablist" aria-label="Interactive view modes">
          {has3D ? (
            <button
              type="button"
              role="tab"
              aria-selected={mode === "3d"}
              disabled={!webglSupported}
              onClick={() => setMode("3d")}
              className={`min-h-[40px] rounded-lg px-3 text-xs font-semibold inline-flex items-center gap-1.5 cursor-pointer disabled:opacity-50 ${
                mode === "3d" ? "bg-[var(--ink)] text-[var(--ink-inverse)]" : "border border-[var(--subtle-border)]"
              }`}
            >
              <Box className="h-3.5 w-3.5" aria-hidden="true" />
              {webglSupported ? "True 3D Model" : "3D Unavailable (No WebGL)"}
            </button>
          ) : null}
          {validSpin.length > 0 ? (
            <button
              type="button"
              role="tab"
              aria-selected={mode === "360"}
              onClick={() => setMode("360")}
              className={`min-h-[40px] rounded-lg px-3 text-xs font-semibold inline-flex items-center gap-1.5 cursor-pointer ${
                mode === "360" ? "bg-[var(--ink)] text-[var(--ink-inverse)]" : "border border-[var(--subtle-border)]"
              }`}
            >
              <Compass className="h-3.5 w-3.5" aria-hidden="true" /> Photographic 360° ({validSpin.length}f)
            </button>
          ) : null}
        </div>
        <Badge tone="neutral">{demoLabel ? "Interactive 3D Tech Demo" : "Interactive Product View"}</Badge>
      </div>

      {has3D && !webglSupported ? (
        <div role="status" className="rounded-xl border border-[var(--subtle-border)] bg-[var(--soft-surface)] px-3 py-2 text-xs text-[var(--muted-text)]">
          WebGL 3D hardware acceleration is unavailable in this browser. Showing safe photographic fallback instead.
        </div>
      ) : null}

      {mode === "3d" && has3D && webglSupported ? (
        <div className="space-y-3">
          <div className="relative aspect-square rounded-2xl border border-[var(--subtle-border)] bg-[#f3f4f6] overflow-hidden flex items-center justify-center">
            {modelError ? (
              <div className="p-6 text-center space-y-3">
                {posterSrc ? (
                  <CatalogueImage src={posterSrc} alt={productTitle} className="mx-auto max-h-60 object-contain" />
                ) : null}
                <p className="text-xs text-[var(--error)]">{modelError}</p>
                {validSpin.length > 0 ? (
                  <Button size="sm" variant="secondary" onClick={() => setMode("360")}>
                    Switch to Photographic 360°
                  </Button>
                ) : null}
              </div>
            ) : modelReady ? (
              <model-viewer
                ref={viewerRef}
                src={modelSrc}
                poster={posterSrc}
                alt={`Interactive 3D model of ${productTitle}${colorLabel ? ` in ${colorLabel}` : ""}`}
                camera-controls
                auto-rotate={effectiveAutoRotate ? "" : undefined}
                rotation-per-second="18deg"
                disable-zoom={!scrollZoomEnabled ? "" : undefined}
                camera-orbit={defaultCameraOrbit}
                min-camera-orbit="auto 0deg auto"
                max-camera-orbit="auto 180deg auto"
                shadow-intensity="0.85"
                shadow-softness="0.85"
                tone-mapping="neutral"
                exposure="1.05"
                interaction-prompt="auto"
                touch-action="pan-y"
                style={{ width: "100%", height: "100%", backgroundColor: "#f3f4f6" }}
              >
                {showHotspots &&
                  activeHotspots.map((hs, idx) => (
                    <button
                      key={hs.id || idx}
                      slot={`hotspot-${idx + 1}`}
                      type="button"
                      data-position={hs.position}
                      data-normal={hs.normal}
                      aria-label={`Inspect feature: ${hs.title}`}
                      aria-expanded={activeHotspotId === hs.id}
                      onClick={() => setActiveHotspotId((cur) => (cur === hs.id ? "" : hs.id))}
                      className="h-6 w-6 rounded-full border-2 border-white bg-[var(--energy-pink)] text-[10px] font-bold text-white shadow-md transition-transform hover:scale-110 focus:outline-none focus:ring-2 focus:ring-[var(--ink)] cursor-pointer"
                    >
                      +
                    </button>
                  ))}
              </model-viewer>
            ) : (
              <div className="flex flex-col items-center gap-2 p-6 text-center">
                {posterSrc ? <img src={posterSrc} alt="" className="max-h-48 object-contain opacity-65" /> : null}
                <p className="text-xs font-medium text-[var(--muted-text)]">Initializing 3D studio engine...</p>
              </div>
            )}

            {modelReady && !modelLoaded && !modelError ? (
              <div
                aria-live="polite"
                className="pointer-events-none absolute top-3 left-3 right-3 rounded-lg bg-[var(--surface)]/95 border border-[var(--subtle-border)] px-3 py-2 text-xs"
              >
                <div className="flex justify-between font-medium mb-1">
                  <span>Loading compressed 3D model...</span>
                  <span className="tabular-nums">{loadProgress}%</span>
                </div>
                <div className="h-1.5 w-full rounded-full bg-[var(--soft-surface)] overflow-hidden">
                  <div className="h-full bg-[var(--ink)] transition-all duration-150" style={{ width: `${Math.max(8, loadProgress)}%` }} />
                </div>
              </div>
            ) : null}

            {activeHotspotId ? (
              (() => {
                const currentHs = activeHotspots.find((h) => h.id === activeHotspotId);
                if (!currentHs) return null;
                return (
                  <div
                    role="region"
                    aria-label={currentHs.title}
                    className="absolute bottom-3 left-3 right-3 sm:right-auto sm:max-w-xs rounded-xl border border-[var(--subtle-border)] bg-[var(--surface)]/95 p-3 shadow-lg text-xs"
                  >
                    <div className="flex items-start justify-between gap-2">
                      <p className="font-bold text-[var(--ink)]">{currentHs.title}</p>
                      <button
                        type="button"
                        onClick={() => setActiveHotspotId("")}
                        className="text-[11px] font-semibold underline text-[var(--muted-text)] cursor-pointer"
                      >
                        Close
                      </button>
                    </div>
                    <p className="mt-1 text-[var(--muted-text)] leading-relaxed">{currentHs.detail}</p>
                  </div>
                );
              })()
            ) : null}
          </div>

          {/* Accessible 3D Camera, Zoom, Rotation, Hotspots & Fullscreen Controls */}
          <div className="flex flex-wrap items-center justify-between gap-2">
            <div className="flex flex-wrap items-center gap-1.5">
              <Button
                type="button"
                size="sm"
                variant="secondary"
                disabled={profile.reducedMotion}
                aria-pressed={effectiveAutoRotate}
                onClick={() => setAutoRotate((prev) => !prev)}
              >
                {effectiveAutoRotate ? <Pause className="h-3.5 w-3.5 mr-1" aria-hidden="true" /> : <Play className="h-3.5 w-3.5 mr-1" aria-hidden="true" />}
                {profile.reducedMotion ? "Reduced motion" : effectiveAutoRotate ? "Pause 3D" : "Auto-Rotate"}
              </Button>
              <Button type="button" size="sm" variant="secondary" aria-label="Zoom in 3D model" onClick={() => adjustZoom(-14)}>
                <ZoomIn className="h-3.5 w-3.5" aria-hidden="true" />
              </Button>
              <Button type="button" size="sm" variant="secondary" aria-label="Zoom out 3D model" onClick={() => adjustZoom(14)}>
                <ZoomOut className="h-3.5 w-3.5" aria-hidden="true" />
              </Button>
              <Button type="button" size="sm" variant="secondary" aria-label="Reset 3D camera" onClick={resetCamera}>
                <RotateCcw className="h-3.5 w-3.5 mr-1" aria-hidden="true" /> Reset
              </Button>
              <Button
                type="button"
                size="sm"
                variant={scrollZoomEnabled ? "primary" : "ghost"}
                aria-pressed={scrollZoomEnabled}
                onClick={() => setScrollZoomEnabled((v) => !v)}
                title="Keep wheel zoom off while scrolling the page, or enable wheel/pinch zoom here"
              >
                {scrollZoomEnabled ? "Wheel/Pinch On" : "Lock Page Scroll"}
              </Button>
            </div>
            <div className="flex items-center gap-1.5">
              {activeHotspots.length > 0 ? (
                <Button type="button" size="sm" variant="ghost" aria-pressed={showHotspots} onClick={() => setShowHotspots((v) => !v)}>
                  {showHotspots ? "Hide Hotspots" : "Show Hotspots"}
                </Button>
              ) : null}
              <Button type="button" size="sm" variant="secondary" aria-label={isFullscreen ? "Exit 3D fullscreen" : "Enter 3D fullscreen"} onClick={toggleFullscreen}>
                {isFullscreen ? <Minimize2 className="h-3.5 w-3.5" aria-hidden="true" /> : <Expand className="h-3.5 w-3.5" aria-hidden="true" />}
              </Button>
            </div>
          </div>

          {activeHotspots.length > 0 ? (
            <div className="grid grid-cols-1 sm:grid-cols-3 gap-2">
              {activeHotspots.map((hs) => (
                <button
                  key={`pill-${hs.id}`}
                  type="button"
                  onClick={() => {
                    setShowHotspots(true);
                    setActiveHotspotId(hs.id);
                  }}
                  className={`text-left rounded-xl border px-3 py-2 text-xs transition-colors cursor-pointer ${
                    activeHotspotId === hs.id
                      ? "border-[var(--ink)] bg-[var(--soft-surface)]"
                      : "border-[var(--subtle-border)] hover:border-[var(--control-border)]"
                  }`}
                >
                  <p className="font-semibold text-[var(--ink)]">{hs.title}</p>
                  <p className="text-[11px] text-[var(--muted-text)] line-clamp-2 mt-0.5">{hs.detail}</p>
                </button>
              ))}
            </div>
          ) : null}

          {attributionText ? (
            <p className="text-[11px] text-[var(--muted-text)]">{attributionText}</p>
          ) : null}
        </div>
      ) : validSpin.length > 0 ? (
        <Photographic360Viewer
          frames={validSpin}
          posterSrc={posterSrc}
          productTitle={productTitle}
          colorLabel={colorLabel}
          demoLabel={demoLabel}
        />
      ) : posterSrc ? (
        <div className="aspect-square rounded-2xl border border-[var(--subtle-border)] bg-[var(--soft-surface)] p-6 flex items-center justify-center">
          <CatalogueImage src={posterSrc} alt={productTitle} className="max-h-full max-w-full object-contain" />
        </div>
      ) : null}
    </div>
  );
}
