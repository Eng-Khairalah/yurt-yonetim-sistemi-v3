// YYS:regression
import {test,expect} from "@playwright/test";
import {login} from "./util";
test("BUG-10 · boş personel ve arama sonucu ayrımı",async({page})=>{
  await login(page);
  await page.goto("/kullanicilar");
  await page.route("**/api/accounts/search",route=>{
    const data=route.request().postDataJSON();
    if(data.kind==="personel" && !data.q) return route.fulfill({json:{items:[],more:false}});
    return route.continue();
  });
  await page.getByRole("button",{name:"Kullanıcı oluştur"}).click();
  const form=page.getByRole("dialog");
  await form.getByLabel("Rol").selectOption("Bina Müdürü");
  await expect(form).toContainText("Hesabı olmayan personel yok.");
  await expect(form).toContainText("Personel ve Görevler");
  const confirm=form.getByRole("button",{name:"Onayla"});
  await expect(confirm).toBeDisabled();
  await expect(confirm).toHaveAccessibleDescription(/personel seçin/);
  await form.getByLabel("Kişi ara").fill("olmayan-"+Date.now());
  await expect(form).toContainText("Aramayı temizleyin");
});
