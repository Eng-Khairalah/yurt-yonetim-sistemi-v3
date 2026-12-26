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
      await expect(page.locator(".resident-row")).toHaveCount(0);
      await expect(page.getByRole("searchbox")).toHaveCount(0);
      await page.locator("dl").getByRole("link",{name:"Öğrenciler",exact:true}).click();
      await expect(page.locator("dl")).toHaveCount(0);
      await page.getByRole("searchbox").fill("1042");
      const residents=page.locator("section").filter({has:page.getByRole("heading",{name:/Bina sakinleri/})}).locator(".portal-line");
      await expect(residents).toHaveCount(1);
      await expect(residents).toContainText("1042");
      await page.goto("/bina/izinler");
      await expect(page).toHaveURL(/\/bina\/izinler$/);
      await page.getByRole("button",{name:"Menü",exact:true}).click();
      await expect(page.getByRole("dialog").getByRole("link",{name:"İzinler",exact:true})).toBeVisible();
      await page.keyboard.press("Escape");
    }else{
      await page.getByRole("button",{name:"Menü",exact:true}).click();
      for(const name of ["Ücretlerim","İzinlerim"]) await expect(page.getByRole("dialog").getByRole("link",{name})).toBeVisible();
      await page.getByRole("dialog").getByRole("link",{name:"Konaklamam"}).click();
      await expect(page).toHaveURL(/\/ogrenci\/konaklama$/);
      await page.reload();
      await expect(page.locator("dl")).toContainText("Öğrenci numarası");
      await page.goto("/bina/odalar");
      await expect(page).toHaveURL(/\/ogrenci$/);
    }
    await expect(page.locator(".portal-links")).toHaveCount(0);
    await page.getByRole("button",{name:"Menü",exact:true}).click();
    const links=page.getByRole("dialog").getByRole("link");
    await expect(links.last()).toHaveText("Hesabım");
    await links.last().click();
    await expect(page).toHaveURL(/hesabim$/);
    await page.getByRole("link",{name:"YYS ana sayfa"}).press("Enter");
    await expect(page).toHaveURL(new RegExp(home+"$"));
    expect(forbidden).toEqual([]);
    await page.getByRole("button",{name:"Çıkış"}).click();
    await expect(page.locator("[name=username]")).toBeVisible();
  });
}
