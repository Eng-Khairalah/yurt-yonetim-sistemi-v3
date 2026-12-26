import {downloadReport} from "./reportCsv";
import {paymentDate} from "./Receipt";
import { useEffect, useState } from "react";
import { api, date, money, Loading, Failure } from "./shared";

type Resident = { number: string; studentName: string; label: string; total: number };
type Bill = Resident & { balance:number; chargeId: number; feeType: string; period: string; dueDate: string; amount: number };
type Receipt = { id: number; chargeId: number; amount: number; paidAt: string; reversed: boolean };
type Duty = { staffName: string; dutyName: string; startAt: string; endAt: string; total: number };
type Entry = Resident & { placementId: number; direction: string | null; eventAt: string | null };
type Data =
  | { kind: "Mali"; items: Bill[]; details: Receipt[] }
  | { kind: "Geçiş"; items: Entry[] }
  | { kind: "Rapor"; items: Resident[]; summary: {capacity:number;maintenance:number;occupied:number;available:number}; details: Duty[] };

function GateRow({ row, refresh }: {row:Entry; refresh:()=>void}) {
  const [busy, wait] = useState(false);
  const [error, fail] = useState("");
  const direction = row.direction === "Çıkış" ? "Giriş" : "Çıkış";
  async function record() {
    if (busy) return;
    wait(true);
    fail("");
    try {
      await api("/building/gate",{placementId:row.placementId,direction});
      refresh();
    } catch (e) { fail((e as Error).message); }
    finally { wait(false); }
  }
  return <article className="stack">
    <div className="portal-line">
      <strong>{row.studentName} · {row.number}</strong>
      <span>{row.label}</span>
      <span>{row.eventAt ? row.direction + " · " + date(row.eventAt,true) : "Geçiş kaydı yok"}</span>
      <button className="btn" disabled={busy} onClick={record}>{direction} kaydet</button>
    </div>
    {error && <p role="alert">{error}</p>}
  </article>;
}
export function BlockOperations({capability, revision, refresh}:{
  capability:string; revision:number; refresh:()=>void;
}) {
  const [page, go] = useState(1);
  const [state, set] = useState<{key:string; data?:Data; error?:string}>();
  const [q,filter]=useState("");
  const url="/building/operations?"+new URLSearchParams({capability,page:String(page),q});
  const key=url+"/"+revision;
  useEffect(()=>{
    const c=new AbortController();
    api<Data>(url,undefined,c.signal).then(result=>{
      if(!c.signal.aborted) set({key,data:{...result,kind:capability} as Data});
    }).catch(e=>{if(!c.signal.aborted) set({key,error:e.message});});
    return ()=>c.abort();
  },[url,key,capability]);
  const current=state?.key===key?state:undefined;
  if(current?.error) return <Failure error={current.error} retry={refresh}/>;
  const data=current?.data;
  if(!data) return <Loading/>;
  const total=Math.max(data.items[0]?.total??0,data.kind==="Rapor"? data.details[0]?.total??0:0);
  return <section className="panel stack">
    <form className="toolbar" onSubmit={e=>{
      e.preventDefault();go(1);filter(String(new FormData(e.currentTarget).get("q")).trim());
    }}>
      <label className="field">Öğrenci veya yatak<input type="search" name="q" maxLength={100} defaultValue={q}/></label>
      <button className="btn">Ara</button>
      {q && <button type="button" className="btn" onClick={()=>{go(1);filter("");}}>Temizle</button>}
    </form>
    {data.kind==="Rapor" && <>
      <button className="btn" onClick={()=>downloadReport("Bina raporu "+page,["Tür","Ad","Numara veya görev","Yer veya başlangıç","Bitiş"],[
        ...data.items.map(r=>["Öğrenci",r.studentName,r.number,r.label,""]),
        ...data.details.map(d=>["Personel",d.staffName,d.dutyName,date(d.startAt,true),date(d.endAt,true)])
      ])}>Bu sayfayı CSV indir</button>
      <h2>Doluluk</h2>
      <p>Kapasite {data.summary.capacity} · Dolu {data.summary.occupied} · Boş {data.summary.available} · Bakımda {data.summary.maintenance}</p>
      <h2>Öğrenciler</h2>
      {data.items.map(r=><div key={r.number} className="portal-line"><strong>{r.studentName} · {r.number}</strong>{r.label}</div>)}
      <h2>Personel ve görevler</h2>
      {!data.details.length && <p>Bu sayfada görev yok.</p>}
      {data.details.map(d=><div className="portal-line" key={d.staffName+d.startAt+d.dutyName}>
        <strong>{d.staffName} · {d.dutyName}</strong>{date(d.startAt,true)} – {date(d.endAt,true)}
      </div>)}
    </>}
    {data.kind==="Geçiş" && data.items.map(row=><GateRow key={row.placementId} row={row} refresh={refresh}/>)}
    {data.kind==="Mali" && data.items.map(b=><article key={b.chargeId} className="stack">
      <strong>{b.studentName} · {b.number} · {b.label}</strong>
      <div className="portal-line"><span>{b.feeType} · {date(b.period)}</span><span>Vade {date(b.dueDate)}</span><strong>{money(b.amount)}</strong></div>
      <strong>Kalan · {money(b.balance)}</strong>
      {data.details.filter(r=>r.chargeId===b.chargeId).map(r=><p key={r.id}>
        Makbuz #{r.id} · {paymentDate(r.paidAt)} · {money(r.amount)} {r.reversed && "· İptal edildi"}
      </p>)}
    </article>)}
    {!data.items.length && data.kind!=="Rapor" && <p>Bu sayfada kayıt yok.</p>}
    {(page>1 || total>20) && <nav className="toolbar" aria-label="Kayıt sayfaları">
      <button className="btn" disabled={page===1} onClick={()=>go(page-1)}>Önceki</button>
      Sayfa {page}
      <button className="btn" disabled={page*20>=total} onClick={()=>go(page+1)}>Sonraki</button>
    </nav>}
  </section>;
}
