// YYS:regression
import {test,expect} from "@playwright/test";
for(const locale of ["en-US","ar-SA","tr-TR"]){
  test("BUG-04 · Türkçe alan uyarıları "+locale,async({browser,baseURL})=>{
    const page=await browser.newPage({baseURL,locale});
    try{
      await page.goto("/");
      const submit=page.getByRole("button",{name:"Giriş yap"});
      const name=page.locator("[name=username]");
      await submit.click();
      await expect(page.getByRole("alert")).toHaveText("Lütfen bu alanı doldurun.");
      await expect(name).toBeFocused();
      await expect(name).toHaveAccessibleDescription("Lütfen bu alanı doldurun.");
      await name.fill("örnek");
      await expect(page.getByRole("alert")).toHaveCount(0);
      await submit.click();
      await expect(page.locator("[name=password]")).toBeFocused();
      await expect(page.getByRole("alert")).toHaveText("Lütfen bu alanı doldurun.");
    }finally{await page.close();}
  });
}
