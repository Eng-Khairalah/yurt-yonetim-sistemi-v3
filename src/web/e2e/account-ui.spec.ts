// YYS:regression
import { test,expect } from "@playwright/test";
import { login } from "./util";

test("Kullanıcı ekranı yetkiyi, askıya almayı ve etkinleştirmeyi kalıcı kaydeder",async({page})=>{
 await login(page);
 await page.goto("/kullanicilar");
 const row=page.locator(".account-row").filter({hasText:"bina-b"});
 const dialog=page.getByRole("dialog");
 const save=async()=>{
   const result=page.waitForResponse("**/api/accounts/manage");
   await dialog.getByRole("button",{name:"Onayla"}).click();
   expect((await result).status()).toBe(200);
   await expect(dialog).toBeHidden();
   await page.reload();
 };
 await row.getByText("Yetki").click();
 await expect(dialog.getByLabel("İzin kararı")).toBeChecked();
 await dialog.getByLabel("Bina içi yatak değişikliği kararı").uncheck();
 await save();
 await row.getByText("Yetki").click();
 await expect(dialog.getByLabel("İzin kararı")).toBeChecked();
 await expect(dialog.getByLabel("Bina içi yatak değişikliği kararı")).not.toBeChecked();
 await dialog.getByLabel("Bina içi yatak değişikliği kararı").check();
 await save();
 await row.getByText("Askıya al").click();
 await save();
 await expect(row).toContainText("Askıda");
 await row.getByText("Etkinleştir").click();
 await save();
 await expect(row).toContainText("Etkin");
 await page.getByRole("button",{name:"Kullanıcı oluştur"}).click();
 await expect(dialog.getByLabel("Rol")).toHaveValue("Öğrenci");
 await expect(dialog.locator(".account-row").first()).toBeVisible();
 await dialog.getByRole("button",{name:"Vazgeç"}).click();
});
