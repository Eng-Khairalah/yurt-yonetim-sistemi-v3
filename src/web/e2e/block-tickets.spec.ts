// YYS:regression
import { portalLink } from "./util";
import {test,expect} from "@playwright/test";
import {connect,csrf,delegate} from "./block-util";
import {testAccount} from "./util";

test("BUG-20 · paylaşım onayı, özel başvuru, bina sınırı ve yanıt",async({request,page,browser,baseURL})=>{
  await connect(request,"admin");
  const manager=await browser.newPage({baseURL});
  const student=page.request,ctx=manager.request;
  const user=testAccount("bina-a");
  const path="/api/building/tickets";
  const shared=()=>ctx.get(path+"?page=1");
  const send=async(id:number,version:string)=>ctx.post(path,{headers:await csrf(ctx),data:{id,version,status:"Çözüldü",body:"Yanıt"}});
  await connect(student,"ogrenci");
  await page.goto("/ogrenci/basvuru");
  const title="Kat önerisi "+Date.now();
  const data={subject:title+" özel",category:"Bina müdürü",kind:"Şikâyet",body:"Özel görüşme"};
  const headers=await csrf(student);
  expect((await student.post("/api/tickets",{headers,data:{...data,share:"Bina"}})).status()).toBe(400);
  expect((await student.post("/api/tickets",{headers,data})).status()).toBe(200);
  await page.getByRole("button",{name:"Yeni başvuru"}).click();
  const form=page.getByRole("dialog");
  await form.getByLabel("Tür").selectOption("Öneri");
  await form.getByLabel("Kategori").selectOption("Bina müdürü");
  await expect(form.getByRole("checkbox")).toHaveCount(0);
  await form.getByLabel("Kategori").selectOption("Konaklama");
  await expect(form.getByRole("checkbox")).not.toBeChecked();
  await form.getByRole("checkbox").check();
  await form.getByLabel("Konu").fill(title);
  await form.getByLabel("Açıklama").fill("Kat çalışma odası");
  await form.getByText("Gönder").click();
  await expect(page.getByText(title,{exact:true})).toBeVisible();
  const [ticket,secret]=(await (await student.get("/api/tickets?page=1")).json()).items;
  await delegate(request,user.username,"Başvuru",false);
  await connect(ctx,user.username);
  expect((await shared()).status()).toBe(403);
  await delegate(request,user.username,"Başvuru",true);
  try{
    await delegate(request,"bina-b","Başvuru",true);
    try{
      await connect(ctx,"bina-b");
      expect(await (await shared()).text()).not.toContain(title);
      expect((await send(ticket.id,ticket.version)).status()).toBe(403);
    }finally{await delegate(request,"bina-b","Başvuru",true);}
    await manager.context().clearCookies();
    await manager.goto("/");
    await manager.locator("[name=username]").fill(user.username);
    await manager.locator("[name=password]").fill(user.password);
    await manager.getByRole("button",{name:"Giriş yap"}).click();
    await portalLink(manager, "Şikâyet ve Öneriler");
    await expect(manager.getByText(title,{exact:true})).toBeVisible();
    expect(await (await shared()).text()).not.toContain(data.subject);
    expect((await send(secret.id,secret.version)).status()).toBe(403);
    await manager.locator("article").filter({hasText:title}).getByText("Yanıtla").click();
    const reply=manager.getByRole("dialog");
    await reply.getByLabel("Durum").selectOption("Çözüldü");
    await reply.getByLabel("Öğrenciye yanıt").fill("Oda hazır");
    await reply.getByText("Gönder").click();
    await expect(reply).toHaveCount(0);
    await page.reload();
    await expect(page.locator("article").filter({hasText:"Kat çalışma odası"}).first()).toContainText("Oda hazır");
  }finally{await delegate(request,user.username,"Başvuru",false);}
  expect((await shared()).status()).toBe(401);
  await connect(ctx,user.username);
  expect((await shared()).status()).toBe(403);
  expect((await send(ticket.id,ticket.version)).status()).toBe(403);
  await manager.close();
  await delegate(request,user.username,"Başvuru",true);
});
