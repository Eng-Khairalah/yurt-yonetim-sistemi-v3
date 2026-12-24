// YYS:regression
import {test,expect} from "@playwright/test";
import {login} from "./util";
import {connect} from "./block-util";

test("SESSION-001 · çıkıştan sonra geri tuşu kişisel kayıtları açmaz",async({page})=>{
  await login(page);
  await page.getByRole("link",{name:"Öğrenciler",exact:true}).first().click();
  await expect(page.locator(".directory tbody tr").first()).toBeVisible();
  await page.locator(".account-btn").click();
  await page.getByRole("button",{name:"Çıkış yap"}).click();
  await expect(page.locator("[name=username]")).toBeVisible();
  await page.goBack();
  await expect(page.locator("[name=username]")).toBeVisible();
  await expect(page.locator(".directory tbody tr")).toHaveCount(0);
  expect((await page.request.get("/api/session")).status()).toBe(401);
});

for(const locale of ["tr-TR","en-US","ar-SA"]){
  test("LOCALIZATION-001 · yönetim etiketleri ve rakamlar "+locale,async({browser,baseURL})=>{
    test.setTimeout(90000);
    const page=await browser.newPage({baseURL,locale});
    try{
      await connect(page.request,"admin");
      for(const [path,label] of [["/odalar","Odalar"],["/ogrenciler","Öğrenciler"],["/odemeler","Ödemeler"],["/raporlar","Raporlar"]]){
        await page.goto(path);
        await expect(page.locator("main h1").first()).toContainText(label);
        await expect(page.locator("main tbody tr").first()).toBeVisible();
        const text=await page.locator("main").innerText();
        expect(text).toMatch(/[0-9]/);
        expect(text).not.toMatch(/[٠-٩۰-۹]|\b(Submit|Cancel|Next|Previous|Search|Loading)\b/);
      }
    }finally{await page.close();}
  });
}
