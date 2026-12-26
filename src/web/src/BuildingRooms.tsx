import { CapacityEditor } from "./CapacityEditor";
import { useEffect, useState } from "react";
import { useSearchParams } from "react-router-dom";
import { api, Failure, Loading, Status } from "./shared";
import { StudentLink } from "./Admissions";

type Room = { version:string; id:number; number:string; enabled:boolean; total:number; blockName:string;
  capacity:number; occupied:number; available:number; maintenance:number };
type Bed = { bedId:number; roomId:number; label:string; state:string; version:string;
  bedCode:string; studentName?:string; placementId?:number };
type Result = { rooms:Room[]; beds:Bed[] };

export function BuildingRooms({revision,refresh}:{revision:number;refresh:()=>void}) {
  const [params,setParams]=useSearchParams();
  const id=Number(params.get("oda")), bedId=Number(params.get("yatak"));
  const page=Math.max(1,Number(params.get("sayfa"))||1);
  const q=params.get("ara")??"";
  function go(room?:number,bed?:number,next=page,query=q){
    const p=new URLSearchParams();
    if(query)p.set("ara",query);
    if(next>1)p.set("sayfa",String(next));
    if(room)p.set("oda",String(room));
    if(bed)p.set("yatak",String(bed));
    setParams(p);
  }
  const url="/building/rooms?"+(id?"page=1&roomId="+id:"summary=true&page="+page+"&q="+encodeURIComponent(q));
  const key=url+"/"+revision;
  const [result,set]=useState<{key:string;data?:Result;error?:string}>();
  useEffect(()=>{
    const c=new AbortController();
    api<Result>(url,undefined,c.signal)
      .then(data=>{if(!c.signal.aborted)set({key,data});})
      .catch(e=>{if(!c.signal.aborted)set({key,error:e.message});});
    return ()=>c.abort();
  },[url,key]);
  const current=result?.key===key?result:undefined;
  const data=current?.data;
  const total=data?.rooms[0]?.total??0;
  return <section className="panel stack">
    {id ? <div className="toolbar">
      <button className="btn" onClick={()=>go()}>Tüm odalar</button>
      {!!bedId && <button className="btn" onClick={()=>go(id)}>Odaya dön</button>}
    </div> : <form className="toolbar" onSubmit={e=>{e.preventDefault();go(undefined,undefined,1,String(new FormData(e.currentTarget).get("number")).trim());}}>
      <label className="field">Oda numarası<input key={q} name="number" maxLength={50} defaultValue={q}/></label>
      <button className="btn">Ara</button>
    </form>}
    {current?.error ? <Failure error={current.error} retry={refresh}/> : !data ? <Loading/> :
      !data.rooms.length ? <p>Oda bulunamadı.</p> : data.rooms.map(room=>{
        const beds=data.beds.filter(b=>!bedId || b.bedId===bedId);
        return <article className="stack" key={room.id}>
          <h3>{!id ? <button className="link" onClick={()=>go(room.id)}>Oda {room.number}</button> : "Oda "+room.number} · {room.blockName}</h3>
          <p>Kapasite {room.capacity} · Dolu {room.occupied} · Boş {room.available} · Bakımda {room.maintenance}</p>
          {!room.enabled && <span>Oda kapalı</span>}
          {!!id && !bedId && room.enabled && <div className="toolbar">
            <CapacityEditor room={room} beds={data.beds} refresh={refresh} addOne/>
            <CapacityEditor room={room} beds={data.beds} refresh={refresh}/>
          </div>}
          {!!id && !beds.length && <p>Yatak bulunamadı.</p>}
          {beds.map(b=><div className="portal-line" key={b.bedId}>
            {bedId ? <strong>Yatak {b.bedCode} · {b.label}</strong> :
              <button className="link bed-detail" onClick={()=>go(room.id,b.bedId)}>{b.label} · Yatak Detayları</button>}
            <Status value={b.state}/>
            {b.placementId && b.studentName && <StudentLink name={b.studentName} placementId={b.placementId}/>}
            {!!bedId && room.enabled && ["Boş","Bakımda"].includes(b.state) &&
              <CapacityEditor room={room} beds={data.beds} refresh={refresh} slot={b}/>}
          </div>)}
        </article>;
      })}
    {!id && (total>10 || page>1) && <nav aria-label="Oda sayfaları">
      <button className="btn" disabled={page===1} onClick={()=>go(undefined,undefined,page-1)}>Önceki</button> {page}{" "}
      <button className="btn" disabled={page*10>=total} onClick={()=>go(undefined,undefined,page+1)}>Sonraki</button>
    </nav>}
  </section>;
}
