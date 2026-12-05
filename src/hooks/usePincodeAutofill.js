import { useCallback, useRef, useState } from "react";
import { checkPincode } from "../services/storefrontApi.js";
import { normalizePincodeInput } from "../lib/storefrontHelpers.js";

/**
 * Shared PIN code auto-fill hook for Checkout and Customer Address forms.
 * Sanitizes 6-digit PIN input, queries storefront_check_pincode, prevents stale async
 * races, and resolves city/state/serviceability details automatically.
 */
export function usePincodeAutofill({ onPinChange, onResolved }) {
  const latestPinRef = useRef("");
  const [status, setStatus] = useState({ loading: false, result: null, error: "" });

  const handlePincodeInput = useCallback(
    async (rawValue) => {
      const pin = normalizePincodeInput(rawValue);
      latestPinRef.current = pin;
      onPinChange?.(pin);

      if (pin.length < 6) {
        setStatus({ loading: false, result: null, error: "" });
        return;
      }

      setStatus({ loading: true, result: null, error: "" });
      try {
        const res = await checkPincode(pin);
        if (latestPinRef.current !== pin) return;
        setStatus({ loading: false, result: res, error: "" });
        if (res?.valid && res?.serviceable) {
          onResolved?.(res);
        }
      } catch (err) {
        if (latestPinRef.current !== pin) return;
        setStatus({ loading: false, result: null, error: err?.message || "PIN lookup failed" });
      }
    },
    [onPinChange, onResolved]
  );

  const resetLookup = useCallback(() => {
    latestPinRef.current = "";
    setStatus({ loading: false, result: null, error: "" });
  }, []);

  return {
    pinStatus: status,
    handlePincodeInput,
    resetLookup,
  };
}
