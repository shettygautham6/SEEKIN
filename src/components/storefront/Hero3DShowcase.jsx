import { useEffect, useRef, useState } from "react";
import { Box, Pause, Play } from "lucide-react";
import {
  detectWebGLSupport,
  formatCameraOrbit,
  getDevice3DProfile,
  loadModelViewerOnce,
} from "../../lib/web3d.js";

const HERO_VARIANTS = Object.freeze([
  { label: "Street", glbVariant: "street", swatch: "#F04485", poster: "/product-media/products/seekin-3d-studio-demo/street/gallery/02-three-quarter.webp" },
  { label: "Midnight", glbVariant: "midnight", swatch: "#1D73C4", poster: "/product-media/products/seekin-3d-studio-demo/midnight/gallery/02-three-quarter.webp" },
  { label: "Beach", glbVariant: "beach", swatch: "#C89598", poster: "/product-media/products/seekin-3d-studio-demo/beach/gallery/02-three-quarter.webp" },
]);

/**
 * Deferred, WebGL-guarded Interactive 3D Hero Showcase for the SEEKIN Homepage.
 * Uses the CC-BY 4.0 Draco+WebP sneaker model with static studio image fallback on non-WebGL
 * or save-data devices, offscreen IntersectionObserver pause, and reduced-motion respect.
 */
export function Hero3DShowcase() {
  const [selectedVariant, setSelectedVariant] = useState(HERO_VARIANTS[0]);
  const [webglSupported, setWebglSupported] = useState(() => detectWebGLSupport());
  const [viewerReady, setViewerReady] = useState(false);
  const [modelLoaded, setModelLoaded] = useState(false);
  const [paused, setPaused] = useState(false);
  const [inView, setInView] = useState(true);

  const stageRef = useRef(null);
  const mvRef = useRef(null);
  const profile = getDevice3DProfile();

  // Defer 3D runtime init until after first paint cleanly
  useEffect(() => {
    if (!webglSupported || profile.saveData) return undefined;

    let cancelled = false;
    const init = () => {
      loadModelViewerOnce()
        .then(() => {
          if (!cancelled) setViewerReady(true);
        })
        .catch(() => {
          if (!cancelled) setWebglSupported(false);
        });
    };

    const idleId =
      typeof window.requestIdleCallback === "function"
        ? window.requestIdleCallback(init, { timeout: 600 })
        : window.setTimeout(init, 120);

    return () => {
      cancelled = true;
      if (typeof window.cancelIdleCallback === "function" && typeof idleId === "number") {
        window.cancelIdleCallback(idleId);
      } else {
        window.clearTimeout(idleId);
      }
    };
  }, [webglSupported, profile.saveData]);

  useEffect(() => {
    const el = stageRef.current;
    if (!el || typeof IntersectionObserver === "undefined") return undefined;
    const io = new IntersectionObserver(
      (entries) => setInView(entries[0]?.isIntersecting ?? true),
      { threshold: 0.1 }
    );
    io.observe(el);
    return () => io.disconnect();
  }, []);

  useEffect(() => {
    const mv = mvRef.current;
    if (!mv || !viewerReady) return undefined;
    const applyVariant = () => {
      setModelLoaded(true);
      const list = mv.availableVariants || [];
      const match = list.find((v) => v.toLowerCase() === selectedVariant.glbVariant);
      if (match) mv.variantName = match;
    };
    mv.addEventListener("load", applyVariant);
    if (mv.loaded) applyVariant();
    return () => mv.removeEventListener("load", applyVariant);
  }, [viewerReady, selectedVariant.glbVariant]);

  useEffect(() => {
    const mv = mvRef.current;
    if (!mv || !modelLoaded) return;
    const list = mv.availableVariants || [];
    const match = list.find((v) => v.toLowerCase() === selectedVariant.glbVariant);
    if (match) mv.variantName = match;
  }, [modelLoaded, selectedVariant]);

  // Subtle mouse-responsive parallax shift when motion is enabled
  function handlePointerMove(e) {
    if (profile.reducedMotion || !modelLoaded || !mvRef.current || !stageRef.current) return;
    const rect = stageRef.current.getBoundingClientRect();
    const nx = ((e.clientX - rect.left) / Math.max(1, rect.width) - 0.5) * 2;
    const ny = ((e.clientY - rect.top) / Math.max(1, rect.height) - 0.5) * 2;
    mvRef.current.cameraOrbit = formatCameraOrbit({
      thetaDeg: 42 + nx * 16,
      phiDeg: 72 + ny * 8,
      radiusPct: 102,
    });
  }

  function handlePointerLeave() {
    if (!mvRef.current || !modelLoaded) return;
    mvRef.current.cameraOrbit = "42deg 72deg 102%";
  }

  const autoRotateActive = !paused && !profile.reducedMotion && inView;

  return (
    <div
      ref={stageRef}
      onMouseMove={handlePointerMove}
      onMouseLeave={handlePointerLeave}
      className="relative flex flex-col justify-between rounded-2xl border border-white/15 bg-gradient-to-br from-white/10 via-white/[0.04] to-transparent p-4 md:p-5"
    >
      <div className="flex items-center justify-between gap-2 text-xs text-zinc-200 z-10">
        <span className="inline-flex items-center gap-1.5 rounded-full border border-white/20 bg-black/40 px-2.5 py-1 text-[11px] font-semibold">
          <Box className="h-3.5 w-3.5 text-[var(--energy-pink)]" aria-hidden="true" />
          3D Studio Tech Demo
        </span>
        {webglSupported && viewerReady ? (
          <button
            type="button"
            disabled={profile.reducedMotion}
            onClick={() => setPaused((p) => !p)}
            aria-label={paused ? "Resume 3D hero rotation" : "Pause 3D hero rotation"}
            className="inline-flex h-9 w-9 items-center justify-center rounded-full border border-white/20 bg-black/40 text-white hover:bg-white/15 cursor-pointer disabled:opacity-50"
          >
            {autoRotateActive ? <Pause className="h-3.5 w-3.5" aria-hidden="true" /> : <Play className="h-3.5 w-3.5" aria-hidden="true" />}
          </button>
        ) : null}
      </div>

      <div className="relative h-[260px] sm:h-[320px] md:h-[360px] w-full flex items-center justify-center">
        {webglSupported && viewerReady ? (
          <model-viewer
            ref={mvRef}
            src="/models/seekin-studio-sneaker-demo.glb"
            poster={selectedVariant.poster}
            alt={`Interactive 3D SEEKIN Studio Runner technical demonstration (${selectedVariant.label})`}
            camera-controls
            disable-zoom
            auto-rotate={autoRotateActive ? "" : undefined}
            rotation-per-second="16deg"
            camera-orbit="42deg 72deg 102%"
            shadow-intensity="0.95"
            shadow-softness="0.85"
            tone-mapping="neutral"
            exposure="1.15"
            interaction-prompt="none"
            touch-action="pan-y"
            style={{ width: "100%", height: "100%", backgroundColor: "transparent" }}
          />
        ) : (
          <img
            src={selectedVariant.poster}
            alt={`SEEKIN Studio Runner studio preview (${selectedVariant.label})`}
            className={`max-h-full max-w-full object-contain drop-shadow-[0_24px_32px_rgba(0,0,0,0.5)] ${
              profile.reducedMotion ? "" : "transition-transform duration-500 hover:scale-[1.03]"
            }`}
            loading="eager"
          />
        )}
      </div>

      <div className="flex flex-wrap items-center justify-between gap-2 pt-2 border-t border-white/10 text-xs text-zinc-300 z-10">
        <div className="flex flex-wrap items-center gap-2" role="group" aria-label="Hero 3D colourways">
          <span className="text-[11px] uppercase tracking-wider text-zinc-400">Finish:</span>
          {HERO_VARIANTS.map((variant) => {
            const active = selectedVariant.label === variant.label;
            return (
              <button
                key={variant.label}
                type="button"
                aria-pressed={active}
                onClick={() => setSelectedVariant(variant)}
                className={`inline-flex items-center gap-1.5 rounded-full border px-2.5 py-1 text-[11px] font-semibold transition-colors cursor-pointer ${
                  active ? "border-white bg-white text-[#161616]" : "border-white/25 bg-black/30 text-zinc-200 hover:border-white/60"
                }`}
              >
                <span className="h-2.5 w-2.5 rounded-full border border-black/20" style={{ backgroundColor: variant.swatch }} aria-hidden="true" />
                {variant.label}
              </button>
            );
          })}
        </div>
        <span className="text-[10px] text-zinc-400">CC-BY 4.0 Shopify GLB • Drag to spin</span>
      </div>
    </div>
  );
}
