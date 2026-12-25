import "./management.css";
import { useEffect, useState } from "react";
import {
  api,
  Empty,
  Failure,
  Loading,
  Modal,
  Status,
  date,
  useApp,
} from "./shared";

type Entry = {
  id: number;
  version: string;
  kind: string;
  subject: string;
  category: string;
  sharedBlockId: number | null;
  studentName: string;
  body: string;
  createdAt: string;
  status: string;
  total: number;
};
type Reply = Pick<Entry, "createdAt" | "status" | "body"> & {
  serviceTicketId: number;
};
type Data = { items: Entry[]; replies: Reply[] };
export function TicketDesk() {
  const { revision, refresh } = useApp();
  return (
    <div className="stack management-page">
      <h1>Özel Başvurular</h1>
      <p>Öğrenciye yanıt verin ve çözüm sürecini kaydedin.</p>
      <Tickets revision={revision} refresh={refresh} />
    </div>
  );
}
export function Tickets({
  revision,
  refresh,
  local = false,
  student = false,
  active = false,
}: {
  revision: number;
  refresh: () => void;
  local?: boolean;
  student?: boolean;
  active?: boolean;
}) {
  const [page, go] = useState(1);
  const [result, set] = useState<{
    key: string;
    data?: Data;
    error?: string;
  }>();
  const internet =
    student &&
    new URLSearchParams(window.location.search).get("tur") === "internet";
  const [form, open] = useState<Entry | "new">();
  const [busy, wait] = useState(false);
  const [issue, fail] = useState("");
  const [notice, tell] = useState("");
  const [privateOnly, protect] = useState(false);
  const path = local ? "/building/tickets" : "/tickets";
  const key = path + "/" + page + "/" + revision;
  useEffect(() => {
    const c = new AbortController();
    api<Data>(path + "?page=" + page, undefined, c.signal)
      .then((data) => {
        if (!c.signal.aborted) set({ key, data });
      })
      .catch((e) => {
        if (!c.signal.aborted) set({ key, error: e.message });
      });
    return () => c.abort();
  }, [page, key, path]);
  const current = result?.key === key ? result : undefined;
  const data = current?.data;
  function begin(entry: Entry | "new") {
    fail("");
    tell("");
    protect(false);
    open(entry);
  }
  const stale =
    form &&
    form !== "new" &&
    data &&
    !data.items.some((i) => i.id === form.id && i.version === form.version);
  return (
    <section className="panel stack management-panel">
      {student && (
        <>
          <p>
            Başvurular varsayılan olarak yalnız yurt müdürüne gider. Bina müdürü hakkındaki
            başvurular her zaman özeldir.
          </p>
          {active ? (
            <button className="btn primary" onClick={() => begin("new")}>
              {internet ? "İnternet arızası bildir" : "Yeni başvuru"}
            </button>
          ) : (
            <p>Yeni başvuru için aktif konaklama gerekir.</p>
          )}
        </>
      )}
      {notice && <p role="status">{notice}</p>}
      {current?.error ? (
        <Failure error={current.error} retry={refresh} />
      ) : !data ? (
        <Loading />
      ) : (
        <>
          {!data.items.length && <Empty text="Henüz başvuru yok." />}
          {data.items.map((item) => (
            <article key={item.id} className="panel stack ticket management-card">
              <div className="portal-line">
                <strong>
                  #{item.id} · {item.kind} · {item.category}
                </strong>
                <Status value={item.status} />
              </div>
              <h2>{item.subject}</h2>
              <p>
                {item.sharedBlockId ? "Bina ile paylaşıldı" : "Özel"} · {item.studentName} · {date(item.createdAt, true)}
              </p>
              <p>{item.body}</p>
              <ol className="management-history">
                <li>{date(item.createdAt, true)} · Alındı</li>
                {data.replies
                  .filter((r) => r.serviceTicketId === item.id)
                  .map((r, i) => (
                    <li key={i}>
                      {date(r.createdAt, true)} · {r.status}
                      <p>{r.body}</p>
                    </li>
                  ))}
              </ol>
              {!student && item.status !== "Kapandı" && (
                <button className="btn" onClick={() => begin(item)}>
                  Yanıtla
                </button>
              )}
            </article>
          ))}
          {data.items[0]?.total > 10 && (
            <div className="portal-line">
              <button
                className="btn"
                disabled={page === 1}
                onClick={() => go(page - 1)}
              >
                Önceki
              </button>
              {page}
              <button
                className="btn"
                disabled={page * 10 >= data.items[0].total}
                onClick={() => go(page + 1)}
              >
                Sonraki
              </button>
            </div>
          )}
        </>
      )}
      {form && (
        <Modal
          title={form === "new" ? "Yeni başvuru" : "Yanıtla #" + form.id}
          close={() => {
            if (!busy) open(undefined);
          }}
        >
          <form
            className="stack"
            onSubmit={async (e) => {
              e.preventDefault();
              if (busy || stale) return;
              const fields = Object.fromEntries(new FormData(e.currentTarget));
              wait(true);
              fail("");
              try {
                const result = await api<{ id: number }>(path, {
                  ...fields,
                  ...(form === "new"
                    ? {}
                    : { id: form.id, version: form.version }),
                });
                tell("Başvuru #" + result.id + " kaydedildi.");
                if (form === "new") go(1);
                open(undefined);
                refresh();
              } catch (e) {
                fail((e as Error).message);
              } finally {
                wait(false);
              }
            }}
          >
            {form === "new" ? (
              <>
                <label className="field">
                  Tür
                  <select
                    name="kind"
                    defaultValue={internet ? "Arıza Bildirimi" : "Şikâyet"}
                  >
                    <option>Şikâyet</option>
                    <option>Öneri</option>
                    <option>Arıza Bildirimi</option>
                  </select>
                </label>
                <label className="field">
                  Kategori
                  <select
                    name="category"
                    onChange={e=>protect(e.target.value==="Bina müdürü")}
                    defaultValue={internet ? "İnternet" : "Konaklama"}
                  >
                    <option>Konaklama</option>
                    <option>Bina müdürü</option>
                    <option>İnternet</option>
                    <option>Temizlik</option>
                    <option>Diğer</option>
                  </select>
                </label>
                <label className="field">
                  {privateOnly ? "Yalnız yurt müdürü görebilir." : <>
                    <input type="checkbox" name="share" value="Bina"/>
                    Başvurumu ve yanıtları bu binadaki yetkili bina müdürüyle de paylaş
                  </>}
                </label>
                <label className="field">
                  Konu
                  <input name="subject" required maxLength={120} />
                </label>
              </>
            ) : (
              <label className="field">
                Durum
                <select name="status" defaultValue={form.status}>
                  {["Alındı", "İşlemde", "Çözüldü", "Kapandı"]
                    .filter(
                      (s) =>
                        s === form.status ||
                        s === "İşlemde" ||
                        s === "Çözüldü" ||
                        (s === "Kapandı" && form.status === "Çözüldü"),
                    )
                    .map((s) => (
                      <option key={s}>{s}</option>
                    ))}
                </select>
              </label>
            )}
            <label className="field">
              {form === "new" ? "Açıklama" : "Öğrenciye yanıt"}
              <textarea name="body" required maxLength={2000} rows={5} />
            </label>
            {issue && <p role="alert">{issue}</p>}
            {stale && (
              <p role="alert">Başvuru değişti. Güncel durumu inceleyin.</p>
            )}
            <div className="modal-foot">
              <button
                className="btn"
                type="button"
                disabled={busy}
                onClick={() => open(undefined)}
              >
                Vazgeç
              </button>
              <button className="btn primary" disabled={busy || !!stale}>
                Gönder
              </button>
            </div>
          </form>
        </Modal>
      )}
    </section>
  );
}
