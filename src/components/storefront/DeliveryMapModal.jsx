import { useCallback, useEffect, useRef, useState } from "react";
import { Crosshair, MapPin, Search } from "lucide-react";
import { Button, Input, Modal } from "../ui/Primitives.jsx";
import { parseNominatimPlace } from "../../lib/storefrontHelpers.js";

const DEFAULT_COORDS = { lat: 12.9716, lon: 77.5946 };

/**
 * Interactive Leaflet + OpenStreetMap Address Picker with draggable location marker,
 * reverse-geocoding, browser GPS permission, explicit lat/lng coordinates,
 * and automatic manual-entry fallback if offline or blocked.
 */
export function DeliveryMapModal({ open, onClose, initialQuery = "", onApplyAddress }) {
  const [searchInput, setSearchInput] = useState(initialQuery);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState("");
  const [results, setResults] = useState([]);
  const [selected, setSelected] = useState(null);
  const [coords, setCoords] = useState(DEFAULT_COORDS);

  const mapContainerRef = useRef(null);
  const leafletRef = useRef({ map: null, marker: null, L: null });

  const reverseGeocodeCoords = useCallback(async (lat, lon) => {
    setCoords({ lat, lon });
    setLoading(true);
    setError("");
    try {
      const url = `https://nominatim.openstreetmap.org/reverse?format=jsonv2&addressdetails=1&lat=${encodeURIComponent(lat)}&lon=${encodeURIComponent(lon)}`;
      const res = await fetch(url, { headers: { Accept: "application/json" } });
      if (!res.ok) throw new Error(`Reverse geocode returned HTTP ${res.status}`);
      const data = await res.json();
      const parsed = parseNominatimPlace(data);
      if (parsed) {
        setSelected(parsed);
        setResults([parsed]);
        if (parsed.displayName) setSearchInput(parsed.displayName);
      } else {
        setSelected((prev) => ({
          ...(prev || {}),
          lat,
          lon,
          displayName: prev?.displayName || `${lat.toFixed(5)}, ${lon.toFixed(5)}`,
        }));
      }
    } catch {
      setSelected((prev) => ({
        ...(prev || {}),
        lat,
        lon,
        displayName: `${lat.toFixed(5)}, ${lon.toFixed(5)}`,
      }));
      setError("Coordinates updated. Network reverse-lookup unavailable — enter street/PIN details manually after closing or applying.");
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    if (!open || !mapContainerRef.current) return;
    let active = true;
    let resizeTimer = null;

    async function initLeaflet() {
      const [{ default: L }] = await Promise.all([
        import("leaflet"),
        import("leaflet/dist/leaflet.css"),
      ]);
      if (!active || !mapContainerRef.current) return;

      if (leafletRef.current.map) {
        leafletRef.current.map.remove();
        leafletRef.current = { map: null, marker: null, L: null };
      }

      const startLat = selected?.lat ?? coords.lat;
      const startLon = selected?.lon ?? coords.lon;
      const map = L.map(mapContainerRef.current, { zoomControl: true, zoomAnimation: false }).setView([startLat, startLon], 14);
      L.tileLayer("https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png", {
        attribution: "&copy; OpenStreetMap contributors",
        maxZoom: 19,
      }).addTo(map);

      const pinIcon = L.divIcon({
        className: "sneakin-map-pin",
        html: `<div style="width:24px;height:24px;border-radius:9999px;background:#f04485;border:3px solid #ffffff;box-shadow:0 3px 10px rgba(0,0,0,0.45);"></div>`,
        iconSize: [24, 24],
        iconAnchor: [12, 12],
      });

      const marker = L.marker([startLat, startLon], { draggable: true, icon: pinIcon }).addTo(map);
      marker.on("dragend", () => {
        const pos = marker.getLatLng();
        reverseGeocodeCoords(pos.lat, pos.lng);
      });
      map.on("click", (ev) => {
        marker.setLatLng(ev.latlng);
        reverseGeocodeCoords(ev.latlng.lat, ev.latlng.lng);
      });

      leafletRef.current = { map, marker, L };
      resizeTimer = setTimeout(() => {
        if (active && leafletRef.current.map === map) {
          map.invalidateSize({ animate: false });
        }
      }, 150);
    }

    initLeaflet();
    return () => {
      active = false;
      if (resizeTimer) clearTimeout(resizeTimer);
      if (leafletRef.current.map) {
        leafletRef.current.map.remove();
        leafletRef.current = { map: null, marker: null, L: null };
      }
    };
    // Initialize map cleanly once per modal open; programmatic updates move existing marker below.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [open]);

  useEffect(() => {
    const { map, marker } = leafletRef.current;
    if (!map || !marker || !selected) return;
    if (Number.isFinite(selected.lat) && Number.isFinite(selected.lon)) {
      marker.setLatLng([selected.lat, selected.lon]);
      map.setView([selected.lat, selected.lon], Math.max(map.getZoom(), 15));
    }
  }, [selected]);

  async function runSearch(queryText) {
    const q = String(queryText || "").trim();
    if (!q) {
      setError("Enter a PIN code, street, landmark, or city to search on the map.");
      return;
    }
    setLoading(true);
    setError("");
    try {
      const url = `https://nominatim.openstreetmap.org/search?format=jsonv2&addressdetails=1&countrycodes=in&limit=5&q=${encodeURIComponent(q)}`;
      const res = await fetch(url, { headers: { Accept: "application/json" } });
      if (!res.ok) throw new Error(`Map search returned HTTP ${res.status}`);
      const rows = await res.json();
      const parsed = (Array.isArray(rows) ? rows : []).map(parseNominatimPlace).filter(Boolean);
      setResults(parsed);
      if (parsed.length > 0) {
        setSelected(parsed[0]);
        setCoords({ lat: parsed[0].lat, lon: parsed[0].lon });
      } else {
        setError("No matching locations found. Drag the marker on the map or enter your address manually.");
      }
    } catch (err) {
      setError(
        err?.message
          ? `Map lookup unavailable (${err.message}). Drag the marker or close to type your address manually.`
          : "Map lookup unavailable. Close to type your address manually."
      );
    } finally {
      setLoading(false);
    }
  }

  function handleUseGps() {
    if (typeof navigator === "undefined" || !navigator.geolocation) {
      setError("Browser geolocation is unavailable on this device. Search by area/PIN, drag the map pin, or type manually.");
      return;
    }
    setLoading(true);
    setError("");
    navigator.geolocation.getCurrentPosition(
      async (pos) => {
        await reverseGeocodeCoords(pos.coords.latitude, pos.coords.longitude);
      },
      (geoErr) => {
        setLoading(false);
        setError(geoErr?.message || "Location permission declined. Search by landmark, drag the pin, or enter manually.");
      },
      { enableHighAccuracy: true, timeout: 10000 }
    );
  }

  const activeLat = selected?.lat ?? coords.lat;
  const activeLon = selected?.lon ?? coords.lon;

  return (
    <Modal open={open} onClose={onClose} title="Select or Update Address via Map" maxWidth="max-w-3xl">
      <div className="space-y-4">
        <p className="text-xs text-[var(--muted-text)]">
          Search a street, landmark, area, or 6-digit PIN code, use GPS, or drag the pink map marker directly to pin your exact coordinates.
        </p>

        <div className="flex flex-wrap gap-2 items-end">
          <div className="flex-1 min-w-[220px]">
            <Input
              label="Search Location on Map"
              placeholder="House/street, landmark, area, or 6-digit PIN"
              value={searchInput}
              onChange={(e) => setSearchInput(e.target.value)}
              onKeyDown={(e) => {
                if (e.key === "Enter") {
                  e.preventDefault();
                  runSearch(searchInput);
                }
              }}
            />
          </div>
          <Button type="button" variant="secondary" disabled={loading} onClick={() => runSearch(searchInput)}>
            <Search className="h-4 w-4" aria-hidden="true" />
            {loading ? "Searching..." : "Search Map"}
          </Button>
          <Button type="button" variant="secondary" disabled={loading} onClick={handleUseGps}>
            <Crosshair className="h-4 w-4" aria-hidden="true" />
            Use Current GPS
          </Button>
        </div>

        {error ? (
          <p className="rounded-lg border border-amber-500/40 bg-amber-500/10 p-3 text-xs text-[var(--warning)]">
            {error}
          </p>
        ) : null}

        <div className="space-y-2">
          <div
            ref={mapContainerRef}
            role="application"
            aria-label="Interactive delivery address map with draggable location marker"
            className="h-64 w-full overflow-hidden rounded-xl border border-[var(--subtle-border)] bg-[var(--soft-surface)] z-0"
          />
          <div className="flex flex-wrap items-center justify-between gap-2 text-xs text-[var(--muted-text)]">
            <span>Tip: Click anywhere on the map or drag the pink pin to adjust location.</span>
            <span className="font-mono font-semibold text-[var(--ink)]">
              Lat: {Number(activeLat).toFixed(5)} • Lng: {Number(activeLon).toFixed(5)}
            </span>
          </div>
        </div>

        {results.length > 0 ? (
          <div className="space-y-2">
            <p className="text-xs font-semibold uppercase tracking-[0.05em] text-[var(--muted-text)]">
              Matching Locations ({results.length})
            </p>
            <div className="max-h-32 overflow-y-auto space-y-1.5 sneakin-scroll-thin">
              {results.map((item, idx) => {
                const isSelected = selected === item;
                return (
                  <button
                    key={`${item.displayName}-${idx}`}
                    type="button"
                    onClick={() => {
                      setSelected(item);
                      if (Number.isFinite(item.lat) && Number.isFinite(item.lon)) {
                        setCoords({ lat: item.lat, lon: item.lon });
                      }
                    }}
                    className={`w-full text-left rounded-lg border px-3 py-2 text-xs transition-colors cursor-pointer ${
                      isSelected
                        ? "border-[var(--ink)] bg-[var(--soft-surface)] font-medium"
                        : "border-[var(--subtle-border)] hover:border-[var(--ink)]"
                    }`}
                  >
                    <span className="flex items-start gap-2">
                      <MapPin className="h-3.5 w-3.5 mt-0.5 shrink-0" aria-hidden="true" />
                      <span>{item.displayName}</span>
                    </span>
                  </button>
                );
              })}
            </div>
          </div>
        ) : null}

        {selected ? (
          <div className="rounded-xl border border-[var(--subtle-border)] bg-[var(--soft-surface)] p-3 grid grid-cols-1 sm:grid-cols-2 gap-2 text-xs">
            <div>
              <span className="text-[var(--muted-text)]">House / Street (Line 1): </span>
              <span className="font-semibold">{selected.line1 || "—"}</span>
            </div>
            <div>
              <span className="text-[var(--muted-text)]">Landmark / Area (Line 2): </span>
              <span className="font-semibold">{selected.line2 || "—"}</span>
            </div>
            <div>
              <span className="text-[var(--muted-text)]">City / State: </span>
              <span className="font-semibold">
                {[selected.city, selected.state].filter(Boolean).join(", ") || "—"}
              </span>
            </div>
            <div>
              <span className="text-[var(--muted-text)]">Detected PIN: </span>
              <span className="font-mono font-semibold">{selected.pincode || "Enter manually"}</span>
            </div>
          </div>
        ) : null}

        <div className="flex justify-end gap-2 border-t border-[var(--subtle-border)] pt-3">
          <Button type="button" variant="secondary" onClick={onClose}>
            Cancel
          </Button>
          <Button
            type="button"
            disabled={!selected}
            onClick={() => {
              if (!selected) return;
              onApplyAddress?.({ ...selected, lat: activeLat, lon: activeLon });
              onClose();
            }}
          >
            Update Delivery Address from Map
          </Button>
        </div>
      </div>
    </Modal>
  );
}
