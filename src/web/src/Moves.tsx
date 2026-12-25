import "./management.css";
import { useEffect, useState } from "react";
import {
  api,
  date,
  Failure,
  Empty,
  Loading,
  Modal,
  Status,
  useApp,
} from "./shared";

type Move = {
  total: number;
  id: number;
  version: string;
  status: string;
  sourceLabel: string;
  targetLabel: string;
  reason: string;
  studentName: string;
  requestedAt: string;
  closedAt: string | null;
  decisionReason: string | null;
  available: boolean;
};
type Result = {
  items: Move[];
  current: { placementId: number | null };
  beds: { bedId: number; label: string }[];
};
type Action = "Gönder" | "Onaylandı" | "Reddedildi" | "Geri çekildi";

export function MoveDesk() {
  const { refresh, revision } = useApp();
  return (
    <div className="stack management-page">
      <h1>Taşıma Talepleri</h1>
      <p>Yerel ve binalar arası talepleri inceleyin.</p>
      <Moves student={false} refresh={refresh} revision={revision} />
    </div>
  );
}

export function Moves({
  student,
  revision,
  refresh,
}: {
  student: boolean;
  revision: number;
  refresh: () => void;
}) {
  const [page, go] = useState(1);
  const [result, set] = useState<{
    key: string;
    data?: Result;
    error?: string;
  }>();
  const [notice, tell] = useState("");
  const [busy, wait] = useState(false);
  const [error, fail] = useState("");
  const [dialog, open] = useState<{
    action: Action;
    row?: Move;
    placementId?: number | null;
  }>();
  const [reason, write] = useState("");
  const [bed, select] = useState("");
  const [filter, search] = useState("");
  const key = revision + "/" + page;
  useEffect(() => {
    const c = new AbortController();
    api<Result>("/moves?page=" + page, undefined, c.signal)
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
  function begin(action: Action, row?: Move) {
    tell("");
    fail("");
    write("");
    select("");
    search("");
    open({ action, row, placementId: data?.current.placementId });
  }
  const row = dialog?.row;
  const valid =
    data &&
    (row
      ? data.items.some(
          (r) =>
            r.id === row.id &&
            r.version === row.version &&
            !(!r.available && dialog?.action === "Onaylandı"),
        )
      : data.current.placementId === dialog?.placementId);
  const options = data?.beds.filter((b) =>
    b.label
      .toLocaleLowerCase("tr-TR")
      .includes(filter.trim().toLocaleLowerCase("tr-TR")),
  );
  return (
    <section className="stack panel management-panel">
      {notice && <p role="status">{notice}</p>}
      {current?.error ? (
        <Failure error={current.error} retry={refresh} />
      ) : !data ? (
        <Loading />
      ) : (
        <>
          {student &&
            (!data.current.placementId ? (
              <p>
                Aktif konaklama yok. Geçmiş taleplerinizi inceleyebilirsiniz.
              </p>
            ) : (
              page === 1 &&
              !data.items.some((i) => i.status === "Bekliyor") && (
                <button className="btn primary" onClick={() => begin("Gönder")}>
                  Değişiklik iste
                </button>
              )
            ))}
          {!data.items.length && (
            <Empty text="Gösterilecek taşıma talebi yok." />
          )}
          {data.items.map((item) => (
            <article key={item.id} className="stack panel management-card">
              <div className="portal-line">
                <strong>
                  #{item.id} · {item.studentName}
                </strong>
                <Status value={item.status} />
              </div>
              <p>
                {item.sourceLabel} → {item.targetLabel}
              </p>
              <ol className="management-history">
                <li>
                  {date(item.requestedAt, true)} · Talep oluşturuldu ·{" "}
                  {item.reason}
                </li>
                {item.closedAt && (
                  <li>
                    {date(item.closedAt, true)} · {item.status} ·{" "}
                    {item.decisionReason}
                  </li>
                )}
              </ol>
              {item.status === "Bekliyor" && (
                <>
                  {!item.available && (
                    <p role="status">Hedef yatak artık uygun değil.</p>
                  )}
                  {student ? (
                    <button
                      className="btn"
                      onClick={() => begin("Geri çekildi", item)}
                    >
                      Geri çek
                    </button>
                  ) : (
                    <div className="portal-line">
                      <button
                        className="btn"
                        onClick={() => begin("Reddedildi", item)}
                      >
                        Reddet
                      </button>
                      <button
                        className="btn primary"
                        disabled={!item.available}
                        onClick={() => begin("Onaylandı", item)}
                      >
                        Onayla
                      </button>
                    </div>
                  )}
                </>
              )}
            </article>
          ))}
          {data.items[0]?.total > 20 && (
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
                disabled={page * 20 >= data.items[0].total}
                onClick={() => go(page + 1)}
              >
                Sonraki
              </button>
            </div>
          )}
        </>
      )}
      {dialog && (
        <Modal
          title="Oda / Yatak Değişikliği"
          close={() => {
            if (!busy) open(undefined);
          }}
        >
          <form
            className="stack"
            onSubmit={async (e) => {
              e.preventDefault();
              if (!valid || busy || !reason.trim()) return;
              wait(true);
              fail("");
              try {
                await api("/moves", {
                  action: dialog.action,
                  reason,
                  ...(row
                    ? { id: row.id, version: row.version }
                    : { placementId: dialog.placementId, bedId: Number(bed) }),
                });
                open(undefined);
                tell(
                  row ? "Talep sonucu kaydedildi." : "Talebiniz gönderildi.",
                );
                go(1);
                refresh();
              } catch (e) {
                fail((e as Error).message);
                refresh();
              } finally {
                wait(false);
              }
            }}
          >
            {row ? (
              <p>
                {row.sourceLabel} → {row.targetLabel} ·{" "}
                {dialog.action === "Onaylandı"
                  ? "Onayla ve taşı"
                  : dialog.action === "Reddedildi"
                    ? "Reddet"
                    : "Geri çek"}
              </p>
            ) : (
              <>
                <p>
                  Talep yatak ayırmaz. Onaylanana kadar mevcut yatağınız
                  değişmez.
                </p>
                <label className="field">
                  Yatak ara
                  <input
                    type="search"
                    value={filter}
                    onChange={(e) => {
                      search(e.target.value);
                      select("");
                    }}
                  />
                </label>
                <label className="field">
                  Boş yatak
                  <select
                    required
                    value={bed}
                    onChange={(e) => select(e.target.value)}
                  >
                    <option value="">Yatak seçin</option>
                    {options?.map((b) => (
                      <option key={b.bedId} value={b.bedId}>
                        {b.label}
                      </option>
                    ))}
                  </select>
                </label>
                {!options?.length && data && <p>Uygun yatak bulunamadı.</p>}
              </>
            )}
            <label className="field">
              Gerekçe
              <textarea
                required
                maxLength={400}
                value={reason}
                onChange={(e) => write(e.target.value)}
              />
            </label>
            {error && <p role="alert">{error}</p>}
            {data && !valid && (
              <p role="alert">
                Talep veya yerleşim değişti. Listeyi yeniden inceleyin.
              </p>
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
                disabled={
                  busy ||
                  !valid ||
                  !reason.trim() ||
                  (!row && !options?.some((b) => String(b.bedId) === bed))
                }
              >
                {row ? "İşlemi doğrula" : "Gönder"}
              </button>
            </div>
          </form>
        </Modal>
      )}
    </section>
  );
}
