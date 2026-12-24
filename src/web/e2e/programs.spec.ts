// YYS:regression
import {test,expect,type APIRequestContext} from "@playwright/test";
import {testAccount} from "./util";
async function auth(ctx:APIRequestContext,name:string){
 const csrf=async()=>({"X-CSRF-TOKEN":(await (await ctx.get("/api/csrf")).json()).token});
 expect((await ctx.post("/api/login",{headers:await csrf(),data:testAccount(name)})).status()).toBe(200);
 return csrf();
}
test("EVT1 · yayın, afiş, kapsam, son kontenjan, geri çekme ve iptal",async({request,playwright,baseURL})=>{
 const a=await playwright.request.newContext({baseURL});
 const b=await playwright.request.newContext({baseURL});
 const m=await playwright.request.newContext({baseURL});
 try{
 const headers=await auth(request,"admin"),ah=await auth(a,"ogrenci"),bh=await auth(b,"ogrenci2"),mh=await auth(m,"admin");
 const path="/api/programs";
 const edit=(data:object)=>request.post(path,{headers,data});
 const list=async(ctx:APIRequestContext,id:number,mine=false)=>(await ctx.get(path+"?page=1&id="+id+"&mine="+mine)).json();
 const day=(n:number)=>new Date(Date.now()+n*86400000).toISOString().slice(0,10)+"T10:00";
 const png="iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=";
 const draft={action:"Kaydet",name:"Çizim "+Date.now(),organizer:"Sanat kulübü",description:"Atölye",location:"Salon",capacity:1,blocks:[],opensAt:day(-2),closesAt:day(2),startsAt:day(3),png,altText:"Örnek afiş"};
 expect((await edit({...draft,png:"AA=="})).status()).toBe(400);
 const saved=await edit(draft);
 expect(saved.status()).toBe(200);
 const {id}=await saved.json();
 const publish=async(id:number,action="Yayınla")=>{
  const {version}=(await list(request,id)).items[0];
  expect((await edit({id,version,action})).status()).toBe(200);
 };
 const poster=(id:number)=>a.get(path+"/"+id+"/poster");
 expect((await poster(id)).status()).toBe(404);
 await publish(id);
 expect((await (await poster(id)).body()).toString("base64")).toBe(png);
 const apply=(ctx:APIRequestContext,h:typeof headers,programId:number)=>ctx.post(path+"/apply",{headers:h,data:{programId,action:"Başvur"}});
 expect((await apply(a,ah,id)).status()).toBe(200);
 expect((await apply(a,ah,id)).status()).toBe(409);
 expect((await apply(b,bh,id)).status()).toBe(200);
 const first=(await list(a,id)).applications;
 expect(first).toHaveLength(1);
 const rows=(await list(request,id)).applications;
 expect(rows).toHaveLength(2);
 const decide=(ctx:APIRequestContext,h:typeof headers,row:{id:number;version:string},action="Onaylandı")=>ctx.post(path+"/apply",{headers:h,data:{id:row.id,version:row.version,programId:id,action,reason:"Sınama"}});
 const pair=await Promise.all([decide(request,headers,rows[0]),decide(m,mh,rows[1])]);
 expect(pair.map(r=>r.status()).sort()).toEqual([200,409]);
 const full=await list(request,id);
 expect(full.items[0].available).toBe(0);
 const winner=full.applications.find((r:{status:string})=>r.status==="Onaylandı");
 const isA=winner.id===first[0].id;
 expect((await decide(isA?a:b,isA?ah:bh,winner,"Geri çekildi")).status()).toBe(200);
 expect((await list(request,id)).items[0].available).toBe(1);
 await publish(id,"İptal");
 expect((await list(a,id)).items).toHaveLength(0);
 expect((await list(isA?b:a,id,true)).applications[0].status).toBe("İptal");
 const blocks=(await (await request.get("/api/dashboard")).json()).blocks;
 const outside=blocks.find((r:{code:string})=>r.code==="F").id;
 const hidden=(await (await edit({...draft,blocks:[outside]})).json()).id;
 await publish(hidden);
 expect((await list(a,hidden)).items).toHaveLength(0);
 expect((await poster(hidden)).status()).toBe(404);
 expect((await apply(a,ah,hidden)).status()).toBe(403);
 const past=(await (await edit({...draft,closesAt:day(-1)})).json()).id;
 await publish(past);
 expect((await apply(a,ah,past)).status()).toBe(409);
 }finally{await a.dispose();await b.dispose();await m.dispose()}
});
