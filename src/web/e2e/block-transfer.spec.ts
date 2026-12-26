// YYS:regression
import {test,expect} from "@playwright/test";
import {connect,csrf} from "./block-util";
import {testAccount} from "./util";

test("BUG-20 · bina içi taşıma için yetki, sınır ve geri alma",async({request,page})=>{
  await connect(request,"admin");
  const headers=await csrf(request);
  const user=testAccount("bina-a");
  async function change(allow:boolean){
    const response=await request.post("/api/accounts/search",{headers,data:{kind:"hesap",q:user.username}});
    const account=(await response.json()).items.find((a:{username:string})=>a.username===user.username);
    expect(account.canDecideMove).toBe(!allow);
    expect((await request.post("/api/accounts/manage",{headers,data:{action:"Yetki",id:account.id,
      version:account.version,canDecideLeave:account.canDecideLeave,canDecideMove:allow}})).status()).toBe(200);
  }
  type Bed={bedId:number;roomId:number;placementId:number;studentNumber:string;blockCode:string;state:string};
  const beds=async():Promise<Bed[]>=> (await request.get("/api/beds")).json();
  const rows=await beds();
  const source=rows.find(x=>x.studentNumber==="1043")!;
  const outside=rows.find(x=>x.blockCode!=="A" && x.placementId)!;
  const foreign=rows.find(x=>x.blockCode!=="A" && x.state==="Boş")!;
  const code=String(Date.now()).slice(-10);
  const added=await request.post("/api/beds",{headers,data:{roomId:source.roomId,code}});
  expect(added.status()).toBe(200);
  const target=(await added.json()).id;
  const ctx=page.request;
  const url="/api/building/transfer";
  const read=(id:number)=>ctx.get(url+"/"+id);
  const send=async(placementId:number,bedId:number)=>ctx.post(url,{headers:await csrf(ctx),data:{placementId,bedId}});
  await change(false);
  await connect(ctx,user.username);
  expect((await read(source.placementId)).status()).toBe(403);
  expect((await send(source.placementId,target)).status()).toBe(403);
  await change(true);
  try{
    expect((await read(source.placementId)).status()).toBe(401);
    await page.context().clearCookies();
    await page.goto("/");
    await page.locator("[name=username]").fill(user.username);
    await page.locator("[name=password]").fill(user.password);
    await page.getByRole("button",{name:"Giriş yap"}).click();
    await page.waitForURL("**/bina");
    await page.goto("/bina/yerlestirmeler");
    await page.getByRole("searchbox").fill("1043");
    expect((await read(outside.placementId)).status()).toBe(403);
    expect((await send(outside.placementId,target)).status()).toBe(403);
    expect((await send(source.placementId,foreign.bedId)).status()).toBe(403);
    const allowed=new Set(rows.filter(x=>x.blockCode==="A" && x.state==="Boş").map(x=>x.bedId));
    allowed.add(target);
    expect(new Set((await (await read(source.placementId)).json()).map((x:Bed)=>x.bedId))).toEqual(allowed);
    const resident=page.locator(".portal-line").filter({hasText:"1043"});
    await resident.getByRole("button",{name:"Yatak değiştir"}).click();
    await page.getByLabel("Yeni yatak").selectOption(String(target));
    await page.getByRole("button",{name:"Taşımayı onayla"}).click();
    await expect(resident).toContainText(code);
    await page.reload();
    await page.getByRole("searchbox").fill("1043");
    await expect(resident).toContainText(code);
    const moved=(await beds()).find(x=>x.studentNumber==="1043")!;
    expect(moved.bedId).toBe(target);
    expect((await send(moved.placementId,source.bedId)).status()).toBe(200);
  }finally{await change(false);}
  const current=(await beds()).find(x=>x.studentNumber==="1043")!;
  expect(current.bedId).toBe(source.bedId);
  expect((await read(current.placementId)).status()).toBe(401);
  await connect(ctx,user.username);
  expect((await read(current.placementId)).status()).toBe(403);
  expect((await send(current.placementId,target)).status()).toBe(403);
  await change(true);
});
