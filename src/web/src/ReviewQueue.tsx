import { useEffect, useState } from "react";
import { Link, useSearchParams } from "react-router-dom";
import { date, Empty, Failure, Loading, Status, Title, useApp } from "./shared";
import type { SearchPage } from "./records";
import "./review.css";

const paths = {
  İzin: "/izinler?filter=pending",
  Taşıma: "/tasima",
  Ayrılış: "/yerlestirmeler",
  Başvuru: "/basvuru",
  İnternet: "/internet",
  Program: "/programlar",
};
type Entry = {
  kind: keyof typeof paths;
  id: number;
  studentId: number;
  studentName: string;
  number: string;
  eventAt: string;
  detail: string;
  status: string;
  decision: string | null;
  programId: number | null;
};
export function ReviewQueue() {
  const {
    sync: { read },
    revision,
    refresh,
  } = useApp();
  const [params, navigate] = useSearchParams();
  const history = params.get("durum") === "gecmis";
  const kind = Object.keys(paths).find((k) => k === params.get("tur")) ?? "";
  const requested = Number(params.get("sayfa"));
  const page =
    Number.isInteger(requested) && requested > 0 && requested <= 2147483647
      ? requested
      : 1;
  const url =
    "/review-queue?" +
    new URLSearchParams({
      page: String(page),
      history: String(history),
      ...(kind ? { kind } : {}),
    });
  const key = url + "/" + revision;
  const [result, set] = useState<{
    key: string;
    data?: SearchPage<Entry>;
    error?: string;
  }>();
  useEffect(() => {
    const c = new AbortController();
    read<SearchPage<Entry>>(url, c.signal)
      .then((data) => {
        if (!c.signal.aborted) set({ key, data });
      })
      .catch((e) => {
        if (!c.signal.aborted) set({ key, error: e.message });
      });
    return () => c.abort();
  }, [read, key, url]);
  const current = result?.key === key ? result : undefined;
  const data = current?.data;
  function select(k: string, h: boolean, p = 1) {
    navigate({
      ...(k ? { tur: k } : {}),
      ...(h ? { durum: "gecmis" } : {}),
      ...(p > 1 ? { sayfa: String(p) } : {}),
    });
  }
  return (
    <div className="stack">
      <Title
        title="İnceleme sırası"
        subtitle="Başvuruları ve son kararları inceleyin."
      >
        <button className="btn" onClick={refresh}>
          Listeyi yenile
        </button>
      </Title>
      <div className="toolbar">
        <label className="field">
          İşlem türü
          <select
            value={kind}
            onChange={(e) => select(e.target.value, history)}
          >
            <option value="">Tüm türler</option>
            {Object.keys(paths).map((k) => (
              <option key={k}>{k}</option>
            ))}
          </select>
        </label>
        <label className="field">
          Görünüm
          <select
            value={history ? "gecmis" : "bekleyen"}
            onChange={(e) => select(kind, e.target.value === "gecmis")}
          >
            <option value="bekleyen">Bekleyen işler</option>
            <option value="gecmis">Karar geçmişi</option>
          </select>
        </label>
      </div>
      {current?.error ? (
        <Failure error={current.error} retry={refresh} />
      ) : !data ? (
        <Loading />
      ) : (
        <>
          <div className="toolbar" aria-live="polite">
            <strong>{data.total} kayıt</strong>
            {(page > 1 || data.total > data.pageSize) && (
              <>
                <button
                  className="btn"
                  onClick={() => select(kind, history, page - 1)}
                  disabled={page === 1}
                >
                  Önceki sayfa
                </button>
                <span>Sayfa {page}</span>
                <button
                  className="btn"
                  onClick={() => select(kind, history, page + 1)}
                  disabled={page * data.pageSize >= data.total}
                >
                  Sonraki sayfa
                </button>
              </>
            )}
          </div>
          {!data.items.length && <Empty text="Bu sayfada eşleşen işlem yok." />}
          {data.items.map((r) => (
            <article key={r.kind + r.id} className="panel review-entry">
              <div className="toolbar">
                <h2>
                  {r.kind} #{r.id}
                </h2>
                <Status value={r.status} />
                <span className="muted">{date(r.eventAt, true)}</span>
              </div>
              <p>{r.detail}</p>
              {r.decision && (
                <p>
                  <strong>Son açıklama</strong> · {r.decision}
                </p>
              )}
              <div className="toolbar">
                <Link
                  className="link review-link"
                  to={"/ogrenciler/" + r.studentId}
                >
                  {r.studentName} · {r.number}
                </Link>
                <Link
                  className="btn"
                  to={
                    r.programId
                      ? "/programlar?id=" + r.programId
                      : history && r.kind === "İzin"
                        ? "/izinler"
                        : paths[r.kind]
                  }
                >
                  {r.kind} kayıtlarını aç
                </Link>
              </div>
            </article>
          ))}
        </>
      )}
    </div>
  );
}
