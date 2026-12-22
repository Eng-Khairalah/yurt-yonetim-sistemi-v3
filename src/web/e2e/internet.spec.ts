// YYS:regression
import {test,expect,type APIRequestContext} from "@playwright/test";
import {testAccount} from "./util";
import {departureFixture} from "./departure-fixture";
async function auth(ctx:APIRequestContext,data:{username:string;password:string}){
 const csrf=async()=>({"X-CSRF-TOKEN":(await (await ctx.get("/api/csrf")).json()).token});
 expect((await ctx.post("/api/login",{headers:await csrf(),data})).status()).toBe(200);
 return csrf();
}
test("Demo erişimi başvuru, askı, sürüm ve ayrılış",async({request,playwright,baseURL})=>{
 const personal=await playwright.request.newContext({baseURL});
 const manager=await playwright.request.newContext({baseURL});
 try{
 const headers=await auth(request,testAccount("admin"));
 await auth(manager,testAccount("bina-a"));
 const post=(name:string,data:object)=>request.post("/api/"+name,{headers,data});
 const number=await departureFixture(request,false);
 const student=(await (await post("students/search",{q:number})).json()).items[0];
 const username="net-"+number;
 const created=await post("accounts/manage",{action:"Yeni",role:"Öğrenci",username,studentId:student.id});
 expect(created.status()).toBe(200);
 const self=await auth(personal,{username,password:(await created.json()).initial});
 const path="/api/internet";
 const list=async()=> (await personal.get(path+"?page=1")).json();
 const apply=(termsVersion?:string)=>personal.post(path,{headers:self,data:{status:"Bekliyor",termsVersion}});
 expect((await manager.get(path+"?page=1")).status()).toBe(403);
 expect((await apply()).status()).toBe(400);
 const preview=async()=> (await request.get("/api/check-out/"+student.stayId+"/preview")).json();
 const old=await preview();
 expect((await apply("demo-1")).status()).toBe(200);
 expect((await apply("demo-1")).status()).toBe(409);
 const decide=async(status:string)=>{
  const {id,version}=(await list()).items[0];
  const data={id,version,status,reason:"Sınama kararı"};
  expect((await personal.post(path,{headers:self,data})).status()).toBe(403);
  expect((await post("internet",data)).status()).toBe(200);
  expect((await list()).items[0].status).toBe(status);
 };
 await decide("Reddedildi");
 expect((await apply("demo-1")).status()).toBe(200);
 for(const status of ["Etkin","Askıda","Etkin","İptal"])await decide(status);
 expect((await apply("demo-1")).status()).toBe(200);
 await decide("Etkin");
 const checkout=(token:string)=>post("check-out",{stayId:student.stayId,preview:token,confirmDebt:true});
 expect((await checkout(old.preview)).status()).toBe(409);
 const fresh=await preview();
 expect(fresh.internetStatus).toBe("Etkin");
 expect((await checkout(fresh.preview)).status()).toBe(200);
 const after=await list();
 expect(after.items[0].status).toBe("Sona erdi");
 expect(after.eligibility.eligible).toBe(false);
 expect((await apply("demo-1")).status()).toBe(400);
 }finally{await personal.dispose();await manager.dispose()}
});
