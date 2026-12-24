// YYS:regression
import {test,expect,type APIRequestContext} from "@playwright/test";
import {randomUUID} from "node:crypto";
import {login} from "./util";

async function post(ctx:APIRequestContext,path:string,data:object){
 const {token}=await (await ctx.get("/api/csrf")).json();
 return ctx.post("/api/"+path,{data,headers:{"X-CSRF-TOKEN":token}});
}
test("Kişisel parola değişimi yalnız bağlı hesabı etkiler ve iki oturumu kapatır",async({page,playwright,baseURL})=>{
 await login(page);
 const admin=page.request;
 const {items}=await (await post(admin,"accounts/search",{kind:"ogrenci"})).json();
 const username="ayar-"+randomUUID();
 const created=await post(admin,"accounts/manage",{action:"Yeni",role:"Öğrenci",studentId:items[0].id,username});
 expect(created.status()).toBe(200);
 const {initial}=await created.json();
 const a=await playwright.request.newContext({baseURL}),b=await playwright.request.newContext({baseURL});
 const next=randomUUID();
 try{
 for(const ctx of [a,b])expect((await post(ctx,"login",{username,password:initial})).status()).toBe(200);
 const data={currentPassword:initial,newPassword:next};
 expect((await post(a,"account/password",{...data,currentPassword:randomUUID()})).status()).toBe(400);
 expect((await post(a,"account/password",{...data,newPassword:initial})).status()).toBe(400);
 expect((await post(a,"account/password",{...data,newPassword:"x"})).status()).toBe(400);
 expect((await a.post("/api/account/password",{data})).status()).toBe(403);
 const replies=await Promise.all([a,b].map(ctx=>post(ctx,"account/password",data)));
 expect(replies.filter(r=>r.status()===204)).toHaveLength(1);
 expect(replies.filter(r=>[400,401,403,409].includes(r.status()))).toHaveLength(1);
 for(const ctx of [a,b])expect((await ctx.get("/api/session")).status()).toBe(401);
 expect((await post(a,"login",{username,password:initial})).status()).toBe(401);
 const signed=await post(a,"login",{username,password:next});
 expect(signed.status()).toBe(200);
 expect((await signed.json()).role).toBe("Öğrenci");
 expect((await admin.get("/api/session")).status()).toBe(200);
 }finally{await a.dispose();await b.dispose()}
});
