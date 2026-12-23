// YYS:regression
import { test, expect } from "@playwright/test";
import { login, testAccount } from "./util";

test("BUG-02 ve BUG-18 · İzin oluşturma, gönderme ve onay", async ({ page, request }) => {
  await login(page);
  const api = page.request;
  const headers = {"X-CSRF-TOKEN": (await (await api.get("/api/csrf")).json()).token};
  const path = "/api/residence-policy";
  const old = await (await api.get(path)).json();
  const limit = async (maxLeaveDays: number) => {
    const latest = await (await api.get(path)).json();
    expect((await api.post(path,{headers,data:{...latest,maxLeaveDays}})).status()).toBe(200);
  };
  const csrf = async () => ({"X-CSRF-TOKEN": (await (await request.get("/api/csrf")).json()).token});
  expect((await request.post("/api/login",{headers:await csrf(),data:testAccount("ogrenci2")})).status()).toBe(200);
  const url = "/api/portal/leaves";
  const send = async (data: object) => request.post(url,{headers:await csrf(),data});
  const first = async () => (await (await request.get(url+"?page=1")).json()).items[0];
  const date = (d:number) => new Date(Date.now()+d*86400000).toISOString().slice(0,10)+"T09:00";
  const body = {action:"Taslak",startAt:date(120),endAt:date(123),reason:"Süre deneyi"};
  try {
    await limit(2);
    expect((await (await send(body)).json()).code).toBe("leave_limit");
    await limit(3);
    expect((await send(body)).status()).toBe(200);
    const draft = await first();
    expect((await (await send({...body,action:"Gönder"})).json()).code).toBe("overlap");
    await limit(2);
    const submit = {action:"Gönder",id:draft.id,version:draft.version};
    expect((await (await send(submit)).json()).code).toBe("leave_limit");
    await limit(3);
    expect((await send(submit)).status()).toBe(200);
    const pending = await first();
    await limit(2);
    const decision = {id:pending.id,version:pending.version,status:"Onaylandı"};
    const rejected = await api.post("/api/decide",{headers,data:decision});
    expect((await rejected.json()).code).toBe("leave_limit");
    expect((await first()).status).toBe("Bekliyor");
    expect((await send({...submit,action:"Geri çek",version:pending.version})).status()).toBe(200);
  } finally { await limit(old.maxLeaveDays); }
});
