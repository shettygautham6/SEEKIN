let cachedWebglSupport = null;

/**
 * Safely detect WebGL / WebGL2 availability without throwing or leaking contexts.
 * @returns {boolean}
 */
export function detectWebGLSupport() {
  if (typeof window === "undefined" || typeof document === "undefined") return false;
  if (window.__SEEKIN_FORCE_NO_WEBGL__ === true) return false;
  if (cachedWebglSupport !== null) return cachedWebglSupport;
  try {
    const canvas = document.createElement("canvas");
    const gl =
      canvas.getContext("webgl2", { failIfMajorPerformanceCaveat: false }) ||
      canvas.getContext("webgl", { failIfMajorPerformanceCaveat: false }) ||
      canvas.getContext("experimental-webgl");
    const supported = Boolean(gl && typeof gl.getParameter === "function");
    if (gl && typeof gl.getExtension === "function") {
      gl.getExtension("WEBGL_lose_context")?.loseContext();
    }
    cachedWebglSupport = supported;
    return supported;
  } catch {
    cachedWebglSupport = false;
    return false;
  }
}

export function resetWebGLCacheForTest() {
  cachedWebglSupport = null;
}

/**
 * Evaluate reduced-motion and device capability constraints per 3d-web-experience guidelines.
 */
export function getDevice3DProfile() {
  if (typeof window === "undefined") {
    return { reducedMotion: false, isMobile: false, isLowPower: false, saveData: false, dpr: 1, allowAutoRotate: false };
  }
  const reducedMotion = Boolean(window.matchMedia?.("(prefers-reduced-motion: reduce)")?.matches);
  const isMobile = /iPhone|iPad|Android/i.test(navigator.userAgent || "") || window.innerWidth < 768;
  const saveData = Boolean(navigator.connection?.saveData);
  const cores = Number(navigator.hardwareConcurrency || 8);
  const memory = Number(navigator.deviceMemory || 8);
  const isLowPower = isMobile || saveData || cores <= 4 || memory <= 4;
  return {
    reducedMotion,
    isMobile,
    saveData,
    isLowPower,
    dpr: isMobile || isLowPower ? 1 : 2,
    allowAutoRotate: !reducedMotion && !saveData,
  };
}

/**
 * Evaluate whether photographic frames form an authentic 12-, 24-, or 36-frame 360° sequence.
 * Never treats 6 standard product angles as a complete photographic 360° sequence.
 */
export function classify360Sequence(frames = []) {
  const valid = (Array.isArray(frames) ? frames : []).filter((f) => Boolean(f?.src));
  const count = valid.length;
  if (count >= 36) {
    return { count, tier: "36-frame", isComplete: true, label: "36-frame studio spin" };
  }
  if (count >= 24) {
    return { count, tier: "24-frame", isComplete: true, label: "24-frame studio spin" };
  }
  if (count >= 12) {
    return { count, tier: "12-frame", isComplete: true, label: "12-frame studio spin" };
  }
  return { count, tier: "incomplete", isComplete: false, label: `${count}-frame sequence (minimum 12 required)` };
}

/**
 * Parse a `<model-viewer>` camera-orbit string like `"35deg 75deg 105%"`.
 */
export function parseCameraOrbit(orbitStr = "35deg 75deg 105%") {
  const parts = String(orbitStr || "35deg 75deg 105%").trim().split(/\s+/);
  const parseNum = (token, fallback) => {
    const n = Number.parseFloat(token);
    return Number.isFinite(n) ? n : fallback;
  };
  return {
    thetaDeg: parseNum(parts[0], 35),
    phiDeg: Math.min(180, Math.max(0, parseNum(parts[1], 75))),
    radiusPct: Math.min(180, Math.max(60, parseNum(parts[2], 105))),
  };
}

export function formatCameraOrbit({ thetaDeg = 35, phiDeg = 75, radiusPct = 105 } = {}) {
  const clampedPhi = Math.round(Math.min(180, Math.max(0, phiDeg)));
  const clampedRadius = Math.round(Math.min(180, Math.max(60, radiusPct)));
  return `${Math.round(thetaDeg)}deg ${clampedPhi}deg ${clampedRadius}%`;
}

export const CAMERA_ORBIT_PRESETS = Object.freeze([
  { value: "35deg 75deg 105%", label: "Hero 3/4 Angle (35° 75°)" },
  { value: "0deg 84deg 105%", label: "Lateral Side Profile (0° 84°)" },
  { value: "48deg 72deg 105%", label: "Front Three-Quarter (48° 72°)" },
  { value: "-90deg 82deg 105%", label: "Heel Profile (-90° 82°)" },
  { value: "0deg 12deg 112%", label: "Top-Down View (0° 12°)" },
]);

/**
 * Configure local Draco WASM decoder path cleanly before loading @google/model-viewer.
 */
let modelViewerPromise = null;
export function loadModelViewerOnce() {
  if (typeof window !== "undefined") {
    window.ModelViewerElement = window.ModelViewerElement || {};
    if (!window.ModelViewerElement.dracoDecoderLocation) {
      window.ModelViewerElement.dracoDecoderLocation = "/draco/";
    }
  }
  if (!modelViewerPromise) {
    modelViewerPromise = import("@google/model-viewer");
  }
  return modelViewerPromise;
}

export const STUDIO_DEMO_HOTSPOTS = Object.freeze([
  {
    id: "hotspot-upper",
    title: "Breathable Knit Mesh Upper",
    detail: "Engineered two-tone open-cell weave modeled for airflow and contoured forefoot flexibility.",
    position: "0.02m 0.065m 0.048m",
    normal: "0m 0.35m 0.94m",
  },
  {
    id: "hotspot-collar",
    title: "Padded Heel Collar & Pull Loops",
    detail: "High-profile tongue and heel webbing tabs aid quick step-in alignment and ankle comfort.",
    position: "-0.085m 0.11m 0.015m",
    normal: "-0.3m 0.85m 0.42m",
  },
  {
    id: "hotspot-sole",
    title: "Lightweight Cushioned Midsole",
    detail: "Sculpted single-density foam midsole paired with linear outsole ribbing.",
    position: "0.0m 0.016m 0.046m",
    normal: "0m -0.2m 0.98m",
  },
]);
