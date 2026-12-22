// YYS:regression
import {test,expect} from "@playwright/test";
import {testAccount} from "./util";
test("İzin taslağı, gönderim, geri çekme ve geçmiş",async({page})=>{
 const user=testAccount("ogrenci");
 await page.goto("/");
 await page.locator("[name=username]").fill(user.username);
 await page.locator("[name=password]").fill(user.password);
 await page.getByRole("button",{name:"Giriş yap"}).click();
 await page.getByRole("button",{name:"Yeni izin talebi"}).click();
 const dialog=page.getByRole("dialog");
 const day=new Date(Date.now()+36*86400000).toISOString().slice(0,10);
 const reason="Gezi "+Date.now();
 await dialog.getByLabel("Başlangıç").fill(day+"T08:00");
 await dialog.getByLabel("Bitiş").fill(day+"T17:00");
 await dialog.getByLabel("Gerekçe").fill(reason);
 await dialog.getByRole("button",{name:"Taslak kaydet"}).click();
 const item=page.locator("article").filter({hasText:reason});
 await expect(item).toContainText("Taslak");
 await page.reload();
 await item.getByRole("button",{name:"Gönder"}).click();
 await expect(item).toContainText("Bekliyor");
 await item.getByRole("button",{name:"Geri çek"}).click();
 await expect(item).toContainText("İptal");
 await page.reload();
 await expect(item.locator("li")).toHaveCount(3);
 await expect(item.getByRole("button")).toHaveCount(0);
});
