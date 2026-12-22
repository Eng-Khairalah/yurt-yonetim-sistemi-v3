// YYS:regression
import {test,expect,type APIRequestContext} from "@playwright/test";
import {testAccount} from "./util";
import {departureFixture} from "./departure-fixture";

async function auth(ctx:APIRequestContext,user:string) {
  const csrf=async()=>({"X-CSRF-TOKEN":(await (await ctx.get("/api/csrf")).json()).token});
  expect((await ctx.post("/api/login",{headers:await csrf(),data:testAccount(user)})).status()).toBe(200);
  return csrf();
}

test("H02 · yerel ayrılış mali bilgi taşımaz ve yurt müdürü borcu korur",async({request,playwright,baseURL})=>{
 const local=await playwright.request.newContext({baseURL});
 const outside=await playwright.request.newContext({baseURL});
 try {
  const headers=await auth(request,"admin");
  const manager=await auth(local,"bina-a");
  await auth(outside,"bina-b");
  const number=await departureFixture(request);
  const list=await local.post("/api/building/residents",{headers:manager,data:{q:number}});
  const {placementId}=(await list.json()).items[0];
  const path="/api/building/departure/"+placementId;
  expect((await outside.get(path)).status()).toBe(403);
  const preview=await local.get(path);
  expect(preview.status()).toBe(200);
  const facts=await preview.json();
  expect(Object.keys(facts).sort()).toEqual(["hasInternet","label","leaveCount","name","needsReview","pendingMove","preview"]);
  expect(facts.hasInternet).toBe(false);
  expect(facts.pendingMove).toBe(false);
  expect(facts.needsReview).toBe(true);
  const send=()=>local.post("/api/building/departure",{headers:manager,data:{placementId,reason:"Sınama ayrılışı",preview:facts.preview,confirmDebt:true}});
  const sent=await send();
  expect(sent.status()).toBe(200);
  expect((await sent.json()).pending).toBe(true);
  expect((await send()).status()).toBe(409);
  expect((await local.get("/api/departures?page=1")).status()).toBe(403);
  const pending=async()=> (await (await request.get("/api/departures?page=1")).json()).find((r:{placementId:number})=>r.placementId===placementId);
  const item=await pending();
  const snapshot=await (await request.get("/api/check-out/"+item.stayId+"/preview")).json();
  expect(snapshot.stayBalance).toBeGreaterThan(0);
  const done=await request.post("/api/check-out",{headers,data:{stayId:item.stayId,confirmDebt:true,preview:snapshot.preview}});
  expect(done.status()).toBe(200);
  expect(await pending()).toBeUndefined();
  const profile=await (await request.get("/api/students/"+item.studentId)).json();
  expect(profile.student.stayId).toBeNull();
  expect(profile.student.balance).toBe(snapshot.balance);
 } finally { await local.dispose();await outside.dispose(); }
});
