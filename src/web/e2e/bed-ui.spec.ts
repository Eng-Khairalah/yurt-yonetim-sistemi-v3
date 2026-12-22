// YYS:regression
import {test,expect} from "@playwright/test";
import {testAccount} from "./util";

test("Bina müdürü boş yatağı gerekçeyle kaldırır",async({page})=>{
 const account=testAccount("bina-a");
 await page.goto("/");
 await page.locator("[name=username]").fill(account.username);
 await page.locator("[name=password]").fill(account.password);
 await page.getByRole("button",{name:"Giriş yap"}).click();
 await page.locator("main").getByRole("link",{name:"Odalar ve Yataklar"}).click();
 const room=page.locator("article").filter({hasText:"Oda 101"}).first();
 await room.getByRole("button",{name:"Yatak ekle"}).click();
 const code=String(Date.now()).slice(-10);
 const dialog=page.getByRole("dialog");
 await dialog.getByLabel("Yatak kodu").fill(code);
 await dialog.getByRole("button",{name:"Kaydet"}).click();
 const row=room.locator(".portal-line").filter({hasText:code});
 await expect(row).toContainText("Boş");
 await row.getByRole("button",{name:"Yatağı kaldır"}).click();
 await dialog.getByLabel("Kaldırma gerekçesi").fill("Örnek demirbaş yenilemesi");
 await dialog.getByRole("button",{name:"Kaldırmayı onayla"}).click();
 await expect(row).toContainText("Kaldırıldı");
 await page.reload();
 await expect(row).toContainText("Kaldırıldı");
 await expect(row.getByRole("button")).toHaveCount(0);
});
