// YYS:regression
import { test, expect } from "@playwright/test";
import { testAccount } from "./util";

for (const [login,home,heading] of [
  ["bina-a","/bina","Binam"], ["ogrenci","/ogrenci","Ana Sayfa"]
]) {
  test("Portal, doğrudan bağlantı ve yenileme · "+login,async({page})=>{
    const account=testAccount(login);
    const forbidden:string[]=[];
    page.on("request",r=>{
      const path=new URL(r.url()).pathname;
      if(["/api/dashboard","/api/data","/api/beds","/api/students/search"].includes(path)) forbidden.push(path);
    });
    await page.setViewportSize({width:360,height:800});
    await page.goto("/odemeler");
    await page.locator("[name=username]").fill(account.username);
    await page.locator("[name=password]").fill(account.password);
    await page.getByRole("button",{name:"Giriş yap"}).click();
    for(const path of ["",home,"/personel"]) {
      if(path) await page.goto(path);
      await expect(page.getByRole("heading",{name:heading,exact:true})).toBeVisible();
      await expect(page.locator("dl")).toBeVisible();
      await expect(page.getByRole("button",{name:"Hızlı İşlemler"})).toHaveCount(0);
      await page.keyboard.press("Control+k");
      await expect(page.getByRole("combobox",{name:"Genel arama"})).toHaveCount(0);
      expect(new URL(page.url()).pathname).toBe(home);
      expect(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth)).toBe(true);
    }
    if(home==="/bina"){
      await page.getByRole("searchbox").fill("1042");
      const residents=page.locator("section").filter({has:page.getByRole("heading",{name:/Bina sakinleri/})}).locator(".portal-line");
      await expect(residents).toHaveCount(1);
      await expect(residents).toContainText("1042");
    }else{
      await expect(page.locator("main")).toContainText("Ücretlerim");
      await expect(page.locator("main")).toContainText("İzinlerim");
    }
    expect(forbidden).toEqual([]);
    await page.getByRole("button",{name:"Çıkış"}).click();
    await expect(page.locator("[name=username]")).toBeVisible();
  });
}
