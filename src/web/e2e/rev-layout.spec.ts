// YYS:regression
import {test,expect} from "@playwright/test";
import {login} from "./util";

test("REV-005/008 · Bildirimler ve öğrenci kaydının iç boşluğu",async({page},info)=>{
  await login(page);
  const id=(await (await page.request.get("/api/data")).json()).residents[0].id;
  await page.goto("/ogrenciler/"+id);
  for(const [width,height] of [[390,844],[1920,1080]]){
    await page.setViewportSize({width,height});
    const card=page.locator(".record-options");
    await expect(card).toContainText("önce barınmayı sonlandırın");
    expect(await card.evaluate(el=>parseFloat(getComputedStyle(el).paddingLeft))).toBeGreaterThanOrEqual(16);
    await expect(card.getByRole("button")).toHaveCount(0);
    await card.screenshot({path:info.outputPath("kayit-"+width+".png")});
    await page.getByRole("button",{name:"Bildirimler"}).click();
    const dialog=page.getByRole("dialog");
    const refresh=dialog.getByRole("button",{name:"Yenile"});
    await refresh.click();
    await expect(refresh).toBeEnabled();
    await expect(dialog.getByText(/okunmamış bildirim/)).toBeVisible();
    expect(await dialog.evaluate(el=>el.scrollWidth<=el.clientWidth+1)).toBe(true);
    await dialog.screenshot({path:info.outputPath("bildirim-"+width+".png")});
    await page.keyboard.press("Escape");
    await expect(dialog).toHaveCount(0);
  }
});
