// YYS:regression
import { test, expect } from "@playwright/test";
import { testAccount } from "./util";

for (const [name,home] of [["admin","/"],["bina-a","/bina"],["ogrenci","/ogrenci"]]) {
 test("UI2 · Tüm menü hedefleri ve kısa ekran · "+name,async({page})=>{
  test.setTimeout(240000);
  const account=testAccount(name);
  const errors:string[]=[];
  page.on("pageerror",e=>errors.push(e.name));
  page.on("console",m=>{if(m.type()==="error")errors.push("Konsol hatası")});
  await page.goto("/");
  await page.locator("[name=username]").fill(account.username);
  await page.locator("[name=password]").fill(account.password);
  await page.getByRole("button",{name:"Giriş yap"}).click();
  const rail=page.locator(".rail-shell");
  await expect(rail).toBeVisible();
  await expect(rail.locator('a[aria-current="page"]')).toHaveAttribute("href",home);
  const routes=await rail.locator("a").evaluateAll(links=>links.map(a=>a.getAttribute("href")!));
  expect(routes.length).toBeGreaterThan(3);
  for(const route of routes){
   await page.setViewportSize({width:1366,height:800});
   await rail.locator('a[href="'+route+'"]').click();
   await expect.poll(()=>new URL(page.url()).pathname).toBe(route);
   await expect(page.locator("main h1").first()).toBeVisible();
   await expect(rail.locator('a[aria-current="page"]')).toHaveAttribute("href",route);
   await page.waitForLoadState("networkidle");
   await expect(page.locator("main [aria-busy=true]")).toHaveCount(0);
   for(const [width,height] of [[1366,800],[1920,900],[768,720],[683,384],[360,740]]){
    await page.setViewportSize({width,height});
    const excess=await page.evaluate(async()=>{
      await document.fonts.ready;
      await new Promise(resolve=>requestAnimationFrame(()=>requestAnimationFrame(resolve)));
      return document.documentElement.scrollWidth-innerWidth;
    });
    expect.soft(excess,route+" · "+width).toBeLessThanOrEqual(1);
   }
  }
  const menu=page.getByRole("button",{name:"Menü",exact:true});
  await menu.press("Enter");
  const dialog=page.getByRole("dialog",{name:"Menü",exact:true});
  await expect(dialog).toBeVisible();
  await expect(dialog.locator("a")).toHaveCount(routes.length);
  await page.keyboard.press("Escape");
  await expect(menu).toBeFocused();
  expect(errors).toEqual([]);
 });
}
