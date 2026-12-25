// YYS:regression
import { test, expect } from "@playwright/test";
import { login } from "./util";

test("Oda ve dört yatak tek işlemde açılır", async ({ page }) => {
  await login(page);
  await page.goto("/binalar");
  const card = page.locator(".building-grid article").first();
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
});
