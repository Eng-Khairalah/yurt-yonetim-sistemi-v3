// YYS:regression
import {test,expect,type APIRequestContext} from "@playwright/test";
import {testAccount} from "./util";
async function auth(ctx:APIRequestContext,name:string){
 const csrf=async()=>({"X-CSRF-TOKEN":(await (await ctx.get("/api/csrf")).json()).token});
 expect((await ctx.post("/api/login",{headers:await csrf(),data:testAccount(name)})).status()).toBe(200);
 return csrf();
}
test("Bina sınırı, dolu yatak, tekil kod ve kalıcı kaldırma",async({request,playwright,baseURL})=>{
 const admin=await playwright.request.newContext({baseURL});
 const other=await playwright.request.newContext({baseURL});
 try{
 const headers=await auth(request,"bina-a");
 const outside=await auth(other,"bina-b");
 const rooms=async()=>await (await request.get("/api/building/rooms?page=1")).json();
 const list=await rooms();
 const bed=list.beds.find((b:{state:string})=>b.state==="Dolu");
 const ah=await auth(admin,"admin");
 const action=(data:object)=>admin.post("/api/building/beds",{headers:ah,data});
 const remove=(b:typeof bed)=>({roomId:b.roomId,bedId:b.bedId,version:b.version,reason:"Örnek hizmet sonu"});
 expect((await action(remove(bed))).status()).toBe(409);
 const data={roomId:bed.roomId,code:String(Date.now()).slice(-10)};
 expect((await other.post("/api/building/beds",{headers:outside,data})).status()).toBe(403);
 for(const change of [data,remove(bed)]) {
   expect((await request.post("/api/building/beds",{headers,data:change})).status()).toBe(403);
 }
 for(const route of ["beds","rooms","blocks","charges","reverse","accounts/manage"]){
   expect((await request.post("/api/"+route,{headers,data:{}})).status()).toBe(403);
 }
 const added=await action(data);
 expect(added.status()).toBe(200);
 expect((await action(data)).status()).toBe(409);
 const id=(await added.json()).id;
 const current=async()=> (await rooms()).beds.find((b:{bedId:number})=>b.bedId===id);
 const fresh=await current();
 expect(fresh.state).toBe("Boş");
 expect((await action({...remove(fresh),reason:""})).status()).toBe(400);
 expect((await action(remove(fresh))).status()).toBe(200);
 expect((await current()).state).toBe("Kaldırıldı");
 expect((await action(remove(fresh))).status()).toBe(409);
 }finally{await admin.dispose();await other.dispose()}
});
