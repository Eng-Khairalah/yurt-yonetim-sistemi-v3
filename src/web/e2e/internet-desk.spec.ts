// YYS:regression
import { test, expect } from "@playwright/test";
import { login } from "./util";

test("İnternet yönetiminde sayfalar, arama, durum ve rapor aynı kayıtları kullanır", async ({page})=>{
  await login(page);
  const get = async (query="")=>{
    const response=await page.request.get("/api/internet?page=1"+query);
    expect(response.status()).toBe(200);
    return response.json();
  };
  const data=await get();
  expect(data.report.reduce((n:number,r:{total:number})=>n+r.total,0)).toBe(data.eligibility.total);
  for(const [status,key] of [["Etkin","activeCount"],["Bekliyor","pendingCount"],["Askıda","suspendedCount"]]){
    const filtered=await get("&status="+encodeURIComponent(status));
    expect(filtered.eligibility.total).toBe(data.eligibility[key]);
    for(const item of filtered.items) expect(item.status).toBe(status);
  }
  expect((await get("&q="+encodeURIComponent("Yok'_%"))).eligibility.total).toBe(0);
  for(const item of data.items.slice(0,1)){
    for(const q of [item.studentNumber,...item.studentName.split(" "),"#"+item.id]){
      const found=await get("&q="+encodeURIComponent(q));
      expect(found.items.some((r:{id:number})=>r.id===item.id)).toBe(true);
    }
    if(item.blockId) expect((await get("&blockId="+item.blockId)).items.every((r:{blockId:number})=>r.blockId===item.blockId)).toBe(true);
  }
  if(data.eligibility.total>15){
    const second=await (await page.request.get("/api/internet?page=2")).json();
    expect(data.items).toHaveLength(15);
    expect(second.items.length).toBeGreaterThan(0);
    expect(second.items.some((r:{id:number})=>data.items.some((s:{id:number})=>s.id===r.id))).toBe(false);
  }
  await page.goto("/internet");
  await expect(page.getByText("Aktif Kullanıcılar",{exact:false})).toBeVisible();
  await page.getByLabel("Öğrenci veya talep").fill("Eşleşmeyen-9999");
  await page.getByRole("button",{name:"Filtrele"}).click();
  await expect(page.getByText("Başvuru yok.")).toBeVisible();
});
