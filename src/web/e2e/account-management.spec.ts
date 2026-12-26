// YYS:regression
import { test,expect,type APIRequestContext } from "@playwright/test";
import { testAccount } from "./util";

async function signIn(ctx:APIRequestContext,data:{username:string;password:string}) {
 const csrf=async()=>({"X-CSRF-TOKEN":(await (await ctx.get("/api/csrf")).json()).token});
 expect((await ctx.post("/api/login",{data,headers:await csrf()})).status()).toBe(200);
 return await csrf();
}
test("Atama eski oturumu ve yetkileri iptal eder, öğrenci bağı tekrarlanamaz",async({request,playwright,baseURL})=>{
 const headers=await signIn(request,testAccount("admin"));
 const post=(name:string,data:object)=>request.post("/api/accounts/"+name,{data,headers});
 const find=async()=> (await (await post("search",{kind:"hesap",q:"bina-a"})).json()).items[0];
 const manager=await find();
 const blocks=(await (await request.get("/api/dashboard")).json()).blocks;
 const second=(await (await post("search",{kind:"hesap",q:"bina-b"})).json()).items[0];
 const target=blocks.find((b:{id:number})=>b.id===second.blockId);
 expect(target.id).not.toBe(manager.blockId);
 const other=await playwright.request.newContext({baseURL});
 try {
   const h=await signIn(other,testAccount("bina-a"));
   expect((await other.post("/api/accounts/search",{headers:h,data:{kind:"hesap"}})).status()).toBe(403);
   const grant={action:"Yetki",id:manager.id,version:manager.version,canDecideLeave:true,canDecideMove:false};
   expect((await post("manage",grant)).status()).toBe(200);
   expect((await other.get("/api/session")).status()).toBe(401);
   expect((await post("manage",grant)).status()).toBe(409);
   const updated=await find();
   expect(updated.canDecideLeave).toBe(true);
   await signIn(other,testAccount("bina-a"));
   const move={action:"Atama",id:manager.id,version:updated.version,role:manager.role,blockId:target.id};
   expect((await post("manage",move)).status()).toBe(200);
   expect((await other.get("/api/session")).status()).toBe(401);
   const moved=await find();
   expect(moved.blockId).toBe(target.id);
   expect(moved).toMatchObject({canDecideLeave:true,canDecideMove:true});
   const managers=async(blockId:number)=>(await (await post("search",{kind:"hesap",blockId})).json()).items;
   const assigned=await managers(target.id);
   expect(assigned.map((row:{username:string})=>row.username)).toEqual(expect.arrayContaining(["bina-a","bina-b"]));
   expect(assigned.every((row:{blockId:number,role:string})=>row.blockId===target.id&&row.role==="Bina Müdürü")).toBe(true);
   expect(await managers(manager.blockId)).not.toContainEqual(expect.objectContaining({id:manager.id}));
   expect((await post("search",{kind:"ogrenci",blockId:target.id})).status()).toBe(400);
 }finally{
   await other.dispose();
   const final=await find();
   if(final.blockId!==manager.blockId)
     expect((await post("manage",{action:"Atama",id:manager.id,version:final.version,role:manager.role,blockId:manager.blockId})).status()).toBe(200);
   else if(!final.canDecideLeave || !final.canDecideMove)
     await post("manage",{action:"Yetki",id:manager.id,version:final.version,canDecideLeave:true,canDecideMove:true});
 }
 const student=(await (await post("search",{kind:"ogrenci"})).json()).items[0];
 const data={action:"Yeni",role:"Öğrenci",username:"test-"+Date.now(),studentId:student.id};
 const created=await post("manage",data);
 expect(created.status()).toBe(200);
 const {initial}=await created.json();
 expect(typeof initial==="string" && initial.length>=32).toBeTruthy();
 expect((await post("manage",{...data,username:data.username+"x"})).status()).toBe(409);
 const personal=await playwright.request.newContext({baseURL});
 try{
   await signIn(personal,{username:data.username,password:initial});
   expect((await (await personal.get("/api/student/home")).json()).summary.number).toBe(student.number);
 }finally{await personal.dispose();}
});
