import { useState } from "react";
import { Crosshair, MapPin, Search } from "lucide-react";
import { Button, Input, Modal } from "../ui/Primitives.jsx";
import { buildOsmEmbedUrl, parseNominatimPlace } from "../../lib/storefrontHelpers.js";

/**
 * Interactive Map Location Picker powered by OpenStreetMap embed + Nominatim search/reverse-geocode.
 * Works cleanly with zero paid API keys and degrades gracefully to manual typing if offline/blocked.
 */
export function DeliveryMapModal({ open, onClose, initialQuery = "", onApplyAddress }) {
  const [searchInput, setSearchInput] = useState(initialQuery);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState("");
  const [results, setResults] = useState([]);
  const [selected, setSelected] = useState(null);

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
      } else {
        setSelected(null);
        setError("No matching locations found. Try adding your landmark, city, or 6-digit PIN code.");
      }
    } catch (err) {
      setError(
        err?.message
          ? `Map lookup unavailable (${err.message}). Close to type your address manually.`
          : "Map lookup unavailable. Close to type your address manually."
      );
    } finally {
      setLoading(false);
    }
  }

  function handleUseGps() {
    if (typeof navigator === "undefined" || !navigator.geolocation) {
      setError("Browser geolocation is unavailable on this device. Search by area/PIN or type manually.");
      return;
    }
    setLoading(true);
    setError("");
    navigator.geolocation.getCurrentPosition(
      async (pos) => {
        try {
          const { latitude, longitude } = pos.coords;
          const url = `https://nominatim.openstreetmap.org/reverse?format=jsonv2&addressdetails=1&lat=${encodeURIComponent(latitude)}&lon=${encodeURIComponent(longitude)}`;
          const res = await fetch(url, { headers: { Accept: "application/json" } });
          if (!res.ok) throw new Error(`Reverse geocode returned HTTP ${res.status}`);
          const data = await res.json();
          const parsed = parseNominatimPlace(data);
          if (!parsed) throw new Error("Unable to parse street details from GPS coordinates");
          setResults([parsed]);
          setSelected(parsed);
          if (parsed.displayName) setSearchInput(parsed.displayName);
        } catch (err) {
          setError(err?.message || "Unable to fetch address for your GPS coordinates.");
        } finally {
          setLoading(false);
        }
      },
      (geoErr) => {
        setLoading(false);
        setError(geoErr?.message || "Location permission declined. Search by landmark or enter manually.");
      },
      { enableHighAccuracy: true, timeout: 10000 }
    );
  }

  const embedUrl = selected ? buildOsmEmbedUrl(selected.lat, selected.lon) : "";

  return (
    <Modal open={open} onClose={onClose} title="Select or Update Address via Map" maxWidth="max-w-3xl">
      <div className="space-y-4">
        <p className="text-xs text-[var(--muted-text)]">
          Search a street, landmark, area, or 6-digit PIN code, or use your current GPS location to populate delivery address fields and verify PIN serviceability.
        </p>

        <div className="flex flex-wrap gap-2 items-end">
          <div className="flex-1 min-w-[220px]">
            <Input
              label="Search Location on Map"
              placeholder="Street, area, landmark, or 6-digit PIN"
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

        {results.length > 0 ? (
          <div className="space-y-2">
            <p className="text-xs font-semibold uppercase tracking-[0.05em] text-[var(--muted-text)]">
              Matching Locations ({results.length})
            </p>
            <div className="max-h-36 overflow-y-auto space-y-1.5">
              {results.map((item, idx) => {
                const isSelected = selected === item;
                return (
                  <button
                    key={`${item.displayName}-${idx}`}
                    type="button"
                    onClick={() => setSelected(item)}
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

        {embedUrl ? (
          <div className="space-y-3">
            <div className="overflow-hidden rounded-xl border border-[var(--subtle-border)]">
              <iframe
                title="Selected delivery location map preview"
                src={embedUrl}
                className="h-64 w-full border-0"
                loading="lazy"
                referrerPolicy="no-referrer-when-downgrade"
              />
            </div>

            <div className="rounded-xl border border-[var(--subtle-border)] bg-[var(--soft-surface)] p-3 grid grid-cols-1 sm:grid-cols-2 gap-2 text-xs">
              <div>
                <span className="text-[var(--muted-text)]">Line 1: </span>
                <span className="font-semibold">{selected.line1 || "—"}</span>
              </div>
              <div>
                <span className="text-[var(--muted-text)]">Area / Line 2: </span>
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
                <span className="font-mono font-semibold">{selected.pincode || "Not in map metadata"}</span>
              </div>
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
              onApplyAddress?.(selected);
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
