// YYS:regression
import { test, expect } from "@playwright/test";
import { login } from "./util";

test("Oda ve dört yatak tek işlemde açılır", async ({ page }) => {
  await login(page);
  await page.goto("/binalar");
  // SM01 raporunun A binasındaki tek oda örneğini koru.
  const card = page.locator(".building-grid article").filter({
    has: page.getByRole("heading", { name: /^B ·/ }),
  });
  await card.getByText("Oda ekle").click();
  const dialog = page.getByRole("dialog");
  const number = "K" + Date.now().toString().slice(-9);
  await dialog.getByLabel("Oda numarası").fill(number);
  await dialog.getByLabel(/Başlangıç kapasitesi/).fill("501");
  await dialog.getByRole("button", { name: "Odayı kaydet" }).click();
  await expect(dialog).toContainText("0 ile 500");
  await dialog.getByLabel(/Başlangıç kapasitesi/).fill("4");
  const saved = page.waitForResponse(r => r.url().endsWith("/api/rooms") && r.request().method() === "POST");
  await dialog.getByRole("button", { name: "Odayı kaydet" }).click();
  const { id } = await (await saved).json();
  await expect(dialog).toBeHidden();
  const room = await (await page.request.get("/api/rooms/" + id)).json();
  expect(room).toMatchObject({ number, capacity: 4, operationalCapacity: 4, occupied: 0, available: 4, maintenance: 0 });
  const beds = await (await page.request.get("/api/beds?roomId=" + id)).json();
  expect(beds.map((b: { code: string }) => b.code)).toEqual(["1", "2", "3", "4"]);
  await page.goto("/odalar/" + id);
  for (const target of [5, 8, 4, 5]) {
    await page.getByRole("button", { name: "Oda Kapasitesini Düzenle" }).click();
    await dialog.getByLabel("Yeni kapasite").fill(String(target));
    if (target === 4) {
      await expect(dialog).toContainText("Kalıcı olarak kaldırılacak yataklar");
      await expect(dialog.getByText("Kaldırmayı onayla")).toBeDisabled();
      await dialog.getByLabel("Kaldırma gerekçesi").fill("Deneme kapasitesi");
      await dialog.getByText("Kaldırmayı onayla").click();
    } else {
      await dialog.getByText("Yatakları ekle").click();
    }
    await expect(dialog).toBeHidden();
    await expect(page.locator(".panel-head")).toContainText("Kapasite " + target + " · 0 dolu · " + target + " boş");
  }
  const after = await (await page.request.get("/api/beds?roomId=" + id)).json();
  expect(after.filter((b: { state: string }) => b.state === "Kaldırıldı")).toHaveLength(4);
  expect(new Set(after.map((b: { code: string }) => b.code)).size).toBe(9);
});
