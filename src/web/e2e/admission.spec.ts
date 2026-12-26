// YYS:regression
import {fixtureNumber} from "./util";
import {test,expect,type APIRequestContext} from "@playwright/test";
import {testAccount} from "./util";
async function auth(ctx:APIRequestContext,name:string){
 const csrf=async()=>({"X-CSRF-TOKEN":(await (await ctx.get("/api/csrf")).json()).token});
 expect((await ctx.post("/api/login",{headers:await csrf(),data:testAccount(name)})).status()).toBe(200);
 return csrf();
}

test("Kabul yalnız atanmış bina, geçerli aday ve boş yatakla tamamlanır",async({request,playwright,baseURL})=>{
 const a=await playwright.request.newContext({baseURL});
 const b=await playwright.request.newContext({baseURL});
 const parallel=await playwright.request.newContext({baseURL});
 try{
 const headers=await auth(request,"admin");
 const ah=await auth(a,"bina-a"),bh=await auth(b,"bina-b"),ph=await auth(parallel,"bina-a");
 const path="/api/building/admissions";
 const list=async(ctx:APIRequestContext)=>(await ctx.get(path+"?page=1")).json();
 const block=(await (await request.get("/api/dashboard")).json()).blocks.find((x:{code:string})=>x.code==="A");
 const number="K"+fixtureNumber();
 const body={firstName:"Deniz",lastName:"Örnek",number,birthDate:"2004-02-29"};
 const create=(admissionBlockId:number)=>request.post("/api/students",{headers,data:{...body,admissionBlockId}});
 expect((await create(2147483647)).status()).toBe(400);
 const created=await create(block.id);
 expect(created.status()).toBe(200);
 const student=(await created.json()).id;
 const before=(await list(a)).items.find((i:{number:string})=>i.number===number);
 expect(Object.keys(before).sort()).toEqual(["id","name","number","total","version"]);
 const detail=path+"/student?admissionId="+before.id;
 expect((await b.get(detail)).status()).toBe(403);
 expect((await (await a.get(detail)).json()).number).toBe(number);
 const outside=await list(b);
 expect(JSON.stringify(outside)).not.toContain(number);
 const rooms=(await (await a.get("/api/building/rooms?page=1")).json()).rooms;
 const bed=await request.post("/api/beds",{headers,data:{roomId:rooms[0].id,code:number.slice(-10)}});
 expect(bed.status()).toBe(200);
 const data={id:before.id,version:before.version,bedId:(await bed.json()).id};
 expect((await b.post(path,{headers:bh,data})).status()).toBe(409);
 expect((await a.post(path,{headers:ah,data:{...data,bedId:outside.beds[0]?.bedId??2147483647}})).status()).toBe(409);
 expect((await list(a)).items[0]).toEqual(before);
 const results=await Promise.all([a.post(path,{headers:ah,data}),parallel.post(path,{headers:ph,data})]);
 expect(results.map(r=>r.status()).sort()).toEqual([200,409]);
 expect(JSON.stringify(await list(a))).not.toContain(number);
 const {student:profile,charges}=await (await request.get("/api/students/"+student)).json();
 expect(charges).toHaveLength(1);
 expect(charges[0]).toMatchObject({stayId:profile.stayId,feeTypeName:"Yurt",balance:1000});
 expect(profile.stayId).toBeGreaterThan(0);
 expect((await a.get(detail)).status()).toBe(403);
 const placement=path+"/student?placementId="+profile.placementId;
 expect((await b.get(placement)).status()).toBe(403);
 expect((await (await a.get(placement)).json()).number).toBe(number);
 const second=await request.post("/api/students",{headers,data:{...body,number:"R"+fixtureNumber(),admissionBlockId:block.id}});
 const sid=(await second.json()).id;
 const row=(await list(a)).items[0];
 const refusal={id:row.id,version:row.version,reason:"Belge eksik"};
 expect((await b.post(path+"/reject",{headers:bh,data:refusal})).status()).toBe(409);
 expect((await a.post(path+"/reject",{headers:ah,data:{...refusal,reason:" "}})).status()).toBe(400);
 expect((await a.post(path+"/reject",{headers:ah,data:refusal})).status()).toBe(200);
 expect((await a.post(path+"/reject",{headers:ah,data:refusal})).status()).toBe(409);
 const history=(await (await request.get("/api/students/"+sid)).json()).admissions;
 expect(history[0].rejectionReason).toBe(refusal.reason);
 expect((await request.post("/api/admissions",{headers,data:{id:student,version:profile.version,blockId:block.id}})).status()).toBe(409);
 }finally{await a.dispose();await b.dispose();await parallel.dispose()}
});
