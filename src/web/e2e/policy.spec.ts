// YYS:regression
import {fixtureNumber} from "./util";
import { test, expect } from "@playwright/test";
import { login, testAccount } from "./util";

test("BUG-17 · Yurt ayarı, sürüm ve tek kabul tahakkuku", async ({page, playwright, baseURL}) => {
  await login(page);
  const api = page.request;
  const path = "/api/residence-policy";
  const headers = {"X-CSRF-TOKEN": (await (await api.get("/api/csrf")).json()).token};
  const initial = await api.get(path);
  expect(initial.status()).toBe(200);
  const old = await initial.json();
  const post = (url: string, data: object) => api.post(url,{headers,data});
  for (const name of ["bina-a","ogrenci"]) {
    const ctx = await playwright.request.newContext({baseURL});
    try {
      const csrf = async () => ({"X-CSRF-TOKEN":(await (await ctx.get("/api/csrf")).json()).token});
      expect((await ctx.post("/api/login",{headers:await csrf(),data:testAccount(name)})).status()).toBe(200);
      expect((await ctx.get(path)).status()).toBe(403);
      expect((await ctx.post(path,{headers:await csrf(),data:old})).status()).toBe(403);
    } finally { await ctx.dispose(); }
  }
  expect((await post(path,{...old,admissionFee:1.001})).status()).toBe(400);
  await page.goto("/ayarlar");
  const fee = page.getByLabel("Kabul ücreti (₺)");
  await fee.fill("1375,25");
  await page.getByLabel("Vade (gün)").fill("11");
  await page.getByLabel("Azami izin süresi (gün)").fill("9");
  try {
    await page.getByText("Ayarları kaydet",{exact:true}).click();
    await expect(page.getByText("Ayarlar kaydedildi.")).toBeVisible();
    await page.reload();
    await expect(fee).toHaveValue("1375,25");
    expect((await post(path,old)).status()).toBe(409);
    const now = await (await api.get(path)).json();
    expect(now).toMatchObject({dueDays:11,maxLeaveDays:9});
    expect((await (await post(path,now)).json()).version).toBe(now.version);
    const bed = (await (await api.get("/api/beds")).json()).findLast((b:{state:string})=>b.state==="Boş");
    const student = await post("/api/students",{number:"P"+fixtureNumber(),firstName:"Deniz",lastName:"Örnek",birthDate:"2004-02-29"});
    expect(student.status()).toBe(200);
    const studentId = (await student.json()).id;
    const enter = () => post("/api/check-in",{studentId,bedId:bed.bedId});
    expect((await enter()).status()).toBe(200);
    expect((await enter()).status()).toBe(409);
    const profile = await (await api.get("/api/students/"+studentId)).json();
    expect(profile.charges).toHaveLength(1);
    expect(profile.charges[0]).toMatchObject({amount:1375.25,balance:1375.25,feeTypeName:"Yurt"});
    const due = new Date(profile.asOf.slice(0,10)+"T00:00:00Z");
    due.setUTCDate(due.getUTCDate()+11);
    expect(profile.charges[0].dueDate.slice(0,10)).toBe(due.toISOString().slice(0,10));
  } finally {
    const current = await (await api.get(path)).json();
    expect((await post(path,{...old,version:current.version})).status()).toBe(200);
  }
});
