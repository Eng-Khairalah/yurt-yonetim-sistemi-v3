// YYS:regression
import { portalLink } from "./util";
import {test,expect} from "@playwright/test";
import {testAccount} from "./util";

test("Bina müdürü oda kapasitesini kendi bina ekranında açabilir",async({page})=>{
 const account=testAccount("bina-a");
 await page.goto("/");
 await page.locator("[name=username]").fill(account.username);
 await page.locator("[name=password]").fill(account.password);
 await page.getByRole("button",{name:"Giriş yap"}).click();
 await portalLink(page, "Odalar ve Yataklar");
 const room=page.locator("article").filter({hasText:"Oda 101"}).first();
 await expect(room).toBeVisible();
 await expect(room.locator(".portal-line strong").first()).toBeVisible();
 await expect(page.getByRole("button",{name:/Yatak ekle|Yatağı kaldır/})).toHaveCount(0);
 await page.reload();
 await expect(room).toBeVisible();
 await room.getByRole("button",{name:"Oda Kapasitesini Düzenle"}).click();
 await expect(page.getByRole("dialog").getByLabel("Yeni kapasite")).toBeVisible();
});
