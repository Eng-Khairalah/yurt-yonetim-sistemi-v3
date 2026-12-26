// YYS:regression
import {test,expect,type APIRequestContext} from "@playwright/test";
import {testAccount} from "./util";
async function auth(ctx:APIRequestContext,name:string){
 const csrf=async()=>({"X-CSRF-TOKEN":(await (await ctx.get("/api/csrf")).json()).token});
 expect((await ctx.post("/api/login",{headers:await csrf(),data:testAccount(name)})).status()).toBe(200);
 return csrf();
}
test("Taşıma yetkisi, bina sınırı, eski ayrılış ve eşzamanlı karar",async({request,playwright,baseURL})=>{
 const student=await playwright.request.newContext({baseURL});
 const other=await playwright.request.newContext({baseURL});
 const local=await playwright.request.newContext({baseURL});
 const headers=await auth(request,"admin");
 const self=await auth(student,"ogrenci");
 const foreign=await auth(other,"ogrenci2");
 const post=(part:string,data:object)=>request.post("/api/accounts/"+part,{headers,data});
 const grant=async(allow:boolean)=>{
   const {id,version}=(await (await post("search",{kind:"hesap",q:"bina-a"})).json()).items[0];
   expect((await post("manage",{id,version,action:"Yetki",canDecideLeave:true,canDecideMove:allow})).status()).toBe(200);
 };
 const path="/api/moves";
 const list=async(ctx:APIRequestContext)=>(await ctx.get(path+"?page=1")).json();
 try {
  await grant(false);
   await auth(local,"bina-a");
  expect((await local.get(path+"?page=1")).status()).toBe(403);
  await grant(true);
  await local.clearCookies();
  const manager=await auth(local,"bina-a");
  const {current,beds}=await list(student);
  const placementId=current.placementId;
  const cross=beds.find((b:{label:string})=>!b.label.startsWith("A / "));
  expect(Object.keys(cross).sort()).toEqual(["bedId","label"]);
  const send=(bedId:number)=>student.post(path,{headers:self,data:{action:"Gönder",placementId,bedId,reason:"Sessiz oda"}});
  const preview=async()=> (await local.get("/api/building/departure/"+placementId)).json();
  const old=await preview();
  expect(old.pendingMove).toBe(false);
  expect((await send(cross.bedId)).status()).toBe(200);
  expect((await send(cross.bedId)).status()).toBe(409);
  expect((await preview()).pendingMove).toBe(true);
  expect((await local.post("/api/building/departure",{headers:manager,data:{placementId,reason:"Sınama",preview:old.preview}})).status()).toBe(409);
  const pending=await list(student);
  expect(pending.current.placementId).toBe(placementId);
  expect(pending.beds).toContainEqual(cross);
  const candidate=pending.items[0];
  const decide=(ctx:APIRequestContext,h:typeof headers,row:typeof candidate,action:string)=>ctx.post(path,{headers:h,data:{id:row.id,version:row.version,action,reason:"Sınama sonucu"}});
  expect((await list(local)).items).toContainEqual(expect.objectContaining({id:candidate.id,interBuilding:true,canDecide:false}));
  expect((await decide(local,manager,candidate,"Onaylandı")).status()).toBe(403);
  expect((await decide(other,foreign,candidate,"Geri çekildi")).status()).toBe(403);
  expect((await decide(student,self,candidate,"Geri çekildi")).status()).toBe(200);
  const rooms=(await (await local.get("/api/building/rooms?page=1")).json()).rooms;
  const resp=await request.post("/api/beds",{headers,data:{roomId:rooms[0].id,code:String(Date.now()).slice(-10)}});
  expect(resp.status()).toBe(200);
  const id=(await resp.json()).id;
  expect((await send(id)).status()).toBe(200);
  const next=(await list(local)).items[0];
  const pair=await Promise.all([decide(local,manager,next,"Onaylandı"),decide(request,headers,next,"Onaylandı")]);
  expect(pair.map(r=>r.status()).sort()).toEqual([200,409]);
  const after=await list(student);
  expect(after.current.placementId).not.toBe(placementId);
  expect(after.items[0].status).toBe("Onaylandı");
  expect(after.beds.map((b:{bedId:number})=>b.bedId)).not.toContain(id);
 }finally{await grant(true);await local.dispose();await student.dispose();await other.dispose();}
});
