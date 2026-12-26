import { CalendarField } from "./CalendarField";
import { useEffect, useState } from "react";
import { api, date, Loading, Failure, Modal } from "./shared";

type Shift = {
  assignmentId:number|null; id:number; version:string; staffId:number; staffName:string; dutyId:number;
  dutyName:string; startAt:string; endAt:string; editable:boolean;
};
type Data = {items:Shift[]; duties:{id:number;name:string}[]};
const url="/building/shifts";

export function BlockShifts({revision,refresh,directory}:{directory:boolean; revision:number; refresh:()=>void}){
  const [state,set]=useState<{revision:number;data?:Data;error?:string}>();
  const [edit,select]=useState<{row?:Shift;cancel?:boolean}>();
  const [busy,wait]=useState(false);
  const [error,fail]=useState("");
  useEffect(()=>{
    const c=new AbortController();
    api<Data>(url,undefined,c.signal).then(data=>{
      if(!c.signal.aborted) set({revision,data});
    }).catch(e=>{if(!c.signal.aborted)set({revision,error:e.message});});
    return ()=>c.abort();
  },[revision]);
  if(state?.revision!==revision) return <Loading/>;
  if(!state.data) return <Failure error={state.error??"Liste alınamadı."} retry={refresh}/>;
  const {items,duties}=state.data;
  const assignments=items.filter(r=>r.assignmentId==null);
  const staff=new Map(assignments.map(r=>[r.staffId,r.staffName]));
  if(directory) return <section className="panel stack">
    <h2>Görevli personel · {staff.size}</h2>
    {!staff.size && <p>Bu binada güncel veya yaklaşan görevlendirme yok.</p>}
    {Array.from(staff,([id,name])=><article key={id}>
      <strong>{name}</strong>
      {assignments.filter(r=>r.staffId===id).map(r=><p key={r.id}>{r.dutyName} · {Date.parse(r.startAt+"+03:00")>Date.now()?"Planlandı":"Etkin"} · {date(r.startAt,true)} – {date(r.endAt,true)}</p>)}
    </article>)}
    <a className="btn" href="/bina/vardiya">Görevleri yönet</a>
  </section>;
  const row=edit?.row;
  function close(){if(!busy){select(undefined);fail("");}}
  async function save(form:FormData){
    if(busy)return;
    wait(true);
    fail("");
    try{
      await api(url,{
        ...(row?{id:row.id,version:row.version,reason:form.get("reason")}:{}),
        ...(edit?.cancel?{cancel:true}:{staffId:Number(form.get("staffId")),dutyId:Number(form.get("dutyId")),
          startAt:form.get("start"),endAt:form.get("end")})
      });
      select(undefined);
      refresh();
    }catch(e){fail((e as Error).message);}
    finally{wait(false);}
  }
  return <section className="panel stack">
    <h2>Güncel ve yaklaşan vardiyalar</h2>
    {staff.size ? <button className="btn primary" onClick={()=>select({})}>Vardiya ekle</button> :
      <p>Bu binaya atanmış personel yok. İlk görevlendirmeyi yurt müdürü yapar.</p>}
    {staff.size>0 && !items.some(r=>r.assignmentId) && <p>Planlanmış vardiya yok.</p>}
    {items.filter(r=>r.assignmentId).map(r=><div key={r.id} className="portal-line">
      <strong>{r.staffName} · {r.dutyName}</strong>
      <span>{date(r.startAt,true)} – {date(r.endAt,true)}</span>
      {r.editable ? <div className="toolbar">
        <button className="btn" onClick={()=>select({row:r})}>Düzenle</button>
        <button className="btn" onClick={()=>select({row:r,cancel:true})}>İptal et</button>
      </div> : <span>Başladı</span>}
    </div>)}
    {edit && <Modal title={edit.cancel?"Vardiyayı iptal et":row?"Vardiyayı düzenle":"Vardiya ekle"} close={close}>
      <form className="stack" onSubmit={e=>{e.preventDefault();void save(new FormData(e.currentTarget));}}>
        {edit.cancel && row ? <p>{row.staffName} · {row.dutyName} · {date(row.startAt,true)}</p> : <>
          <label className="field">Personel<select name="staffId" defaultValue={row?.staffId} required>
            {Array.from(staff,([id,name])=><option key={id} value={id}>{name}</option>)}
          </select></label>
          <label className="field">Görev<select name="dutyId" defaultValue={row?.dutyId} required>
            {duties.map(d=><option key={d.id} value={d.id}>{d.name}</option>)}
          </select></label>
          <CalendarField label="Başlangıç" kind="time" name="start" initial={row?.startAt.slice(0,16)}/>
          <CalendarField label="Bitiş" kind="time" name="end" initial={row?.endAt.slice(0,16)}/>
        </>}
        {row && <label className="field">Gerekçe<input name="reason" maxLength={240} required/></label>}
        {error && <p role="alert">{error}</p>}
        <div className="toolbar">
          <button type="button" className="btn" disabled={busy} onClick={close}>Vazgeç</button>
          <button className="btn primary" disabled={busy}>{edit.cancel?"İptali onayla":"Kaydet"}</button>
        </div>
      </form>
    </Modal>}
  </section>;
}
