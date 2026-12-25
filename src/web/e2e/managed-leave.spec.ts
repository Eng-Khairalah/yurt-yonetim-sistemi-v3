// YYS:regression
import {test,expect,type APIRequestContext} from "@playwright/test";
import {testAccount} from "./util";

async function sign(ctx:APIRequestContext,user:string) {
  const csrf=async()=>({"X-CSRF-TOKEN":(await (await ctx.get("/api/csrf")).json()).token});
  expect((await ctx.post("/api/login",{headers:await csrf(),data:testAccount(user)})).status()).toBe(200);
  const headers=await csrf();
  return (path:string,data:object)=>ctx.post("/api/"+path,{headers,data});
}

test("Müdür izin taslağı, düzenleme, doğrudan gönderim ve kapsam",async({request,playwright,baseURL})=>{
  const other=await playwright.request.newContext({baseURL});
  const admin=await playwright.request.newContext({baseURL});
  try {
    const local=await sign(request,"bina-a");
    const foreign=await sign(other,"bina-b");
    const global=await sign(admin,"admin");
    const row=(await (await local("building/residents",{q:"",page:1})).json()).items[0];
    const placementId=row.placementId;
    const url="managed-leaves";
    const list=async()=> (await request.get("/api/building/drafts?placementId="+placementId)).json();
    const date=new Date(Date.now()+86400000*(400+Math.floor(Math.random()*300))).toISOString().slice(0,10);
    const data={placementId,startAt:date+"T09:00",endAt:date+"T10:00",reason:"Gezi",action:"Taslak"};
    expect((await foreign(url,data)).status()).toBe(403);
    expect((await other.get("/api/building/drafts?placementId="+placementId)).status()).toBe(403);
    const created=await local(url,data);
    expect(created.status()).toBe(200);
    const {id}=await created.json();
    const draft=async()=> (await list()).find((r:{id:number})=>r.id===id);
    const old={...data,id,version:(await draft()).version,reason:"Düzenleme"};
    expect((await local(url,old)).status()).toBe(200);
    expect((await draft()).reason).toBe(old.reason);
    expect((await local(url,old)).status()).toBe(409);
    const send={...old,version:(await draft()).version,action:"Gönder"};
    expect((await local(url,send)).status()).toBe(200);
    expect((await local(url,send)).status()).toBe(409);
    expect(await draft()).toBeUndefined();
    const student=(await (await global("students/search",{q:row.number})).json()).items.find((s:{number:string})=>s.number===row.number);
    const direct={action:"Gönder",stayId:student.stayId,startAt:date+"T11:00",endAt:date+"T12:00",reason:"Doğrudan"};
    const result=await global(url,direct);
    expect(result.status()).toBe(200);
    const second=(await result.json()).id;
    expect((await global(url,direct)).status()).toBe(409);
    const profile=await (await admin.get("/api/students/"+student.id)).json();
    for(const key of [id,second]) expect(profile.leaves).toContainEqual(expect.objectContaining({id:key,status:"Bekliyor"}));
    const cancel=await local(url,{...data,startAt:date+"T14:00",endAt:date+"T15:00"});
    const third=(await cancel.json()).id;
    const current=(await list()).find((r:{id:number})=>r.id===third);
    expect((await local(url,{placementId,id:third,version:current.version,action:"İptal"})).status()).toBe(200);
  } finally {await other.dispose();await admin.dispose();}
});
