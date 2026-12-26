import {LeaveReason} from "./LengthHint";
import { CalendarField } from "./CalendarField";
import { useLeavePolicy } from "./useLeavePolicy";
import { useEffect, useState, type FormEvent } from "react";
import { api, date, Modal, Status, Failure, Loading } from "./shared";
type Request = {
  id: number;
  studentName: string;
  number: string;
  version: string;
  startAt: string;
  endAt: string;
  reason: string;
  rejectionReason: string | null;
  expired: boolean;
  status: string;
  total: number;
  ownDraft: boolean;
};
type LeaveData = {
  items: Request[];
  timeline: { leaveRequestId: number; status: string; changedAt: string }[];
};
const path = "/portal/leaves";

export function PortalLeaves({
  revision,
  refresh,
  local,
  active,
}: {
  revision: number;
  refresh: () => void;
  local: boolean;
  active: boolean;
}) {
  const [page, go] = useState(1);
  const [form, open] = useState(false);
  const [withdraw, ask] = useState<Request>();
  const [rejection, reject] = useState<Request>();
  const [explanation, explain] = useState("");
  const [start, from] = useState("");
  const [end, until] = useState("");
  const leave = useLeavePolicy(form, start, end);
  const [busy, wait] = useState(false);
  const [issue, fail] = useState("");
  const [notice, tell] = useState("");
  const [result, set] = useState<{
    key: string;
    data?: LeaveData;
    error?: string;
  }>();
  const [filters,filter]=useState("");
  const [reset,clear]=useState(0);
  const key = page + "/" + revision + "/" + filters;
  useEffect(() => {
    const c = new AbortController();
    api<LeaveData>(path + "?page=" + page + "&" + filters, undefined, c.signal)
      .then((data) => {
        if (!c.signal.aborted) {
          if (!data.items.length && page > 1) go(page - 1);
          else set({ key, data });
        }
      })
      .catch((e) => {
        if (!c.signal.aborted) set({ key, error: e.message });
      });
    return () => c.abort();
  }, [key, page, filters]);
  const current = result?.key === key ? result : undefined;
  async function save(action: string, body: object) {
    if (busy) return;
    wait(true);
    fail("");
    tell("");
    try {
      await api(path, { ...body, action });
      tell(
        action === "Gönder"
          ? "İzin talebi gönderildi."
          : action === "Taslak"
            ? "Taslak kaydedildi."
            : "İzin güncellendi.",
      );
      if (form) go(1);
      ask(undefined);
      reject(undefined);
      open(false);
      refresh();
    } catch (e) {
      fail((e as Error).message);
    } finally {
      wait(false);
    }
  }
  function submit(e: FormEvent<HTMLFormElement>) {
    e.preventDefault();
    if (leave.issue) return;
    const submitter = (e.nativeEvent as SubmitEvent)
      .submitter as HTMLButtonElement | null;
    void save(
      submitter?.value ?? "Taslak",
      Object.fromEntries(new FormData(e.currentTarget)),
    );
  }
  function action(row: Request, label: string, value = label) {
    return (
      <button
        className="btn"
        disabled={busy}
        onClick={() => save(value, { id: row.id, version: row.version })}
      >
        {label}
      </button>
    );
  }
  return (
    <section className="panel stack">
      <h2>{local ? "İzin kararları" : "İzinlerim"}</h2>
      {local && <form key={reset} className="toolbar" onSubmit={e=>{
        e.preventDefault();
        const params=new URLSearchParams();
        new FormData(e.currentTarget).forEach((value,name)=>{if(String(value).trim())params.set(name,String(value).trim());});
        go(1);filter(params.toString());
      }}>
        <label className="field">Öğrenci adı veya numarası<input type="search" name="q" maxLength={100}/></label>
        <label className="field">İzin durumu<select name="status">
          <option value="">Tüm durumlar</option>
          {["Bekliyor","Onaylandı","Reddedildi","Taslak","İptal"].map(s=><option key={s}>{s}</option>)}
        </select></label>
        <CalendarField kind="day" optional name="first" label="İlk Gün"/>
        <CalendarField kind="day" optional name="last" label="Son Gün"/>
        <button className="btn primary">Filtrele</button>
        <button className="btn" type="button" onClick={()=>{clear(reset+1);go(1);filter("");}}>Temizle</button>
      </form>}
      {!local && active && (
        <button
          className="btn primary"
          onClick={() => {
            fail("");
            from(""); until(""); open(true);
          }}
        >
          Yeni izin talebi
        </button>
      )}
      {notice && <p role="status">{notice}</p>}
      {!form && !withdraw && !rejection && issue && <p role="alert">{issue}</p>}
      {current?.error ? (
        <Failure error={current.error} retry={refresh} />
      ) : !current?.data ? (
        <Loading />
      ) : (
        <>
          {!current.data.items.length && (
            <p>
              {local
                ? "Eşleşen izin kaydı yok."
                : "Henüz izin talebiniz yok."}
            </p>
          )}
          {current.data.items.map((row) => (
            <article className="stack" key={row.id}>
              <div className="portal-line">
                <strong>
                  {local ? row.studentName + " · " + row.number + " · " : ""}#{row.id}
                </strong>
                <Status value={row.status} />
                {row.expired && <span className="badge red">Süresi doldu</span>}
              </div>
              <span>
                {date(row.startAt, true)} – {date(row.endAt, true)}
              </span>
              <p>{row.reason}</p>
              {row.rejectionReason && <p>Ret gerekçesi · {row.rejectionReason}</p>}
              <ol>
                {current.data?.timeline
                  .filter((t) => t.leaveRequestId === row.id)
                  .map((t, i) => (
                    <li key={i}>
                      {date(t.changedAt, true)} · {t.status}
                    </li>
                  ))}
              </ol>
              <div className="toolbar">
                {local ? row.status !== "Bekliyor" ? null : (
                  <>
                    {!row.expired && action(row, "Onayla", "Onaylandı")}
                    <button className="btn" disabled={busy} onClick={() => {
                      fail(""); explain(""); reject(row);
                    }}>Reddet</button>
                  </>
                ) : (
                  <>
                    {row.status === "Taslak" && row.ownDraft && (
                      <>
                        {action(row, "Gönder")}
                        {action(row, "Sil")}
                      </>
                    )}
                    {row.status === "Bekliyor" && (
                      <button className="btn" disabled={busy} onClick={() => {
                        fail(""); ask(row);
                      }}>Geri çek</button>
                    )}
                  </>
                )}
              </div>
            </article>
          ))}
          {(current.data.items[0]?.total ?? 0) > 20 && (
            <nav>
              <button
                className="btn"
                disabled={page === 1}
                onClick={() => go(page - 1)}
              >
                Önceki
              </button>{" "}
              {page}{" "}
              <button
                className="btn"
                disabled={page * 20 >= current.data.items[0].total}
                onClick={() => go(page + 1)}
              >
                Sonraki
              </button>
            </nav>
          )}
        </>
      )}
      {rejection && (
        <Modal title="İzin talebini reddet" close={() => { if (!busy) reject(undefined); }}>
          <p>#{rejection.id} · {rejection.studentName}</p>
          <label className="field">Ret gerekçesi
            <textarea required maxLength={240} value={explanation} onChange={e => explain(e.target.value)} />
          </label>
          {issue && <p role="alert">{issue}</p>}
          <div className="toolbar">
            <button className="btn" disabled={busy} onClick={() => reject(undefined)}>Vazgeç</button>
            <button className="btn primary" disabled={busy || !explanation.trim()} onClick={() =>
              save("Reddedildi",{id:rejection.id,version:rejection.version,rejectionReason:explanation.trim()})
            }>Kararı kaydet</button>
          </div>
        </Modal>
      )}
      {withdraw && (
        <Modal title="İzin talebini geri çek" close={() => { if (!busy) ask(undefined); }}>
          <p>#{withdraw.id} numaralı izin talebini geri çekmek istediğinize emin misiniz?</p>
          <p>{date(withdraw.startAt, true)} – {date(withdraw.endAt, true)}</p>
          {issue && <p role="alert">{issue}</p>}
          <div className="toolbar">
            <button className="btn" data-autofocus disabled={busy} onClick={() => ask(undefined)}>Vazgeç</button>
            {action(withdraw, "Talebi geri çek", "Geri çek")}
          </div>
        </Modal>
      )}
      {form && (
        <Modal
          title="Yeni izin talebi"
          close={() => {
            if (!busy) open(false);
          }}
        >
          <form className="account-editor" onSubmit={submit}>
            <p>Türkiye saatiyle tarih ve saat seçin.<br/>{leave.hint || "İzin sınırı yükleniyor…"}</p>
            <CalendarField name="startAt" kind="time" label="Başlangıç" min={leave.min} onChange={from} />
            <CalendarField name="endAt" kind="time" label="Bitiş" min={leave.min} onChange={until} />
            {leave.issue && <p role="alert" className="error">{leave.issue}</p>}
            <LeaveReason/>
            {issue && <p role="alert">{issue}</p>}
            <div className="toolbar">
              <button type="button" className="btn" disabled={busy}
                onMouseDown={e=>e.preventDefault()}
                onClick={() => open(false)}>Vazgeç</button>
              <button className="btn" value="Taslak" disabled={busy || !active}>
                Taslak kaydet
              </button>
              <button
                className="btn primary"
                value="Gönder"
                disabled={busy || !active}
              >
                Gönder
              </button>
            </div>
          </form>
        </Modal>
      )}
    </section>
  );
}
