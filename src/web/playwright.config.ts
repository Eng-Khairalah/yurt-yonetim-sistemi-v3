import { defineConfig } from "@playwright/test";
export default defineConfig({
  testDir: "./e2e",
  timeout: 120000,
  expect: { timeout: 12000 },
  reporter: "list",
  workers: 1,
  retries: 0,
  use: {
    baseURL: process.env.YYS_TEST_URL,
    channel: "chrome",
    headless: true,
    locale: "tr-TR",
    viewport: { width: 1366, height: 900 },
    actionTimeout: 14000,
    trace: "off",
    screenshot: "off",
    video: "off",
  },
});
