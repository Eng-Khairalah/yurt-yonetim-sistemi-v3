// YYS:regression
import {test,expect} from "@playwright/test";
import {connect} from "./block-util";

test("REV-039 · afiş, uzun başlık, durum, tema ve işlem hizası",async({page})=>{
  await connect(page.request,"ogrenci2");
  const items=["Açık","Yakında","Kapalı","Dolu","Açık"].map((windowState,i)=>({
    id:i+1,name:i===1?"Uzun başlık ".repeat(10):"Kültür "+i,windowState,
    location:"Salon",description:"Yalnız ayrıntıda",status:"Yayında",total:5,
    hasPoster:i===0,startsAt:"2099-02-03T10:30:00",version:"AA==",
  }));
  await page.route("**/api/programs?*",r=>r.fulfill({json:{
    items,applications:[{programId:5,status:"Bekliyor"}],audience:[],
  }}));
  await page.route("**/api/programs/1/poster?*",r=>r.fulfill({contentType:"image/png",
    body:Buffer.from("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=","base64")}));
  await page.setViewportSize({width:1440,height:960});
  await page.goto("/ogrenci/programlar");
  const cards=page.locator(".event-summary");
  await expect(cards).toHaveCount(5);
  await expect(cards.first().locator("img")).toHaveJSProperty("naturalWidth",1);
  await expect(cards.locator(".event-art")).toHaveCount(4);
  await expect(cards.first().getByRole("button")).toBeEnabled();
  for(let i=1;i<5;i++)await expect(cards.nth(i).getByRole("button")).toBeDisabled();
  await expect(page.getByText("Yalnız ayrıntıda")).toHaveCount(0);
  for(const scheme of ["light","dark"] as const){
    await page.getByRole("button",{name:/Görünüm teması:/}).click();
    await page.getByRole("button",{name:scheme==="light"?"Açık Tema":"Koyu Tema",exact:true}).click();
    await expect(page.locator("html")).toHaveAttribute("data-theme",scheme);
    const sizes=await cards.evaluateAll(nodes=>nodes.slice(0,2).map(n=>{
      const b=n.getBoundingClientRect();
      return [b.y,b.height,n.querySelector(".event-actions")!.getBoundingClientRect().y,
        n.querySelector("img,[role=img]")!.getBoundingClientRect().height];
    }));
    expect(sizes[0]).toEqual(sizes[1]);
  }
  await page.setViewportSize({width:360,height:800});
  expect(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth)).toBe(true);
});
