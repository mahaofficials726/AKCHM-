import { defineConfig, globalIgnores } from "eslint/config";
import nextVitals from "eslint-config-next/core-web-vitals";
import nextTs from "eslint-config-next/typescript";

const eslintConfig = defineConfig([
  ...nextVitals,
  ...nextTs,
  {
    rules: {
      // Data-loading effects set loading/error state before fetching; this is intentional.
      "react-hooks/set-state-in-effect": "off",
      // Auth redirects deliberately do a full page load so no client state survives sign-out/expiry.
      "@next/next/no-location-assign-relative-destination": "off",
    },
  },
  globalIgnores(["playwright-report/**", "test-results/**"]),
  // Override default ignores of eslint-config-next.
  globalIgnores([
    // Default ignores of eslint-config-next:
    ".next/**",
    "out/**",
    "build/**",
    "next-env.d.ts",
  ]),
]);

export default eslintConfig;
