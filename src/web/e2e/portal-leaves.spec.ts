// YYS:regression
import { portalLink } from "./util";
import {test,expect,type APIRequestContext} from "@playwright/test";
import {testAccount} from "./util";
async function auth(ctx:APIRequestContext,name:string){
 const csrf=async()=>({"X-CSRF-TOKEN":(await (await ctx.get("/api/csrf")).json()).token});
 expect((await ctx.post("/api/login",{headers:await csrf(),data:testAccount(name)})).status()).toBe(200);
 return csrf();
}
test("Öğrenci izin akışı, başka öğrenci reddi ve ayrı bina izni",async({request,playwright,baseURL,page})=>{
 const student=await playwright.request.newContext({baseURL});
 const other=await playwright.request.newContext({baseURL});
 const local=await playwright.request.newContext({baseURL});
 const headers=await auth(request,"admin");
 const self=await auth(student,"ogrenci");
 const foreign=await auth(other,"ogrenci2");
 const post=(part:string,data:object)=>request.post("/api/accounts/"+part,{headers,data});
 const grant=async(allow:boolean)=>{
   const {id,version}=(await (await post("search",{kind:"hesap",q:"bina-a"})).json()).items[0];
   expect((await post("manage",{id,version,action:"Yetki",canDecideLeave:allow,canDecideMove:true})).status()).toBe(200);
 };
 const path="/api/portal/leaves";
 const get=async()=> (await (await student.get(path+"?page=1")).json()).items[0];
 const date=new Date(Date.now()+86400000*35).toISOString().slice(0,10);
 const create=async(action:string)=>{
   const r=await student.post(path,{headers:self,data:{action,startAt:date+"T09:00",endAt:date+"T16:00",reason:"Sınama gezisi"}});
   expect(r.status()).toBe(200);
   return get();
 };
 try{
   await grant(false);
   await auth(local,"bina-a");
   expect((await local.get(path+"?page=1")).status()).toBe(403);
   const draft=await create("Taslak");
   const remove={id:draft.id,version:draft.version,action:"Sil"};
   expect((await other.post(path,{headers:foreign,data:remove})).status()).toBe(403);
   expect((await student.post(path,{headers:self,data:remove})).status()).toBe(200);
   const sent=await create("Gönder");
   expect(sent.status).toBe("Bekliyor");
   expect((await student.post(path,{headers:self,data:{id:sent.id,version:sent.version,action:"Geri çek"}})).status()).toBe(200);
   expect((await get()).status).toBe("İptal");
   const next=await create("Gönder");
   await grant(true);
   await local.clearCookies();
   const powers=await auth(local,"bina-a");
   const decision={id:next.id,version:next.version,action:"Reddedildi",rejectionReason:"Belge eksik"};
   expect((await local.post(path,{headers:powers,data:{...decision,rejectionReason:"  "}})).status()).toBe(400);
   expect((await student.post(path,{headers:self,data:decision})).status()).toBe(403);
   expect((await local.post(path,{headers:powers,data:decision})).status()).toBe(200);
   expect((await get()).status).toBe("Reddedildi");
   expect((await get()).rejectionReason).toBe("Belge eksik");
   const account=testAccount("ogrenci");
   await page.goto("/");
   await page.locator("[name=username]").fill(account.username);
   await page.locator("[name=password]").fill(account.password);
   await page.getByRole("button",{name:"Giriş yap"}).click();
   await portalLink(page, "İzinlerim");
   await expect(page.locator("article").filter({hasText:"#"+next.id})).toContainText("Ret gerekçesi · Belge eksik");
   const inbox=async(ctx:APIRequestContext)=>(await (await ctx.get("/api/notifications?page=1")).json()).items;
   const notice=(await inbox(student))[0];
   expect(notice.message).toBe("İzin talebi #"+next.id+" · Reddedildi");
   expect(notice.readAt).toBeNull();
   expect(JSON.stringify(await inbox(other))).not.toContain(notice.message);
   const mark="/api/notifications/"+notice.id+"/read";
   expect((await other.post(mark,{headers:foreign})).status()).toBe(403);
   expect((await inbox(student))[0].readAt).toBeNull();
   expect((await student.post(mark,{headers:self})).status()).toBe(204);
   const read=(await inbox(student))[0];
   expect(read.readAt).toBeTruthy();
   expect(read.unread).toBe(notice.unread-1);
   expect((await (await student.get("/api/session")).json()).unread).toBe(read.unread);
   expect((await student.post(mark,{headers:self})).status()).toBe(204);
   expect((await inbox(student))[0]).toEqual(read);
 }finally{await grant(true);await local.dispose();await student.dispose();await other.dispose();}
});
