// YYS:regression
import {expect,test} from "@playwright/test";
import {connect,csrf} from "./block-util";

test("REV-030 · aynı hedefe iki talep ve tek merkez kararı",async({page,request,playwright,baseURL})=>{
  await connect(request,"admin");
  const headers=await csrf(request);
  const api=page.request;
  await connect(api,"bina-a");
  const local=await csrf(api);
  const other=await playwright.request.newContext({baseURL});
  try{
    await connect(other,"bina-b");
    type Bed={bedId:number;blockCode:string;placementId:number;studentNumber:string;state:string};
    const beds=async():Promise<Bed[]>=> (await request.get("/api/beds")).json();
    const rows=await beds();
    const sources=rows.filter(b=>b.blockCode==="A" && ["1042","1043"].includes(b.studentNumber));
    expect(sources).toHaveLength(2);
    const target=rows.find(b=>b.blockCode==="B" && b.state==="Boş")!;
    const path="/api/moves";
    const source=sources[0].placementId;
    expect((await other.get(path+"?page=1&source="+source)).status()).toBe(403);
    const data={action:"Gönder",bedId:target.bedId,placementId:source,reason:"Bina değişikliği"};
    expect((await other.post(path,{headers:await csrf(other),data})).status()).toBe(403);
    const ids=await Promise.all(sources.map(async s=>{
      const result=await api.post(path,{headers:local,data:{...data,placementId:s.placementId}});
      expect(result.status()).toBe(200);
      return (await result.json()).id;
    }));
    const pending=await (await api.get(path+"?page=1")).json();
    const decisions=ids.map(id=>{
      const row=pending.items.find((i:{id:number})=>i.id===id);
      expect(row.canDecide).toBe(false);
      return {id,version:row.version,reason:"Merkez kararı",action:"Onaylandı"};
    });
    expect((await api.post(path,{headers:local,data:decisions[0]})).status()).toBe(403);
    const results=await Promise.all(decisions.map(data=>request.post(path,{headers,data})));
    const codes=results.map(r=>r.status());
    expect([...codes].sort()).toEqual([200,409]);
    const i=codes.indexOf(200);
    const after=await beds();
    const dest=after.find(b=>b.bedId===target.bedId)!;
    expect(dest.studentNumber).toBe(sources[i].studentNumber);
    expect(after.filter(b=>b.studentNumber===dest.studentNumber)).toHaveLength(1);
    expect(after.find(b=>b.bedId===sources[1-i].bedId)?.placementId).toBe(sources[1-i].placementId);
    expect((await request.post(path,{headers,data:{...decisions[1-i],action:"Reddedildi",reason:"Yatak doldu"}})).status()).toBe(200);
    expect((await request.post("/api/transfer",{headers,data:{placementId:dest.placementId,bedId:sources[i].bedId}})).status()).toBe(200);
  }finally{await other.dispose();}
});
