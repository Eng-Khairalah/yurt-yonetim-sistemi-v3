// YYS:regression
import { test,expect } from "@playwright/test";
import { login,testAccount } from "./util";
import {departureFixture} from "./departure-fixture";

test("H02 · iki portalda ayrılış incelemesi",async({page,browser,baseURL})=>{
 const manager=await browser.newPage({baseURL});
 try{
   const user=testAccount("bina-a");
   await manager.goto("/");
   await manager.locator("[name=username]").fill(user.username);
   await manager.locator("[name=password]").fill(user.password);
   await manager.getByRole("button",{name:"Giriş yap"}).click();
   await manager.waitForURL("**/bina");
   await manager.goto("/bina/yerlestirmeler");
   await login(page);
   const number=await departureFixture(page.request);
   await manager.getByRole("searchbox").fill(number);
   const resident=manager.locator(".portal-line").filter({hasText:number});
   await resident.getByRole("button",{name:"Kaydı sonlandır"}).click();
   const review=manager.getByRole("dialog");
   await review.getByLabel("Ayrılış gerekçesi").fill("Taşınma talebi");
   await expect(review).not.toContainText(/₺|bakiye|borç/i);
   await review.getByRole("button",{name:"Yurt müdürüne ilet"}).click();
   await expect(resident).toContainText("İncelemede");
   await manager.reload();
   await expect(resident).toContainText("İncelemede");
   await page.goto("/yerlestirmeler");
   await page.locator(".account-row").filter({hasText:"Taşınma talebi"}).getByRole("button",{name:"Ayrılışı incele"}).click();
   const modal=page.getByRole("dialog");
   const confirm=modal.getByRole("button",{name:"Ayrılışı onayla"});
   await expect(confirm).toBeDisabled();
   await modal.getByRole("checkbox",{name:/borcun korunacağını/}).check();
   await confirm.click();
   await expect(modal).toHaveCount(0);
   await page.reload();
   await expect(page.locator(".ops-grid tbody tr").first()).toBeVisible();
   await expect(page.getByText("Taşınma talebi")).toHaveCount(0);
   await manager.reload();
   await expect(manager.getByRole("heading",{name:/Etkin yerleşimler/})).toBeVisible();
   await expect(resident).toHaveCount(0);
 }finally{await manager.close()}
});
