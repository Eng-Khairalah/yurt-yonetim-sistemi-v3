// YYS:regression
import {test, expect, type APIRequestContext} from "@playwright/test";
import {login} from "./util";

test("ADM1 · İki müdür, görevli ve bina kaydı",async({page,playwright,baseURL})=>{
 test.setTimeout(180000);
 await login(page);
 const code="R"+String(Date.now()).slice(-9);
 const dialog=page.getByRole("dialog");
 const card=page.locator(".building-grid article").filter({hasText:code});
 const button=(name:string)=>page.getByRole("main").getByRole("button",{name,exact:true}).first();
 const save=async(name:string)=>{
  await dialog.getByRole("button",{name,exact:true}).click();
  await expect(dialog).toBeHidden();
 };
 await page.goto("/binalar");
 await button("Yeni bina").click();
 await dialog.getByLabel("Bina kodu").fill(code);
 await dialog.getByLabel("Bina adı").fill("Söğüt "+code);
 await save("Binayı kaydet");
 await card.getByText("Oda ekle").click();
 await dialog.getByLabel("Oda numarası").fill("108");
 await save("Odayı kaydet");
 await card.getByText("Personel ve vardiyalar").click();
 for(const [index,name] of ["Güneş","Deniz","Yağmur"].entries()){
  await button("Personel ekle").click();
  await dialog.getByLabel("Personel kodu").fill(code+index);
  await dialog.getByLabel("Ad soyad").fill(name+" "+code);
  await save("Personeli kaydet");
 }
 await button("Görev tanımla").click();
 await dialog.getByLabel("Görev adı").fill("Temizlik "+code);
 await save("Görevi kaydet");
 await button("Görev ata").click();
 await expect(dialog.locator("select[name=blockId] option:checked")).toContainText(code);
 for(const [field,text] of [["staffId","Yağmur "+code],["dutyId","Temizlik "+code]]){
  const select=dialog.locator("select[name="+field+"]");
  const option=select.locator("option").filter({hasText:text});
  await select.selectOption({label:await option.innerText()});
 }
 await dialog.getByLabel("Başlangıç",{exact:true}).fill("2097-06-01T08:00");
 await dialog.getByLabel("Bitiş",{exact:true}).fill("2097-06-01T11:00");
 await save("Görev ata");
 await page.reload();
 await expect(page.getByRole("row").filter({hasText:"Yağmur "+code}).first()).toBeVisible();
 await page.goto("/binalar");
 await card.getByText("Bina müdürleri").click();
 const sessions:APIRequestContext[]=[];
 try{
  for(const i of [0,1]){
   const username="mudur"+code+i;
   await button("Kullanıcı oluştur").click();
   await dialog.getByLabel("Kullanıcı adı").fill(username);
   await expect(dialog.locator("select[name=block] option:checked")).toContainText(code);
   await dialog.getByLabel("Kişi ara").fill(code+i);
   await dialog.locator(".account-row button").filter({hasText:code+i}).click();
   await dialog.getByRole("button",{name:"Onayla"}).click();
   const password=await dialog.locator("code").innerText();
   await dialog.getByText("Parolayı aldım").click();
   const session=await playwright.request.newContext({baseURL});
   sessions.push(session);
   const token=(await (await session.get("/api/csrf")).json()).token;
   const reply=await session.post("/api/login",{headers:{"X-CSRF-TOKEN":token},data:{username,password}});
   expect(reply.status()).toBe(200);
   expect((await reply.json()).blockName).toContain(code);
   const rooms=await (await session.get("/api/building/rooms?page=1")).json();
   expect(rooms.rooms.map((room:{number:string})=>room.number)).toEqual(["108"]);
   const headers={"X-CSRF-TOKEN":(await (await session.get("/api/csrf")).json()).token};
   const data={roomId:rooms.rooms[0].id,code:"0"+(i+1)};
   expect((await session.post("/api/building/beds",{headers,data})).status()).toBe(403);
   const adminToken=(await (await page.request.get("/api/csrf")).json()).token;
   const bed=await page.request.post("/api/beds",{headers:{"X-CSRF-TOKEN":adminToken},data});
   expect(bed.status()).toBe(200);
   expect((await session.get("/api/beds")).status()).toBe(403);
   expect((await session.post("/api/charges",{headers,data:{}})).status()).toBe(403);
  }
  await page.reload();
  await expect(page.locator("main .account-row")).toHaveCount(2);
  await expect(page.locator("main")).not.toContainText("Yağmur "+code);
  await page.goto("/binalar");
  await expect(card).toContainText("2 boş yatak");
  console.log("ADM1",code);
 }finally{for(const session of sessions)await session.dispose()}
});
