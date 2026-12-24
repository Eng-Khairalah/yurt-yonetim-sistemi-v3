import {expect, type APIRequestContext} from "@playwright/test";
import {testAccount} from "./util";
export async function csrf(ctx: APIRequestContext) {
  return {"X-CSRF-TOKEN": (await (await ctx.get("/api/csrf")).json()).token};
}
export async function connect(ctx: APIRequestContext, user: string) {
  await ctx.clearCookies();
  expect((await ctx.post("/api/login",{headers:await csrf(ctx),data:testAccount(user)})).status()).toBe(200);
}

export async function delegate(admin:APIRequestContext,user:string,capability:string,granted:boolean){
  const headers=await csrf(admin);
  const response=await admin.post("/api/accounts/search",{headers,data:{kind:"hesap",q:user}});
  const account=(await response.json()).items.find((r:{username:string})=>r.username===user);
  const result=await admin.post("/api/accounts/rights",{headers,data:{
    accountId:account.id,version:account.version,capability,granted
  }});
  expect(result.status()).toBe(200);
}
