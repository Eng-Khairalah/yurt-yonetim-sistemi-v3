// YYS:regression
import {test,expect} from "@playwright/test";
import {login,testAccount} from "./util";
test("Program taslağı, yayın, mobil başvuru, karar ve bildirim bağlantısı",async({page,browser,baseURL})=>{
 await login(page);
 await page.getByRole("link",{name:"Programlar",exact:true}).click();
 await page.getByRole("button",{name:"Yeni program"}).click();
 const d=page.getByRole("dialog");
 const title="Yurt etkinliği "+Date.now();
 const date=(n:number)=>new Date(Date.now()+86400000*n).toISOString().slice(0,10)+"T11:00";
 for(const [key,value] of Object.entries({name:title,organizer:"Kültür kulübü",description:"Gönüllü etkinlik",location:"Salon",capacity:"12",opensAt:date(-2),closesAt:date(3),startsAt:date(5)}))
  await (key.endsWith("At")?d.locator(".calendar-field").filter({has:d.page().locator("[name="+key+"]")}).getByRole("textbox"):d.locator("[name="+key+"]")).fill(value);
 await expect(d).toContainText("Önizleme · "+title);
 await d.getByRole("button",{name:"Kaydet"}).click();
 const card=page.locator("article").filter({hasText:title});
 await card.getByRole("button",{name:"Yayınla"}).click();
 await d.getByRole("button",{name:"İşlemi doğrula"}).click();
 await expect(card).toContainText("Açık");
 const p=await browser.newPage({baseURL,viewport:{width:390,height:844}});
 try{
 const user=testAccount("ogrenci");
 await p.goto("/");
 await p.locator("[name=username]").fill(user.username);
 await p.locator("[name=password]").fill(user.password);
 await p.getByRole("button",{name:"Giriş yap"}).click();
 const event=p.locator("article").filter({hasText:title});
 await event.getByRole("link",{name:"Ayrıntılar"}).click();
 await event.getByRole("button",{name:"Başvur"}).click();
 await p.getByRole("button",{name:"İşlemi doğrula"}).click();
 await expect(event).toContainText("Bekliyor");
 await page.reload();
 await card.getByRole("button",{name:"Onayla"}).click();
 await d.getByLabel("Gerekçe").fill("Yer ayrıldı.");
 await d.getByRole("button",{name:"İşlemi doğrula"}).click();
 await expect(card).toContainText("11 / 12");
 await p.getByRole("button",{name:"Bildirimler"}).click();
 await p.getByRole("dialog").locator("article").first().getByRole("link").click();
 await expect(p).toHaveURL(/basvurularim\?id=/);
 await p.reload();
 await expect(event).toContainText("Yer ayrıldı.");
 expect(await p.evaluate(()=>document.documentElement.scrollWidth<=innerWidth)).toBe(true);
 }finally{await p.close()}
});
