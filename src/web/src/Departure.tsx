import { useEffect, useState, type FormEvent } from "react";
import { api, date, Failure, Loading, Modal, useApp } from "./shared";

type Preview = {
  name: string;
  label: string;
  leaveCount: number;
  pendingMove: boolean;
  hasInternet: boolean;
  needsReview: boolean;
  preview: string;
};
type Pending = {
  id: number;
  reason: string;
  requestedAt: string;
  label: string;
  studentId: number;
  studentName: string;
  placementId: number;
  stayId: number;
  total: number;
};

export function LocalDeparture({
  placementId,
  close,
  done,
}: {
  placementId: number;
  close: () => void;
  done: (message: string) => void;
}) {
  const [preview, set] = useState<Preview>();
  const [error, fail] = useState("");
  const [busy, wait] = useState(false);
  const [reason, edit] = useState("");
  const [attempt, retry] = useState(0);
  useEffect(() => {
    const c = new AbortController();
    api<Preview>("/building/departure/" + placementId, undefined, c.signal)
      .then((r) => {
        if (!c.signal.aborted) set(r);
      })
      .catch((e) => {
        if (!c.signal.aborted) fail(e.message);
      });
    return () => c.abort();
  }, [placementId, attempt]);
  async function submit(e: FormEvent) {
    e.preventDefault();
    if (!preview || busy || !reason.trim()) return;
    wait(true);
    try {
      const result = await api<{ pending: boolean }>("/building/departure", {
        placementId,
        reason,
        preview: preview.preview,
      });
      done(
        result.pending
          ? "Talep yurt müdürüne iletildi. Konaklama devam ediyor."
          : "Ayrılış tamamlandı.",
      );
    } catch (e) {
      fail((e as Error).message);
      set(undefined);
    } finally {
      wait(false);
    }
  }
  return (
    <Modal
      title="Kaydı sonlandır"
      close={() => {
        if (!busy) close();
      }}
    >
      <form className="account-editor" onSubmit={submit}>
        {error ? (
          <Failure
            error={error}
            retry={() => {
              fail("");
              retry(attempt + 1);
            }}
          />
        ) : !preview ? (
          <Loading />
        ) : (
          <>
            <strong>
              {preview.name} · {preview.label}
            </strong>
            <p>
              {preview.needsReview
                ? "Bu işlem için yurt müdürü incelemesi gerekli. Talep iletildiğinde konaklama devam eder."
                : "Onayladığınızda konaklama sona erer ve yatak boşalır."}
            </p>
            <p>Ayrılışta iptal edilecek izin sayısı {preview.leaveCount}</p>
            {preview.hasInternet && <p>Demo internet erişimi sona erecek.</p>}
            {preview.pendingMove && <p>Bekleyen yatak değişikliği talebi de kapanacak.</p>}
            <label className="field">
              Ayrılış gerekçesi
              <textarea
                required
                maxLength={400}
                value={reason}
                onChange={(e) => edit(e.target.value)}
              />
            </label>
            <div className="toolbar">
              <button
                type="button"
                className="btn"
                onClick={close}
                disabled={busy}
              >
                Vazgeç
              </button>
              <button className="btn primary" disabled={busy || !reason.trim()}>
                {preview.needsReview ? "Yurt müdürüne ilet" : "Ayrılışı onayla"}
              </button>
            </div>
          </>
        )}
      </form>
    </Modal>
  );
}

export function DepartureQueue() {
  const { sync, revision, refresh, open } = useApp();
  const [page, go] = useState(1);
  const [result, set] = useState<{
    page: number;
    revision: number;
    items?: Pending[];
    error?: string;
  }>();
  useEffect(() => {
    const c = new AbortController();
    sync
      .read<Pending[]>("/departures?page=" + page, c.signal)
      .then((items) => {
        if (!c.signal.aborted) {
          if (page > 1 && !items.length) go(page - 1);
          else set({ page, revision, items });
        }
      })
      .catch((e) => {
        if (!c.signal.aborted) set({ page, revision, error: e.message });
      });
    return () => c.abort();
  }, [sync.read, page, revision]);
  if (result?.page !== page || result.revision !== revision) return <Loading />;
  if (result.error) return <Failure error={result.error} retry={refresh} />;
  if (!result.items?.length) return null;
  return (
    <section className="panel account-panel">
      <h2>İnceleme bekleyen ayrılışlar</h2>
      {result.items.map((r) => (
        <div className="account-row" key={r.id}>
          <div>
            <strong>
              {r.studentName} · {r.label}
            </strong>
            <p>
              {date(r.requestedAt, true)} · {r.reason}
            </p>
          </div>
          <button
            className="btn"
            onClick={() =>
              open("check-out", {
                studentId: r.studentId,
                stayId: r.stayId,
                placementId: r.placementId,
                departureRequest: r.id,
              })
            }
          >
            Ayrılışı incele
          </button>
        </div>
      ))}
      {result.items[0].total > 20 && (
        <div className="toolbar">
          <button
            className="btn"
            disabled={page === 1}
            onClick={() => go(page - 1)}
          >
            Önceki
          </button>
          <button
            className="btn"
            disabled={page * 20 >= result.items[0].total}
            onClick={() => go(page + 1)}
          >
            Sonraki
          </button>
        </div>
      )}
    </section>
  );
}
