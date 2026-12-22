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
        return visible.flatMap((el) => {
          const b = el.getBoundingClientRect();
          const overlap = visible.some((other) => {
            const a = other.getBoundingClientRect();
            return (
              el !== other &&
              Math.min(b.right, a.right) > Math.max(b.left, a.left) + 1 &&
              Math.min(b.bottom, a.bottom) > Math.max(b.top, a.top) + 1
            );
          });
          return b.width < 43.9 || b.height < 43.9 || overlap
            ? [el.className + " " + b.width + "×" + b.height + " " + overlap]
            : [];
        });
      });
    expect(errors, "Genişlik " + width).toEqual([]);
  }
});
