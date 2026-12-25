// YYS:regression
import { test, expect, type Locator } from "@playwright/test";
import { login } from "./util";

async function alignment(container: Locator) {
  const input=container.locator("input");
  await expect(input).toBeVisible();
  const icon=await container.locator("svg").boundingBox();
  const box=await input.boundingBox();
  const padding=await input.evaluate(el=>parseFloat(getComputedStyle(el).paddingLeft));
  expect(Math.abs(icon!.y+icon!.height/2-box!.y-box!.height/2)).toBeLessThan(2);
  expect(box!.x+padding).toBeGreaterThan(icon!.x+icon!.width+2);
}

for(const [width,locale] of [[360,"ar-SA"],[390,"en-US"],[768,"tr-TR"]] as const){
  test.describe(width+" dokunmatik",()=>{
    test.use({hasTouch:true,viewport:{width,height:820},locale});
    test("Tek dokunuş, arama odağı ve giriş çıkış filtresi",async({page})=>{
      await login(page);
      await page.goto("/giris-cikis");
      const menu=page.getByRole("button",{name:"Menü",exact:true});
      const dialog=page.getByRole("dialog");
      await alignment(page.locator(".op-search"));
      const path=page.url();
      for(let i=0;i<3;i++){
        await menu.tap();
        await expect(page.getByRole("dialog",{name:"Menü",exact:true})).toBeVisible();
        await dialog.getByRole("button",{name:"Kapat",exact:true}).tap();
        await expect(dialog).toHaveCount(0);
        await page.getByRole("button",{name:"Ara",exact:true}).tap();
        const search=page.getByRole("combobox",{name:"Genel arama"});
        await expect(search).toBeFocused();
        await search.fill("1042");
        await expect(page.getByRole("option").filter({hasText:"1042"}).first()).toBeVisible();
        await page.keyboard.press("Escape");
        await expect(dialog).toHaveCount(0);
        await expect(page).toHaveURL(path);
      }
      expect(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth)).toBe(true);
      const field=page.locator(".op-search input");
      for(const q of ["İpek","Şahin","1042"]){
        const loaded=page.waitForResponse(r=>r.url().endsWith("/operations/gates/search")&&r.request().postDataJSON()?.q===q);
        await field.fill(q);
        expect((await loaded).status()).toBe(200);
        await expect(page.locator("tbody tr").filter({hasText:"1042"}).first()).toBeVisible();
      }
      await page.getByRole("button",{name:"Geçişi kaydet",exact:true}).first().click();
      await alignment(dialog.locator(".wf-input"));
    });
  });
}
