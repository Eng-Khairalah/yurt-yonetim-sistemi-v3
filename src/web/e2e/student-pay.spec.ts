// YYS:regression
import {test,expect,type APIRequestContext} from "@playwright/test";
import {randomUUID} from "node:crypto";
import {testAccount} from "./util";

async function auth(ctx:APIRequestContext,user:string){
 const csrf=async()=>({"X-CSRF-TOKEN":(await (await ctx.get("/api/csrf")).json()).token});
 expect((await ctx.post("/api/login",{headers:await csrf(),data:testAccount(user)})).status()).toBe(200);
 return csrf();
}
test("PAY1 · 300 TL tek makbuz, öğrenci ve yönetim aynı bakiye",async({request,playwright,baseURL})=>{
 const other=await playwright.request.newContext({baseURL});
 const admin=await playwright.request.newContext({baseURL});
 try{
 const headers=await auth(request,"ogrenci");
 const h=await auth(other,"ogrenci2");
 await auth(admin,"admin");
 const ledger=async()=> (await (await request.get("/api/student/ledger?page=1")).json());
 const initial=await ledger();
 const bill=initial.charges.find((r:{balance:number})=>r.balance===1000);
 expect(bill).toBeTruthy();
 const data={chargeId:bill.chargeId,amount:300,requestKey:randomUUID()};
 const prepare="/api/student/payment-intents";
 const pay="/api/student/payments";
 expect((await other.post(prepare,{headers:h,data})).status()).toBe(403);
 for(const amount of [0,-1,1001])
  expect([400,409]).toContain((await request.post(prepare,{headers,data:{...data,amount}})).status());
 expect((await request.post(prepare,{headers,data})).status()).toBe(200);
 const results=await Promise.all([request.post(pay,{headers,data}),request.post(pay,{headers,data})]);
 expect(results.map(r=>r.status())).toEqual([200,200]);
 const receipt=(await results[0].json()).id;
 expect((await results[1].json()).id).toBe(receipt);
 expect((await request.post(pay,{headers,data:{...data,amount:301}})).status()).toBe(409);
 expect((await other.get(prepare+"/"+data.requestKey)).status()).toBe(403);
 expect((await (await request.get(prepare+"/current")).json()).paymentId).toBe(receipt);
 expect((await request.post(prepare+"/"+data.requestKey+"/acknowledge",{headers,data:{}})).status()).toBe(200);
 const final=await ledger();
 const overall=await (await admin.get("/api/data")).json();
 for(const result of [final,overall]){
   expect(result.charges.find((r:{chargeId:number})=>r.chargeId===bill.chargeId).balance).toBe(700);
   const receipts=(result.receipts??result.payments).filter((r:{chargeId:number})=>r.chargeId===bill.chargeId);
   expect(receipts).toHaveLength(1);
   expect(receipts[0]).toMatchObject({id:receipt,paymentMode:"Demo",amount:300});
 }
 }finally{await other.dispose();await admin.dispose()}
});
