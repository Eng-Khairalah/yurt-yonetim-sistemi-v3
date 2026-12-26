// YYS:regression
import {test,expect} from "@playwright/test";
import {login,testAccount} from "./util";
test("Demo internet koşul onayı, yönetim kararı ve arıza formu",async({page,browser,baseURL})=>{
 await login(page);
 const p=await browser.newPage({baseURL,viewport:{width:390,height:844}});
 try{
 const user=testAccount("ogrenci");
 await p.goto("/");
 await p.locator("[name=username]").fill(user.username);
 await p.locator("[name=password]").fill(user.password);
 await p.getByRole("button",{name:"Giriş yap"}).click();
 await p.locator("main").getByRole("link",{name:"İnternet",exact:true}).click();
 const apply=p.getByRole("button",{name:"İnternet başvurusu yap"});
 await expect(apply).toBeDisabled();
 await p.getByRole("checkbox").check();
 await apply.click();
 await expect(p.locator("main")).toContainText("Başvurunuz alındı.");
 const id=(await (await p.request.get("/api/internet?page=1")).json()).items[0].id;
 await page.getByRole("link",{name:"İnternet Yönetimi",exact:true}).click();
 const entry=page.getByRole("row").filter({has:page.getByRole("cell",{name:new RegExp("^#"+id+" ·")})});
 await expect(entry).toHaveCount(1);
 async function decision(label:string,status:string){
 await entry.getByRole("button",{name:label}).click();
 await page.getByLabel("Karar gerekçesi").fill("Yerel deneme");
 await page.getByRole("dialog").getByRole("button",{name:"Kaydet"}).click();
 await expect(entry.locator("li").last()).toContainText(status);
 }
 await decision("Etkinleştir","Etkin");
 await p.reload();
 await expect(p.locator("main")).toContainText("Bağlantı yönergesi");
 await p.getByRole("link",{name:"İnternet sorunu bildir"}).click();
 await p.getByRole("button",{name:"İnternet arızası bildir"}).click();
 await expect(p.getByLabel("Kategori")).toHaveValue("İnternet");
 await expect(p.getByRole("dialog").getByRole("combobox",{name:"Tür",exact:true})).toHaveValue("Arıza Bildirimi");
 await decision("Erişimi iptal et","İptal");
 }finally{await p.close()}
});
