// YYS:regression
import { portalLink } from "./util";
import { test,expect } from "@playwright/test";
import { connect,csrf,delegate } from "./block-util";
import { testAccount } from "./util";
test("BUG-20 · Yerel rapor, mali okuma ve geçiş sınırları",async({page,request,playwright,baseURL})=>{
  await connect(request,"admin");
  const b=await playwright.request.newContext({baseURL});
  const target="bina-a";
  const capabilities=["Mali","Rapor","Geçiş"];
  const path=(capability:string)=>"/api/building/operations?page=1&capability="+encodeURIComponent(capability);
  const user=testAccount(target);
  const api=page.request;
  try {
    for(const c of capabilities) await delegate(request,target,c,false);
    await connect(api,target);
    for(const c of capabilities) expect((await api.get(path(c))).status()).toBe(403);
    for(const c of capabilities) await delegate(request,target,c,true);
    await api.clearCookies();
    await page.goto("/");
    await page.locator("[name=username]").fill(user.username);
    await page.locator("[name=password]").fill(user.password);
    await page.getByRole("button",{name:"Giriş yap"}).click();
    const main=page.locator("main");
    await portalLink(page, "Raporlar");
    await expect(main).toContainText("1042");
    await expect(main).toContainText("Personel ve görevler");
    await page.goto("/bina/mali");
    await expect(main).toContainText("1042");
    const bills=await (await api.get(path("Mali"))).json();
    expect(bills.items.some((r:{number:string})=>r.number==="1042")).toBe(true);
    expect(bills.items.every((r:{label:string})=>r.label.startsWith("A /"))).toBe(true);
    // 1043 artık A'da, fakat Eylül 2026 tahakkuku B binasında düzenlendi.
    expect(bills.items.some((r:{number:string;period:string})=>r.number==="1043" && r.period.startsWith("2026-09"))).toBe(false);
    expect(bills.details.every((p:{chargeId:number})=>bills.items.some((r:{chargeId:number})=>r.chargeId===p.chargeId))).toBe(true);
    const headers=await csrf(api);
    for (const action of ["payments","charges","reverse"]) {
      expect((await api.post("/api/"+action,{headers,data:{}})).status()).toBe(403);
    }
    await connect(b,"bina-b");
    const other=await (await b.post("/api/building/residents",{headers:await csrf(b),data:{q:"",page:1}})).json();
    const outside=other.items[0] ?? (await (await request.get("/api/beds")).json()).find((x:{blockCode:string;placementId:number})=>x.blockCode==="C" && x.placementId);
    expect(outside.placementId).toBeGreaterThan(0);
    const gate=(placementId:number)=>api.post("/api/building/gate",{headers,data:{placementId,direction:"Çıkış"}});
    expect((await gate(outside.placementId)).status()).toBe(403);
    const gates=await (await api.get(path("Geçiş"))).json();
    expect(gates.items.every((r:{label:string})=>r.label.startsWith("A /"))).toBe(true);
    const first=gates.items.find((r:{number:string})=>r.number==="1042");
    const placements=(await (await request.get("/api/students/"+(await (await request.get("/api/beds")).json())
      .find((b:{studentNumber:string})=>b.studentNumber==="1042").studentId)).json()).placements;
    if(placements.length>1) expect(first.eventAt).toBeNull();
    await page.goto("/bina/gecis");
    const row=main.locator("article").filter({hasText:"1043"});
    await row.getByRole("button",{name:"Çıkış kaydet"}).click();
    await row.getByRole("button",{name:"Giriş kaydet"}).click();
    await expect(row.getByRole("button",{name:"Çıkış kaydet"})).toBeVisible();
    for(const c of capabilities) await delegate(request,target,c,false);
    expect((await api.get(path("Rapor"))).status()).toBe(401);
    await connect(api,target);
    for(const c of capabilities) expect((await api.get(path(c))).status()).toBe(403);
    await page.goto("/bina/rapor");
    await expect(page).toHaveURL(/\/bina$/);
  } finally {
    for(const c of capabilities) await delegate(request,target,c,true);
    await b.dispose();
  }
});
