// YYS:regression
import {test,expect,type APIRequestContext} from "@playwright/test";
import {testAccount} from "./util";
async function auth(ctx:APIRequestContext,name:string){
 const csrf=async()=>({"X-CSRF-TOKEN":(await (await ctx.get("/api/csrf")).json()).token});
 expect((await ctx.post("/api/login",{headers:await csrf(),data:testAccount(name)})).status()).toBe(200);
 return csrf();
}
test("Özel başvuru yalnız öğrenci ve yurt müdürüne açılır",async({request,playwright,baseURL})=>{
 const student=await playwright.request.newContext({baseURL});
 const other=await playwright.request.newContext({baseURL});
 const local=await playwright.request.newContext({baseURL});
 try{
 const headers=await auth(request,"admin");
 const self=await auth(student,"ogrenci");
 await auth(other,"ogrenci2");
 await auth(local,"bina-a");
 const path="/api/tickets";
 const list=async(ctx:APIRequestContext)=>(await ctx.get(path+"?page=1")).json();
 const secret="Özel metin "+Date.now();
 const data={kind:"Şikâyet",category:"Bina müdürü",subject:secret,body:secret};
 const saved=await student.post(path,{headers:self,data});
 expect(saved.status()).toBe(200);
 const {id}=await saved.json();
 expect((await local.get(path+"?page=1")).status()).toBe(403);
 expect(JSON.stringify(await list(other))).not.toContain(secret);
 for(const ctx of [request,other,local]){
  expect(await (await ctx.get("/api/notifications?page=1")).text()).not.toContain(secret);
 }
 const first=(await list(request)).items[0];
 expect(first.id).toBe(id);
 expect(first.body).toBe(secret);
 const reply=(status:string,version:string)=>({id,version,status,body:"Yanıt "+status});
 expect((await student.post(path,{headers:self,data:reply("İşlemde",first.version)})).status()).toBe(403);
 for(const status of ["İşlemde","Çözüldü","Kapandı"]){
  const row=(await list(request)).items[0];
  expect((await request.post(path,{headers,data:reply(status,row.version)})).status()).toBe(200);
  expect((await request.post(path,{headers,data:reply(status,row.version)})).status()).toBe(409);
 }
 const result=await list(student);
 expect(result.items[0].status).toBe("Kapandı");
 expect(result.replies.filter((r:{serviceTicketId:number})=>r.serviceTicketId===id).map((r:{status:string})=>r.status)).toEqual(["İşlemde","Çözüldü","Kapandı"]);
 expect((await request.post(path,{headers,data:reply("İşlemde",result.items[0].version)})).status()).toBe(409);
 }finally{await student.dispose();await other.dispose();await local.dispose()}
});
