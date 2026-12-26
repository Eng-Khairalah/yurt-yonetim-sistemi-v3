// YYS:regression
import { portalLink } from "./util";
import {test,expect} from "@playwright/test";
import {testAccount} from "./util";
import {connect,csrf,delegate} from "./block-util";

test("BUG-20 · internet kararları yalnız yerel aktif kayıtlar için",async({page,request,playwright,baseURL})=>{
  const student=await playwright.request.newContext({baseURL});
  await connect(request,"admin");
  await connect(student,"ogrenci");
  const first=await student.post("/api/internet",{headers:await csrf(student),data:{status:"Bekliyor",termsVersion:"demo-1"}});
  expect(first.status()).toBe(200);
  const current=async()=> (await (await student.get("/api/internet?page=1")).json()).items[0];
  const {id,version}=await current();
  const ctx=page.request,user=testAccount("bina-a");
  const path="/api/building/internet";
  const list=()=>ctx.get(path+"?page=1");
  const decide=async(status:string,v:string)=>ctx.post(path,{headers:await csrf(ctx),data:{id,version:v,status,reason:"Deneme"}});
  await delegate(request,user.username,"İnternet",false);
  await connect(ctx,user.username);
  expect((await list()).status()).toBe(403);
  expect((await decide("Etkin",version)).status()).toBe(403);
  await delegate(request,"bina-b","İnternet",true);
  try{
    await connect(ctx,"bina-b");
    const response=await list();
    expect(response.status()).toBe(200);
    expect((await response.json()).items.some((r:{id:number})=>r.id===id)).toBe(false);
    expect((await decide("Etkin",version)).status()).toBe(403);
  }finally{await delegate(request,"bina-b","İnternet",true);}
  await delegate(request,user.username,"İnternet",true);
  try{
    await page.context().clearCookies();
    await page.goto("/");
    await page.locator("[name=username]").fill(user.username);
    await page.locator("[name=password]").fill(user.password);
    await page.getByRole("button",{name:"Giriş yap"}).click();
    await portalLink(page, "İnternet Yönetimi");
    const entry=page.getByRole("row").filter({hasText:"#"+id+" ·"});
    await entry.getByRole("button",{name:"Etkinleştir"}).click();
    await page.getByLabel("Karar gerekçesi").fill("Yerel onay");
    await page.getByRole("dialog").getByRole("button",{name:"Kaydet"}).click();
    await expect(entry.locator("li").last()).toContainText("Etkin · Siz · Yerel onay");
    await expect(entry).not.toContainText("Hesap #");
    expect((await current()).status).toBe("Etkin");
    expect((await decide("Askıda",version)).status()).toBe(409);
    for(const status of ["Askıda","Etkin","İptal"]){
      expect((await decide(status,(await current()).version)).status()).toBe(200);
      expect((await current()).status).toBe(status);
    }
  }finally{await delegate(request,user.username,"İnternet",false);}
  expect((await list()).status()).toBe(401);
  await connect(ctx,user.username);
  expect((await list()).status()).toBe(403);
  expect((await decide("Etkin",version)).status()).toBe(403);
  await student.dispose();
  await delegate(request,user.username,"İnternet",true);
});
