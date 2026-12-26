import { useState, useEffect } from "react";
import { api, date, Modal, Failure, Loading, Empty, useApp } from "./shared";

type Candidate = {
  id: number;
  name: string;
  number: string;
  version: string;
  total: number;
};
type Options = { items: Candidate[]; beds: { bedId: number; label: string }[] };
const path = "/building/admissions";

type LocalStudent = {name:string;number:string;phone:string|null;birthDate:string;blockName:string;status:string;label:string|null;since:string};
export function StudentLink({name, placementId, admissionId}:{name:string;placementId?:number;admissionId?:number}) {
  const [show, open]=useState(false);
  const [row, set]=useState<LocalStudent>();
  const [error, fail]=useState("");
  useEffect(()=>{
    if(!show) return;
    const controller=new AbortController();
    api<LocalStudent>(path+"/student?"+(placementId?"placementId="+placementId:"admissionId="+admissionId),undefined,controller.signal)
      .then(s=>{if(!controller.signal.aborted)set(s);})
      .catch(e=>{if(!controller.signal.aborted)fail(e.message);});
    return ()=>controller.abort();
  },[show,placementId,admissionId]);
  return <>
    <button className="link" onClick={()=>{set(undefined);fail("");open(true);}}>{name}</button>
    {show && <Modal title="Öğrenci Bilgileri" close={()=>open(false)}>
      {error ? <p role="alert">{error}</p> : !row ? <Loading/> :
      <dl className="stack">{[["Ad Soyad",row.name],["Öğrenci Numarası",row.number],["Telefon",row.phone??"Kayıtlı değil"],
        ["Doğum tarihi",date(row.birthDate)],["Bina",row.blockName],["Durum",row.status],["Oda / Yatak",row.label??"Henüz atanmadı"],
        [row.label?"Yerleşim başlangıcı":"Yönlendirme",date(row.since,true)]].map(([k,v])=><div key={k}><dt>{k}</dt><dd>{v}</dd></div>)}</dl>}
    </Modal>}
  </>;
}

export function AssignAdmission({
  id,
  version,
}: {
  id: number;
  version: string;
}) {
  const { data, refresh, toast } = useApp();
  const [visible, open] = useState(false);
  const [busy, wait] = useState(false);
  const [error, fail] = useState("");
  return (
    <>
      <button
        className="btn"
        onClick={() => {
          fail("");
          open(true);
        }}
      >
        Binaya yönlendir
      </button>
      {visible && (
        <Modal
          title="Binaya yönlendir"
          close={() => {
            if (!busy) open(false);
          }}
        >
          <form
            className="stack"
            onSubmit={async (e) => {
              e.preventDefault();
              if (busy) return;
              const blockId = Number(
                new FormData(e.currentTarget).get("blockId"),
              );
              wait(true);
              fail("");
              try {
                await api("/admissions", { id, version, blockId });
                open(false);
                toast("Öğrenci bina kabul listesine yönlendirildi.");
                refresh();
              } catch (e) {
                fail((e as Error).message);
              } finally {
                wait(false);
              }
            }}
          >
            <p>
              Önceki kabul yönlendirmesi varsa yenisi onun yerini alır. Yatak
              ayrılmaz.
            </p>
            <label className="field">
              Kabul binası
              <select name="blockId" required defaultValue="">
                <option value="">Bina seçin</option>
                {data.blocks.map((b) => (
                  <option key={b.id} value={b.id}>
                    {b.code} · {b.name}
                  </option>
                ))}
              </select>
            </label>
            {error && <p role="alert">{error}</p>}
            <div className="modal-foot">
              <button
                className="btn"
                type="button"
                disabled={busy}
                onClick={() => open(false)}
              >
                Vazgeç
              </button>
              <button className="btn primary" disabled={busy}>
                Yönlendir
              </button>
            </div>
          </form>
        </Modal>
      )}
    </>
  );
}

export function Admissions({
  revision,
  refresh,
}: {
  revision: number;
  refresh: () => void;
}) {
  const [page, go] = useState(1);
  const [result, set] = useState<{
    key: string;
    data?: Options;
    error?: string;
  }>();
  const [rejecting, reject] = useState(false);
  const [target, open] = useState<Candidate>();
  const [busy, wait] = useState(false);
  const [notice, tell] = useState("");
  const [problem, fail] = useState("");
  const key = page + "/" + revision;
  useEffect(() => {
    const c = new AbortController();
    api<Options>(path + "?page=" + page, undefined, c.signal)
      .then((data) => {
        if (c.signal.aborted) return;
        if (!data.items.length && page > 1) go(page - 1);
        else set({ key, data });
      })
      .catch((e) => {
        if (!c.signal.aborted) set({ key, error: e.message });
      });
    return () => c.abort();
  }, [page, key]);
  const current = result?.key === key ? result : undefined;
  const data = current?.data;
  const candidate = data?.items.find(
    (row) => row.id === target?.id && row.version === target.version,
  );
  return (
    <section className="panel stack">
      <h2>Kabul bekleyen öğrenciler · {data?.items[0]?.total ?? 0}</h2>
      {notice && <p role="status">{notice}</p>}
      {current?.error ? (
        <Failure error={current.error} retry={refresh} />
      ) : !data ? (
        <Loading />
      ) : !data.items.length ? (
        <Empty text="Bekleyen Öğrenci Kabul Talebi Yok." />
      ) : (
        <>
          {data.items.map((item) => (
            <article key={item.id} className="portal-line">
              <StudentLink name={item.name} admissionId={item.id}/>
              <span>{item.number}</span>
              <button
                className="btn"
                onClick={() => {
                  fail("");
                  tell("");
                  reject(false);
                  open(item);
                }}
              >
                Yatak seç
              </button>
              <button className="btn" onClick={()=>{reject(true);fail("");tell("");open(item);}}>Reddet</button>
            </article>
          ))}
          {data.items[0].total > 20 && (
            <div className="portal-line">
              <button
                disabled={page === 1}
                className="btn"
                onClick={() => go(page - 1)}
              >
                Önceki
              </button>
              {page}
              <button
                disabled={page * 20 >= data.items[0].total}
                className="btn"
                onClick={() => go(page + 1)}
              >
                Sonraki
              </button>
            </div>
          )}
        </>
      )}
      {target && (
        <Modal
          title={rejecting?"Kabul talebini reddet":"Kaydı tamamla"}
          close={() => {
            if (!busy) open(undefined);
          }}
        >
          <form
            className="stack"
            onSubmit={async (e) => {
              e.preventDefault();
              if (busy || !candidate) return;
              const form = new FormData(e.currentTarget);
              const bedId = Number(form.get("bedId"));
              wait(true);
              fail("");
              try {
                if(rejecting){
                  await api(path+"/reject",{id:candidate.id,version:candidate.version,reason:form.get("reason")});
                  open(undefined);tell("Kabul talebi reddedildi.");refresh();return;
                }
                await api(path, {
                  id: candidate.id,
                  version: candidate.version,
                  bedId,
                });
                open(undefined);
                tell(candidate.name + " için yatak ataması tamamlandı.");
                refresh();
              } catch (e) {
                fail((e as Error).message);
                refresh();
              } finally {
                wait(false);
              }
            }}
          >
            <strong>
              {target.name} · {target.number}
            </strong>
            {problem && <p role="alert">{problem}</p>}
            {current?.error ? (
              <Failure error={current.error} retry={refresh} />
            ) : !data ? (
              <Loading />
            ) : !candidate ? (
              <p role="alert">Aday artık bu listede değil.</p>
            ) : rejecting ? <label className="field">Ret gerekçesi<textarea name="reason" required maxLength={300}/></label> : !data.beds.length ? (
              <p>Binanızda boş yatak yok.</p>
            ) : (
              <label className="field">
                Boş yatak
                <select name="bedId" required defaultValue="">
                  <option value="">Yatak seçin</option>
                  {data.beds.map((b) => (
                    <option value={b.bedId} key={b.bedId}>
                      {b.label}
                    </option>
                  ))}
                </select>
              </label>
            )}
            <div className="modal-foot">
              <button
                type="button"
                className="btn"
                disabled={busy}
                onClick={() => open(undefined)}
              >
                Vazgeç
              </button>
              <button
                className="btn primary"
                disabled={busy || !candidate || (!rejecting && !data?.beds.length)}
              >
                {rejecting?"Reddi onayla":"Kaydı onayla"}
              </button>
            </div>
          </form>
        </Modal>
      )}
    </section>
  );
}
