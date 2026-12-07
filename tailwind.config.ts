import type { Config } from "tailwindcss";

const config: Config = {
  content: ["./src/**/*.{ts,tsx}"],
  theme: {
    extend: {
      colors: {
        // Core palette
        ink: "#211f1b",
        paper: "#faf9f5",
        amber: { DEFAULT: "#f59e0b", bright: "#fbbf24", deep: "#854b08" },
        accent: { DEFAULT: "#f59e0b", deep: "#854b08" }, // retained: existing usages
        // Derived neutrals
        surface: { DEFAULT: "#ffffff", 2: "#f1efe9" },
        line: { DEFAULT: "#dedbd2", strong: "#b6b1a5" },
        muted: "#625e55",
        body: "#49463f",
        // Semantic status (state only)
        ok: "#116343",
        warn: "#854b08",
        danger: "#a52d2b",
        info: "#24588a",
        external: "#91430e",
      },
      fontFamily: {
        display: ["var(--font-barlow)", "Barlow Semi Condensed", "ui-sans-serif", "system-ui", "sans-serif"],
        sans: ["var(--font-instrument)", "Instrument Sans", "ui-sans-serif", "system-ui", "sans-serif"],
        mono: ["var(--font-plex-mono)", "IBM Plex Mono", "ui-monospace", "SFMono-Regular", "monospace"],
      },
      borderRadius: {
        // Available as tokens; existing component radii are retuned in later steps.
        token: "12px",
        "token-sm": "8px",
        "token-lg": "16px",
      },
    },
  },
  plugins: [],
};
export default config;
