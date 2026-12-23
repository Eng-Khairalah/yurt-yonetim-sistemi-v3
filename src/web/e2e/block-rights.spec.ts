// YYS:regression
import {test, expect, type APIRequestContext} from "@playwright/test";
import {login, testAccount} from "./util";

export async function csrf(ctx: APIRequestContext) {
  return {"X-CSRF-TOKEN": (await (await ctx.get("/api/csrf")).json()).token};
}
export async function connect(ctx: APIRequestContext, user: string) {
  await ctx.clearCookies();
  expect((await ctx.post("/api/login",{headers:await csrf(ctx),data:testAccount(user)})).status()).toBe(200);
}
test("BUG-20 · Bina erişimi, geri alma ve eski oturum",async({page,request})=>{
  await login(page);
  const api=page.request, headers=await csrf(api);
  const find=async()=> (await (await api.post("/api/accounts/search",
    {headers,data:{kind:"hesap",q:"bina-b"}})).json()).items[0];
  const before=await find();
  await connect(request,"bina-b");
  const path="/api/building/rights";
  const own=async()=> (await (await request.get(path)).json()).filter((r:{granted:boolean})=>r.granted);
  expect(await own()).toEqual([]);
  const data={accountId:before.id,version:before.version,capability:"Mali",granted:true};
  expect((await request.post("/api/accounts/rights",{headers:await csrf(request),data})).status()).toBe(403);
  await page.goto("/kullanicilar");
  const toggle=async(label:string)=>{
    await page.locator(".account-row").filter({hasText:"bina-b"}).getByText("Bina erişimi").click();
    const dialog=page.getByRole("dialog");
    const response=page.waitForResponse("**/api/accounts/rights");
    await dialog.locator(".account-row").filter({hasText:"Ücret ve ödeme"}).getByText(label).click();
    expect((await response).status()).toBe(200);
    await expect(dialog).toBeHidden();
  };
  try {
    await toggle("İzin ver");
    expect((await request.get(path)).status()).toBe(401);
    expect((await api.post("/api/accounts/rights",{headers,data})).status()).toBe(409);
    await connect(request,"bina-b");
    expect(await own()).toEqual([{capability:"Mali",granted:true}]);
    await page.reload();
    await toggle("Geri al");
    expect((await request.get(path)).status()).toBe(401);
    await connect(request,"bina-b");
    expect(await own()).toEqual([]);
    expect(await find()).toMatchObject({canDecideLeave:before.canDecideLeave,canDecideMove:before.canDecideMove});
  } finally {
    const latest=await find();
    await api.post("/api/accounts/rights",{headers,data:{...data,version:latest.version,granted:false}});
  }
});
