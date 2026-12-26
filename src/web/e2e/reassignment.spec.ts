// YYS:regression
import { portalLink } from "./util";
import {test,expect} from "@playwright/test";
import {login,testAccount} from "./util";

test("H04 · bina devri sonrası odak dönüşü eski görünümü ve açık formu kapatır",async({page,browser,baseURL})=>{
 await login(page);
 const manager=await browser.newPage({baseURL});
 const headers={"X-CSRF-TOKEN":(await (await page.request.get("/api/csrf")).json()).token};
 const post=(op:string,data:object)=>page.request.post("/api/accounts/"+op,{headers,data});
 const lookup=async()=> (await (await post("search",{kind:"hesap",q:"bina-a"})).json()).items[0];
 const before=await lookup();
 const blocks=(await (await page.request.get("/api/dashboard")).json()).blocks;
 const target=blocks.find((b:{code:string})=>b.code==="B");
 const assign=async(blockId:number)=>{
  const {id,version,role}=await lookup();
  expect((await post("manage",{action:"Atama",id,version,role,blockId})).status()).toBe(200);
 };
 const account=testAccount("bina-a");
 async function enter(){
   await manager.locator("[name=username]").fill(account.username);
   await manager.locator("[name=password]").fill(account.password);
   await manager.getByRole("button",{name:"Giriş yap"}).click();
   await expect(manager.locator(".portal main h1")).toBeVisible();
   if(new URL(manager.url()).pathname!=="/bina/odalar")
     await portalLink(manager, "Odalar ve Yataklar");
   await expect(manager.locator("main article").first()).toBeVisible();
 }
 try{
  await manager.goto("/");
  await enter();
  await expect(manager.getByRole("button",{name:"Yatak ekle"})).toHaveCount(0);
  await manager.goto("/bina/yerlestirmeler");
  await manager.getByRole("searchbox").fill("1042");
  await manager.locator(".portal-line").filter({hasText:"1042"})
    .getByRole("button",{name:"Kaydı sonlandır"}).click();
  const reason=manager.getByLabel("Ayrılış gerekçesi");
  await reason.fill("DEVIR");
  await expect(reason).toHaveValue("DEVIR");
  await assign(target.id);
  await manager.bringToFront();
  await manager.evaluate(()=>window.dispatchEvent(new Event("focus")));
  await expect(manager.locator("[name=username]")).toBeVisible();
  await expect(manager.getByRole("dialog")).toHaveCount(0);
  expect((await manager.request.get("/api/building/rooms?page=1")).status()).toBe(401);
  await enter();
  await expect(manager.locator("main")).toContainText(target.name);
  await expect(manager.getByRole("heading",{name:"Oda 101",exact:true})).toHaveCount(0);
 }finally{
   await manager.close();
   if((await lookup()).blockId!==before.blockId)await assign(before.blockId);
 }
});
