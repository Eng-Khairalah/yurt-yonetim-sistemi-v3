// YYS:regression
import { portalLink } from "./util";
import {test,expect} from "@playwright/test";
import {connect,csrf,delegate} from "./block-util";
import {testAccount} from "./util";

test("BUG-20 · personel yetkisi yalnız atanmış binada vardiya yönetir",async({request,page})=>{
  await connect(request,"admin");
  const headers=await csrf(request);
  const post=(path:string,data:object)=>request.post("/api/"+path,{headers,data});
  const {blocks,duties}=await (await request.get("/api/data")).json();
  const base={dutyId:duties[0].id,startAt:"2098-06-02T09:00",endAt:"2098-06-02T11:00"};
  async function fixture(block:string){
    const blockId=blocks.find((b:{code:string})=>b.code===block).id;
    const code=block+Date.now();
    const {id:staffId}=await (await post("staff",{code,name:code})).json();
    expect((await post("assignments",{...base,staffId,blockId})).status()).toBe(200);
    const result=await post("operations/assignments/search",{blockId,q:code,filter:"next"});
    const [{id,version}]=(await result.json()).items;
    return {staffId,code,id,version};
  }
  const a=await fixture("A"),other=await fixture("C");
  const user=testAccount("bina-a");
  const ctx=page.request,url="/api/building/shifts";
  const send=async(data:object)=>ctx.post(url,{headers:await csrf(ctx),data});
  const data={...base,staffId:a.staffId,startAt:"2098-06-03T09:00",endAt:"2098-06-03T11:00"};
  await delegate(request,user.username,"Personel",false);
  await connect(ctx,user.username);
  expect((await ctx.get(url)).status()).toBe(403);
  expect((await send(data)).status()).toBe(403);
  await delegate(request,user.username,"Personel",true);
  try{
    await page.context().clearCookies();
    await page.goto("/");
    await page.locator("[name=username]").fill(user.username);
    await page.locator("[name=password]").fill(user.password);
    await page.getByRole("button",{name:"Giriş yap"}).click();
    const main=page.locator("main");
    await portalLink(page, "Görevler");
    const rows=main.locator(".portal-line").filter({hasText:a.code});
    await expect(rows).toHaveCount(1);
    await expect(main).not.toContainText(other.code);
    expect((await send({...data,staffId:other.staffId})).status()).toBe(403);
    expect((await send({id:other.id,version:other.version,reason:"Deneme",cancel:true})).status()).toBe(403);
    expect((await ctx.post("/api/assignments",{headers:await csrf(ctx),data})).status()).toBe(403);
    expect((await send({...base,staffId:a.staffId})).status()).toBe(409);
    const dialog=page.getByRole("dialog");
    await main.getByText("Vardiya ekle").click();
    await dialog.getByLabel("Personel").selectOption(String(a.staffId));
    await dialog.getByLabel("Başlangıç").fill(data.startAt);
    await dialog.getByLabel("Bitiş").fill(data.endAt);
    await dialog.getByText("Kaydet").click();
    await expect(rows).toHaveCount(2);
    await rows.last().getByText("Düzenle").click();
    await dialog.getByLabel("Bitiş").fill("2098-06-03T12:00");
    await dialog.getByLabel("Gerekçe").fill("Süre uzatıldı");
    await dialog.getByText("Kaydet").click();
    await expect(rows.last()).toContainText("12:00");
    await rows.last().getByText("İptal et").click();
    await dialog.getByLabel("Gerekçe").fill("Plan değişti");
    await dialog.getByText("İptali onayla").click();
    await expect(rows).toHaveCount(1);
  }finally{await delegate(request,user.username,"Personel",false);}
  expect((await ctx.get(url)).status()).toBe(401);
  await connect(ctx,user.username);
  expect((await ctx.get(url)).status()).toBe(403);
  expect((await send(data)).status()).toBe(403);
  await delegate(request,user.username,"Personel",true);
});
