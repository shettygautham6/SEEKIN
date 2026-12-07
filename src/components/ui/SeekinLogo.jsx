/**
 * Original SNEAKIN vector brand mark inspired by ref/Dynamic Sneaker Logo Banner.png
 * (ribbon-S sneaker emblem + bold italic SNEAKIN wordmark with #F04485 crimson-pink N accent).
 */
export function SeekinLogo({ className = "h-8 w-auto", showTagline = false }) {
  return (
    <span className="inline-flex items-center gap-2.5 select-none">
      <svg
        viewBox="0 0 226 56"
        className={className}
        role="img"
        aria-label="SNEAKIN — Best or Nothing"
      >
        <path
          d="M14 39 C22 39, 31 35, 34 29 C37 23, 27 21, 21 18 C15 15, 17 9, 27 9 L44 9 L39 15 L27 15 C23 15, 22 17, 26 19 C34 22, 43 25, 39 34 C36 41, 25 45, 10 45 Z"
          fill="currentColor"
        />
        <path
          d="M8 44 C20 44, 33 41, 38 33 L42 35 C36 44, 22 48, 6 48 Z"
          fill="var(--energy-pink)"
        />
        <path
          d="M17 31 L27 27 L31 29 L20 33 Z"
          fill="var(--energy-pink)"
        />
        <text
          x="52"
          y="33"
          fill="currentColor"
          fontFamily="'Barlow Condensed', 'Inter', sans-serif"
          fontWeight="700"
          fontSize="30"
          fontStyle="italic"
          letterSpacing="1"
        >
          SNEAKI<tspan fill="var(--energy-pink)">N</tspan>
        </text>
        {showTagline ? (
          <text
            x="54"
            y="47"
            fill="var(--muted-text)"
            fontFamily="'Inter', sans-serif"
            fontWeight="600"
            fontSize="8.5"
            letterSpacing="2.4"
          >
            BEST OR NOTHING
          </text>
        ) : null}
      </svg>
    </span>
  );
}
