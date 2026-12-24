// YYS:regression
import { expect, test } from "@playwright/test";
import { login } from "./util";

test("Sayfalar geçmişi topluca indirmez ve işlem listeleri sunucuda sayfalanır", async ({ page }) => {
  const wide: string[] = [];
  page.on("request", request => {
    const url = new URL(request.url());
    if (url.pathname === "/api/data" || (url.pathname === "/api/beds" && !url.search))
      wide.push(url.pathname);
  });
  await login(page);
  for (const [path, source] of Object.entries({
    odemeler:"charges", yerlestirmeler:"placements", izinler:"leaves",
    "giris-cikis":"gates", personel:"staff",
  })) {
    const response = page.waitForResponse("**/api/operations/"+source+"/search");
    await page.goto("/"+path);
    const result = await (await response).json();
    expect(result.items.length).toBeLessThanOrEqual(20);
    await expect(page.locator(".op-count")).toContainText(result.total+" kayıt");
    await expect(page.locator(".ops-grid tbody tr")).toHaveCount(result.items.length);
  }
  for (const path of ["ogrenciler","odalar","raporlar"]) {
    await page.goto("/"+path);
    await expect(page.locator("main h1")).toBeVisible();
    await expect(page.locator("main")).toHaveAttribute("aria-busy","false");
  }
  expect(wide).toEqual([]);
});
