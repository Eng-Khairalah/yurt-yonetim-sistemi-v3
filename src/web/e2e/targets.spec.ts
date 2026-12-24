// YYS:browser
import { test, expect } from "@playwright/test";
import { login } from "./util";
test("Gösterge bağlantılarının gerçek tıklama alanı", async ({ page }) => {
  await login(page);
  await expect(page.locator("a.person").first()).toBeVisible();
  for (const width of [320, 360, 768, 1024, 1366, 1920]) {
    await page.setViewportSize({ width, height: 850 });
    const errors = await page
      .locator(".home, main a, .rail-shell button, .rail-shell a")
      .evaluateAll((nodes) => {
        const visible = nodes.filter((e) => e.getClientRects().length > 0);
        // Kaydırma alanı dışına taşan bölüm sabit alt düğmeyle çakışmaz.
        const bounds = (el: Element) => {
          const rect = el.getBoundingClientRect();
          const pane = el.closest(".rail-nav");
          if (!pane || getComputedStyle(pane).overflowY === "visible") return rect;
          const clip = pane.getBoundingClientRect();
          return {left: rect.left, right: rect.right,
            top: Math.max(clip.top, rect.top), bottom: Math.min(clip.bottom, rect.bottom)};
        };
        return visible.flatMap((el) => {
          const size = el.getBoundingClientRect();
          const b = bounds(el);
          const overlap = visible.some((other) => {
            const a = bounds(other);
            return (
              el !== other &&
              Math.min(b.right, a.right) > Math.max(b.left, a.left) + 1 &&
              Math.min(b.bottom, a.bottom) > Math.max(b.top, a.top) + 1
            );
          });
          return size.width < 43.9 || size.height < 43.9 || overlap
            ? [el.className + " " + size.width + "×" + size.height + " " + overlap]
            : [];
        });
      });
    expect(errors, "Genişlik " + width).toEqual([]);
    for (const target of await page.locator(".rail-shell a:visible, .rail-shell button:visible").all()) {
      await target.click({trial:true});
    }
  }
});
