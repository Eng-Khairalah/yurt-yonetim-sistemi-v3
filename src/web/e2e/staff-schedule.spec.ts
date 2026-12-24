// YYS:regression
import {test,expect} from "@playwright/test";
import {login} from "./util";
test("Vardiya değiştirme ve iptal yarışı tek işlemle sonuçlanır",async({page})=>{
 await login(page);
 const ctx=page.request;
 const headers={"X-CSRF-TOKEN":(await (await ctx.get("/api/csrf")).json()).token};
 const post=(path:string,data:object)=>ctx.post("/api/"+path,{headers,data});
 const code="V"+Date.now();
 const {id:staffId}=await (await post("staff",{code,name:code})).json();
 const {blocks,duties}=await (await ctx.get("/api/data")).json();
 const blockId=blocks[0].id;
 const data={staffId,dutyId:duties[0].id,blockId,startAt:"2098-05-01T08:00",endAt:"2098-05-01T11:00"};
 const list=async(id:number,filter="")=>(await (await post("operations/assignments/search",{blockId:id,q:code,filter})).json()).items;
 expect((await post("assignments",data)).status()).toBe(200);
 expect(await list(blocks[1].id)).toHaveLength(0);
 const [{id,version}]=await list(blockId,"next");
 const cancel={id,version,cancel:true,reason:"İptal"};
 expect((await post("assignments",{...cancel,reason:" "})).status()).toBe(400);
 const results=await Promise.all([post("assignments",cancel),post("assignments",{...data,id,version,reason:"Uzadı",endAt:"2098-05-01T12:00"})]);
 expect(results.map(r=>r.status()).sort()).toEqual([200,409]);
 expect(await list(blockId,"cancelled")).toHaveLength(1);
 const next=await list(blockId,"next");
 expect(next).toHaveLength(results[0].ok()?0:1);
 if(next.length)expect(next[0].previousId).toBe(id);
});
