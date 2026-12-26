// YYS:regression
import { expect, test, type APIRequestContext } from "@playwright/test";
import { testAccount } from "./util";

test("AUTH3 · Aynı binada iki yetkili müdürün eşzamanlı izin kararı", async ({ request, playwright, baseURL }) => {
  const contexts:APIRequestContext[]=[];
  async function login(ctx:APIRequestContext, account:{username:string;password:string}) {
    const headers=async()=>({"X-CSRF-TOKEN":(await (await ctx.get("/api/csrf")).json()).token});
    expect((await ctx.post("/api/login",{headers:await headers(),data:account})).status()).toBe(200);
    const h=await headers();
    return (path:string,data:object)=>ctx.post("/api/"+path,{headers:h,data});
  }
  async function open(account:{username:string;password:string}) {
    const ctx=await playwright.request.newContext({baseURL});
    contexts.push(ctx);
    return {ctx,post:await login(ctx,account)};
  }
  const admin=await login(request,testAccount("admin"));
  const path="portal/leaves";
  const tag=String(Date.now());
  try {
    const student=await open(testAccount("ogrenci"));
    const profile=await (await admin("students/search",{q:"1042",pageSize:10})).json();
    const blockId=profile.items.find((s:{number:string})=>s.number==="1042")?.blockId;
    expect(blockId).toBeGreaterThan(0);
    const managers=[];
    for(const i of [1,2]){
      const username="izin"+tag+i;
      const staff=await admin("staff",{code:"I"+tag+i,name:"İzin Yetkilisi "+i});
      expect(staff.status()).toBe(200);
      const created=await admin("accounts/manage",{action:"Yeni",role:"Bina Müdürü",username,blockId,staffId:(await staff.json()).id});
      expect(created.status()).toBe(200);
      const {id,initial}=await created.json();
      const account={username,password:initial};
      const old=await open(account);
      expect((await old.ctx.get("/api/"+path+"?page=1")).status()).toBe(200);
      const {items}=await (await admin("accounts/search",{kind:"hesap",q:username})).json();
      expect(items).toHaveLength(1);
      const granted=await admin("accounts/manage",{action:"Yetki",id,version:items[0].version,canDecideLeave:true,canDecideMove:false});
      expect(granted.status()).toBe(200);
      expect((await old.ctx.get("/api/session")).status()).toBe(401);
      managers.push(await open(account));
    }
    const date=new Date(Date.now()+105*86400000).toISOString().slice(0,10);
    const sent=await student.post(path,{action:"Gönder",startAt:date+"T09:00",endAt:date+"T14:00",reason:"Kütüphane "+tag});
    expect(sent.status()).toBe(200);
    const {id}=await sent.json();
    const current=async()=> (await (await student.ctx.get("/api/"+path+"?page=1")).json()).items.find((r:{id:number})=>r.id===id);
    const pending=await current();
    expect(pending.status).toBe("Bekliyor");
    const actions=["Onaylandı","Reddedildi"];
    const results=await Promise.all(managers.map((m,i)=>m.post(path,{id,version:pending.version,action:actions[i],rejectionReason:i?"Belge eksik":undefined})));
    const status=results.map(r=>r.status());
    expect([...status].sort()).toEqual([200,409]);
    const winner=actions[status.indexOf(200)];
    expect((await current()).status).toBe(winner);
    const {items}=await (await student.ctx.get("/api/notifications?page=1")).json();
    const messages=items.filter((n:{message:string})=>n.message.startsWith("İzin talebi #"+id+" · ") && actions.some(a=>n.message.endsWith(a)));
    expect(messages).toHaveLength(1);
    expect(messages[0].message).toContain(winner);
    console.log("AUTH3",id,winner);
  } finally {await Promise.all(contexts.map(c=>c.dispose()))}
});
