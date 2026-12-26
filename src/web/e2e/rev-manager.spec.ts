// YYS:regression
import {test,expect} from "@playwright/test";
import {connect,csrf} from "./block-util";

test("REV-019–021 · yeni bina, dinamik yetkiler ve rapor sınırı",async({request,page},info)=>{
  await connect(request,"admin");
  const headers=await csrf(request);
  const add=async(path:string,data:object)=>{
    const result=await request.post("/api/"+path,{headers,data});
    expect(result.status()).toBe(200);
    return result.json();
  };
  const tag=String(Date.now()).slice(-10);
  const block=await add("blocks",{code:tag,name:"Deneme "+tag});
  const staff=await add("staff",{code:"P"+tag,name:"Yerel Müdür"});
  const username="yerel"+tag;
  const account=await add("accounts/manage",{action:"Yeni",role:"Bina Müdürü",username,blockId:block.id,staffId:staff.id});
  const foreign=(await (await request.get("/api/beds")).json()).find((b:{studentNumber:string})=>b.studentNumber==="1042");
  const ctx=page.request;
  await page.goto("/");
  await page.locator("[name=username]").fill(username);
  await page.locator("[name=password]").fill(account.initial);
  await page.getByRole("button",{name:"Giriş yap"}).click();
  await expect(page).toHaveURL(/\/bina$/);
  await expect(page.locator("dl").getByText("Fiziksel kapasite").locator("../..")).toContainText("0");
  await expect(page.getByRole("searchbox")).toHaveCount(0);
  const rights=await (await ctx.get("/api/building/rights")).json();
  expect(rights).toHaveLength(6);
  expect(rights.every((r:{granted:boolean})=>r.granted)).toBe(true);
  expect((await ctx.get("/api/building/admissions/student?placementId="+foreign.placementId)).status()).toBe(403);
  for(const path of ["moves","portal/leaves"]){
    const response=await ctx.get("/api/"+path+"?page=1");
    expect(response.status()).toBe(200);
    expect((await response.json()).items).toEqual([]);
  }
  await page.setViewportSize({width:390,height:844});
  for(const route of ["ogrenciler","yerlestirmeler"]){
    await page.goto("/bina/"+route);
    await page.getByRole("searchbox").fill("1042");
    await expect(page.locator("main h2").last()).toContainText("· 0");
    await expect(page.locator(".resident-row")).toHaveCount(0);
  }
  await page.goto("/bina/personel");
  await expect(page.locator("main")).toContainText("Görevli personel · 0");
  await page.goto("/bina/rapor");
  const download=page.waitForEvent("download");
  await page.getByText("Bu sayfayı CSV indir").click();
  const stream=await (await download).createReadStream();
  let csv="";
  for await(const part of stream)csv+=part.toString();
  expect(csv.trim().split("\n")).toHaveLength(1);
  await page.getByRole("button",{name:"Menü",exact:true}).click();
  const links=page.getByRole("dialog").getByRole("link");
  await expect(links).toHaveCount(15);
  await expect(links.last()).toHaveText("Hesabım");
  await page.screenshot({path:info.outputPath("bina.png")});
});

test("REV-022 · izin geçmişinde öğrenci, durum ve tarih",async({page,request},info)=>{
  await connect(request,"ogrenci");
  const day=new Date(Date.now()+171*86400000).toISOString().slice(0,10);
  const reason="Gezi "+Date.now();
  const sent=await request.post("/api/portal/leaves",{headers:await csrf(request),data:{
    action:"Gönder",startAt:day+"T08:00",endAt:day+"T11:00",reason
  }});
  expect(sent.status()).toBe(200);
  await connect(page.request,"bina-b");
  const query="/api/portal/leaves?page=1&q=1042&first="+day+"&last="+day;
  expect((await (await page.request.get(query)).json()).items).toEqual([]);
  await connect(page.request,"bina-a");
  const list=await (await page.request.get(query)).json();
  const item=list.items.find((r:{reason:string})=>r.reason===reason);
  expect(item.status).toBe("Bekliyor");
  expect((await page.request.post("/api/portal/leaves",{headers:await csrf(page.request),data:{
    action:"Reddedildi",id:item.id,version:item.version,rejectionReason:"Tarih çakışması"
  }})).status()).toBe(200);
  await page.goto("/bina/izinler");
  await page.getByRole("searchbox").fill("1042");
  await page.getByLabel("İzin durumu").selectOption("Reddedildi");
  await page.getByText("Filtrele",{exact:true}).click();
  const card=page.locator("article").filter({hasText:reason});
  await expect(card).toContainText("Tarih çakışması");
  await expect(card.getByRole("button")).toHaveCount(0);
  await page.screenshot({path:info.outputPath("izin.png")});
});
