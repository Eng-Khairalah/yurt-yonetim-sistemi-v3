// YYS:regression
import {test,expect} from "@playwright/test";
import {testAccount} from "./util";

test("Bina müdürü yatak durumunu yalnız okuyabilir",async({page})=>{
 const account=testAccount("bina-a");
 await page.goto("/");
 await page.locator("[name=username]").fill(account.username);
 await page.locator("[name=password]").fill(account.password);
 await page.getByRole("button",{name:"Giriş yap"}).click();
 await page.locator("main").getByRole("link",{name:"Odalar ve Yataklar"}).click();
 const room=page.locator("article").filter({hasText:"Oda 101"}).first();
 await expect(room).toBeVisible();
 await expect(room.locator(".portal-line strong").first()).toBeVisible();
 await expect(page.getByRole("button",{name:/Yatak ekle|Yatağı kaldır/})).toHaveCount(0);
 await page.reload();
 await expect(room).toBeVisible();
 await expect(room.getByRole("button")).toHaveCount(0);
});
