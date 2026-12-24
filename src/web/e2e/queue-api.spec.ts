// YYS:regression
import {test,expect} from "@playwright/test";
import {testAccount} from "./util";
test("İnceleme sırası yönetim kapsamı, tür ve geçmiş",async({playwright,baseURL})=>{
 const path="/api/review-queue";
 for(const name of ["ogrenci","bina-a","admin"]){
  const ctx=await playwright.request.newContext({baseURL});
  try{
   expect((await ctx.get(path)).status()).toBe(401);
   const token=(await (await ctx.get("/api/csrf")).json()).token;
   expect((await ctx.post("/api/login",{data:testAccount(name),headers:{"X-CSRF-TOKEN":token}})).status()).toBe(200);
   const response=await ctx.get(path+"?kind=İzin&page=1");
   if(name!=="admin"){
    expect(response.status()).toBe(403);
    expect((await ctx.get(path+"?history=true")).status()).toBe(403);
    continue;
   }
   expect(response.status()).toBe(200);
   const {items,total}=await response.json();
   const summary=await (await ctx.get("/api/dashboard")).json();
   expect(total).toBe(summary.pendingLeaves);
   expect(items).toHaveLength(Math.min(12,total));
   for(const row of items)expect(row).toMatchObject({kind:"İzin",status:"Bekliyor"});
   expect((await ctx.get(path+"?page=0")).status()).toBe(400);
   expect((await ctx.get(path+"?kind=Yok")).status()).toBe(400);
   const history=await ctx.get(path+"?history=true");
   expect(history.status()).toBe(200);
   for(const row of (await history.json()).items)expect(["Bekliyor","Taslak","Alındı","İşlemde"]).not.toContain(row.status);
  }finally{await ctx.dispose()}
 }
});
