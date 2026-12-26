// YYS:regression
import { test, expect } from "@playwright/test";
import { testAccount } from "./util";
import { connect, csrf } from "./block-util";

test("Bina müdürü taslağı saklar, düzenler ve gönderir",async({page})=>{
  const user=testAccount("bina-a");
  await page.goto("/");
  await page.locator("[name=username]").fill(user.username);
  await page.locator("[name=password]").fill(user.password);
  await page.getByRole("button",{name:"Giriş yap"}).click();
  await page.waitForURL("**/bina");
  await page.goto("/bina/ogrenciler");
  const open=page.getByRole("button",{name:"İzin talebi",exact:true}).first();
  await open.click();
  const dialog=page.getByRole("dialog");
  const day=new Date(Date.now()+86400000*481).toISOString().slice(0,10);
  await dialog.getByLabel("Başlangıç",{exact:true}).fill(day+"T09:00");
  await dialog.getByLabel("Bitiş",{exact:true}).fill(day+"T10:00");
  await dialog.getByLabel("Gerekçe").fill("Bina taslak sınaması");
  await dialog.getByText("Taslak Olarak Kaydet").click();
  await expect(dialog).toBeHidden();
  await open.click();
  const option=dialog.getByRole("option").filter({hasText:"Bina taslak sınaması"});
  await dialog.getByLabel("Taslaklarım").selectOption((await option.getAttribute("value"))!);
  await dialog.getByLabel("Gerekçe").fill("Düzenlenmiş talep");
  await dialog.getByText("Onaya Gönder").click();
  await expect(dialog).toBeHidden();
  await expect(page.getByText("İzin onaya gönderildi.")).toBeVisible();
});

test("İnternet arızası ve çözümü rapora yansır",async({request,playwright,baseURL})=>{
  const personal=await playwright.request.newContext({baseURL});
  try {
    await connect(request,"admin");
    await connect(personal,"ogrenci");
    const get=async()=> (await request.get("/api/internet?page=1")).json();
    const before=await get();
    const sent=await personal.post("/api/tickets",{headers:await csrf(personal),data:{
      kind:"Arıza Bildirimi",category:"İnternet",subject:"Örnek erişim sorunu",body:"Simülasyon desteği"}});
    expect(sent.status()).toBe(200);
    const {id}=await sent.json();
    const opened=await get();
    expect(opened.issueCounts.openCount).toBe(before.issueCounts.openCount+1);
    expect(opened.issues[0].id).toBe(id);
    const tickets=await (await request.get("/api/tickets?page=1")).json();
    const {version}=tickets.items.find((t:{id:number})=>t.id===id);
    const reply=await request.post("/api/tickets",{headers:await csrf(request),data:{id,version,status:"Çözüldü",body:"Yönerge paylaşıldı."}});
    expect(reply.status()).toBe(200);
    const resolved=await get();
    expect(resolved.issueCounts.openCount).toBe(before.issueCounts.openCount);
    expect(resolved.replies).toContainEqual(expect.objectContaining({serviceTicketId:id,actor:expect.stringMatching(/^Hesap #\d+$/),status:"Çözüldü",body:"Yönerge paylaşıldı."}));
  } finally {await personal.dispose();}
});
