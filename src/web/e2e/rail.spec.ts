// YYS:browser
import { test, expect } from "@playwright/test";
import { login } from "./util";
test("Menüde binadan odaya ve güncel yataklara geçiş", async ({ page }) => {
  await login(page);
  const rail = page.locator(".rail-shell");
  await expect(rail.locator(".room-tree")).toHaveCount(0);
  await expect(rail.getByRole("button",{name:"Odalar ve Yataklar"})).toHaveCount(0);
  await expect(rail.getByRole("link",{name:"Odalar",exact:true})).toHaveCount(1);
  await rail.getByRole("link",{name:"Binalar",exact:true}).click();
  const card=page.locator(".building-grid article").first();
  await card.getByRole("link",{name:"Odalar ve yataklar",exact:true}).click();
  const room=page.locator("tbody .directory-name").first();
  const target=await room.getAttribute("href");
  await room.click();
  await expect(page).toHaveURL(new RegExp(target+"$"));
  const slots=await (await page.request.get("/api/beds?roomId="+target!.split("/").pop())).json();
  expect(slots.length).toBeGreaterThan(0);
  const beds=page.locator(".directory-beds li");
  await expect(beds).toHaveCount(slots.length);
  for(const [i,slot] of slots.entries()){
    await expect(beds.nth(i)).toContainText(slot.label);
    await expect(beds.nth(i)).toContainText(slot.state);
  }
  await page.getByRole("link",{name:"YYS ana sayfa"}).click();
  await expect(page).toHaveURL(/\/$/);
});
test("768 pikselde ödeme ve öğrenci ayrıntısı, harita ve dar menü", async ({
  page,
}) => {
  await page.setViewportSize({ width: 768, height: 850 });
  await login(page);
  const menu = page.getByRole("button", { name: "Menü", exact: true });
  const dialog = page.getByRole("dialog");
  await menu.click();
  await dialog.getByRole("link", { name: "Ödemeler" }).click();
  await expect(dialog).toBeHidden();
  await menu.click();
  await expect(dialog.getByRole("link", { name: "Ödemeler" })).toHaveAttribute(
    "aria-current",
    "page",
  );
  await dialog.getByRole("link", { name: "Öğrenciler" }).click();
  await page.locator("tbody .directory-name").first().click();
  await expect(page).toHaveURL(/ogrenciler\/\d+/);
  await menu.click();
  await expect(dialog.locator('[aria-current="page"]')).toHaveText(
    "Öğrenciler",
  );
  await page.keyboard.press("Escape");
  await expect(menu).toBeFocused();
  await page.setViewportSize({ width: 1366, height: 800 });
  const rail = page.locator(".rail-shell");
  await rail.getByRole("button", { name: "İşlemler", exact: true }).click();
  await expect(rail.getByRole("link", { name: "Ödemeler" })).toBeHidden();
  await rail.getByRole("button", { name: "Menüyü daralt" }).click();
  await page.reload();
  await expect(rail).toHaveCSS("width", "72px");
  await rail.getByRole("button", { name: "Menü haritası" }).click();
  await dialog.getByRole("link", { name: "İzinler" }).click();
  await expect(dialog).toBeHidden();
  await expect(rail.getByRole("link", { name: "İzinler" })).toHaveAttribute(
    "aria-current",
    "page",
  );
});
