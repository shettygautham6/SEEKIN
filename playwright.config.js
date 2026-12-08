import { defineConfig, devices } from "@playwright/test";

const fixtures = process.env.SEEKIN_E2E_FIXTURES === "1";
const baseURL = fixtures ? "http://localhost:5174" : "http://localhost:5173";

export default defineConfig({
  testDir: "./tests/e2e",
  fullyParallel: true,
  forbidOnly: !!process.env.CI,
  retries: process.env.CI ? 2 : 0,
  reporter: "list",
  use: {
    baseURL,
    trace: "on-first-retry",
  },
  ...(fixtures
    ? {
        webServer: {
          command: "pnpm.cmd dev --host localhost --port 5174 --strictPort --bypass-lock",
          url: baseURL,
          reuseExistingServer: !process.env.CI,
          timeout: 30_000,
          env: {
            VITE_SUPABASE_URL: "https://seekin-test.invalid",
            VITE_SUPABASE_PUBLISHABLE_KEY: "local-fixture-key",
            VITE_LIVE_MANUAL_UPI: "false",
          },
        },
      }
    : {}),
  projects: [
    {
      name: "desktop-chrome",
      use: { ...devices["Desktop Chrome"], channel: "chrome", viewport: { width: 1440, height: 900 } },
    },
    {
      name: "mobile-320",
      use: { ...devices["Desktop Chrome"], channel: "chrome", viewport: { width: 320, height: 640 } },
    },
  ],
});
