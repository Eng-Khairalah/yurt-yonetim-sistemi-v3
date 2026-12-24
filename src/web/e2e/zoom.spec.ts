// YYS:browser
import { chromium, expect, test } from "@playwright/test";
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { basename, dirname, join, resolve } from "node:path";
import { login } from "./util";

test("UI05 · Chrome %200 yakınlaştırma ve dar ekran menüsü", async () => {
  const root = resolve("../../.local");
  const profile = mkdtempSync(join(root, "zoom-"));
  const zoomLevel = Math.log(2) / Math.log(1.2);
  try {
    mkdirSync(join(profile, "Default"));
    writeFileSync(
      join(profile, "Default", "Preferences"),
      JSON.stringify({
        partition: { default_zoom_level: { "0": zoomLevel, x: zoomLevel } },
      }),
    );
    const context = await chromium.launchPersistentContext(profile, {
      channel: "chrome",
      headless: true,
      locale: "tr-TR",
      baseURL: process.env.YYS_TEST_URL,
      viewport: { width: 1366, height: 768 },
    });
    try {
      const page = context.pages()[0] ?? (await context.newPage());
      await login(page);
      const actual = await page.evaluate(() => ({
        ratio: devicePixelRatio,
        width: innerWidth,
        height: innerHeight,
        scale: visualViewport?.scale,
        overflow: document.documentElement.scrollWidth - innerWidth,
      }));
      console.log("UI05 Chrome", actual);
      expect(actual.ratio).toBeCloseTo(2, 3);
      expect(actual.width).toBe(683);
      expect(actual.height).toBe(384);
      expect(actual.overflow).toBeLessThanOrEqual(0);
      await page.evaluate(() => window.scrollTo(0, document.body.scrollHeight));
      await expect.poll(() => page.evaluate(() => scrollY)).toBeGreaterThan(0);
      const menu = page.getByRole("button", { name: "Menü", exact: true });
      await expect(menu).toBeInViewport();
      await menu.click();
      const drawer = page.getByRole("dialog", { name: "Menü" });
      await drawer.getByRole("link", { name: "Odalar", exact: true }).click();
      await expect(
        page.getByRole("heading", { name: "Odalar ve Yataklar", level: 1 }),
      ).toBeVisible();
      await expect(drawer).toHaveCount(0);
      expect(
        await page.evaluate(
          () => document.documentElement.scrollWidth - innerWidth,
        ),
      ).toBeLessThanOrEqual(0);
    } finally {
      await context.close();
    }
  } finally {
    if (
      dirname(profile) === root &&
      /^zoom-[a-zA-Z0-9]{6}$/.test(basename(profile))
    ) {
      rmSync(profile, { recursive: true, force: true, maxRetries: 5 });
    }
  }
});
