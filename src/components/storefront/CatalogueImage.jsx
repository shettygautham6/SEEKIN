import { useState } from "react";
import { ImageOff } from "lucide-react";

export function CatalogueImage({ src, alt, className, priority = false, srcSet, sizes, fallbackLabel }) {
  const [failedSource, setFailedSource] = useState(null);
  if (!src || failedSource === src) {
    return (
      <span className={`catalogue-image-fallback ${className || ""}`}
        role={alt ? "img" : undefined} aria-label={alt ? `Image unavailable: ${alt}` : undefined}
        aria-hidden={alt ? undefined : true}>
        <ImageOff size={28} aria-hidden="true" />
        {fallbackLabel ? <span className="catalogue-image-fallback__label">{fallbackLabel}</span> : null}
      </span>
    );
  }
  return <img src={src} srcSet={srcSet} sizes={sizes} alt={alt} className={className}
    loading={priority ? "eager" : "lazy"} fetchPriority={priority ? "high" : undefined}
    decoding={priority ? "sync" : "async"} onError={() => setFailedSource(src)} />;
}
