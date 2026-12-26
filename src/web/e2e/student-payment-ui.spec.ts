// YYS:regression
import { portalLink } from "./util";
import { test,expect } from "@playwright/test";
import { testAccount } from "./util";
test("Öğrenci deneme ödemesi kayıp yanıt ve yenileme",async({page})=>{
 const account=testAccount("ogrenci2");
 await page.goto("/");
 await page.locator("[name=username]").fill(account.username);
 await page.locator("[name=password]").fill(account.password);
 await page.getByRole("button",{name:"Giriş yap"}).click();
 let sent=0;
 await portalLink(page, "Ücretlerim");
 await page.route("**/api/student/payments",async route=>{
   sent++;
   const response=await route.fetch();
   expect(response.status()).toBe(200);
   await route.abort("failed");
 });
 await page.getByRole("button",{name:"Deneme ödemesi yap"}).first().click();
 const dialog=page.getByRole("dialog");
 await expect(dialog).toContainText("Deneme ödemesi — gerçek para çekilmez");
 await dialog.getByLabel("Tutar (TL)").fill("10,50");
 await dialog.getByRole("button",{name:"Deneme ödemesini onayla"}).click();
 const recovery=page.getByRole("region",{name:"Bekleyen ödeme"});
 await expect(recovery).toContainText("Makbuz #");
 await expect(recovery).toContainText("Deneme ödemesi — gerçek para çekilmez");
 await page.reload();
 await expect(recovery).toContainText("Makbuz #");
 await expect(page.getByRole("button",{name:"Deneme ödemesi yap"})).toHaveCount(0);
 await recovery.getByRole("button",{name:"Makbuzu gördüm"}).click();
 await expect(recovery).toHaveCount(0);
 await expect(page.getByText(/Makbuz #.*Deneme ödemesi/)).toHaveCount(1);
 expect(sent).toBe(1);
});
