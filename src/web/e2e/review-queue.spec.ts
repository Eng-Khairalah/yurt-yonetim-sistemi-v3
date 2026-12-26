// YYS:regression
import { test, expect } from "@playwright/test";
import { login } from "./util";
test("İnceleme sırası mobil filtre, öğrenci bağlantısı ve geçmiş", async ({
  page,
}) => {
  await page.setViewportSize({ width: 360, height: 800 });
  await login(page);
  await page.getByText("Bekleyen işleri incele").click();
  await page.getByLabel("İşlem türü").selectOption("İzin");
  const card = page.locator(".review-entry").first();
  await expect(card).toContainText("Bekliyor");
  await expect(page.locator(".review-entry").filter({hasText:"Süresi doldu"}).first()).toBeVisible();
  await page.goto("/izinler?filter=pending");
  await expect(page.locator("tbody tr").filter({hasText:"Süresi doldu"}).first()).toBeVisible();
  await page.goBack();
  await expect(card).toContainText("Bekliyor");
  await page.getByText("Sonraki sayfa").click();
  await expect(page.getByText("Sayfa 2")).toBeVisible();
  await card.locator("a").first().click();
  await expect(page).toHaveURL(/ogrenciler\/\d+$/);
  await page.goBack();
  await expect(page.getByText("Sayfa 2")).toBeVisible();
  await page.getByRole("combobox",{name:"Görünüm", exact:true}).selectOption("gecmis");
  await expect(card).toBeVisible();
  await expect(card).not.toContainText("Bekliyor");
  expect(
    await page.evaluate(
      () => document.documentElement.scrollWidth <= innerWidth,
    ),
  ).toBe(true);
});
