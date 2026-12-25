import "./management.css";
import { useEffect, useState } from "react";
import { Link } from "react-router-dom";
import {
  api,
  date,
  Empty,
  Loading,
  Failure,
  Modal,
  Status,
  useApp,
} from "./shared";

type Access = {
  id: number;
  status: string;
  studentName: string;
  version: string;
  label: string | null;
  endedAt: string | null;
  total: number;
};
type Ledger = {
  eligibility: { eligible: boolean };
  items: Access[];
  events: {
    internetAccessId: number;
    status: string;
    reason: string;
    eventAt: string;
  }[];
};
const next: Record<string, string[]> = {
  Bekliyor: ["Etkin", "Reddedildi"],
  Etkin: ["Askıda", "İptal"],
  Askıda: ["Etkin", "İptal"],
};
const commands: Record<string, string> = {
  Etkin: "Etkinleştir",
  Askıda: "Askıya al",
  İptal: "Erişimi iptal et",
  Reddedildi: "Reddet",
};

export function InternetDesk() {
  const { revision, refresh } = useApp();
  return (
    <div className="stack management-page">
      <h1>İnternet Yönetimi</h1>
      <p>Başvuruları değerlendirin ve erişim durumunu yönetin.</p>
      <Internet revision={revision} refresh={refresh} />
    </div>
  );
}

export function Internet({
  local = false,
  student = false,
  revision,
  refresh,
}: {
  local?: boolean;
  student?: boolean;
  revision: number;
  refresh: () => void;
}) {
  const [page, go] = useState(1);
  const path = local ? "/building/internet" : "/internet";
  const key = path + "/" + page + "/" + revision;
  const [result, set] = useState<{
    key: string;
    data?: Ledger;
    error?: string;
  }>();
  const [busy, wait] = useState(false);
  const [error, fail] = useState("");
  const [notice, tell] = useState("");
  const [accepted, accept] = useState(false);
  const [dialog, open] = useState<{ item: Access; status: string }>();
  useEffect(() => {
    const c = new AbortController();
    api<Ledger>(path + "?page=" + page, undefined, c.signal)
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
  async function submit(reason?: string) {
    if (busy) return;
    wait(true);
    fail("");
    tell("");
    try {
      await api(
        path,
        dialog
          ? {
              id: dialog.item.id,
              version: dialog.item.version,
              status: dialog.status,
              reason,
            }
          : { status: "Bekliyor", termsVersion: "demo-1" },
      );
      tell(dialog ? "Erişim durumu kaydedildi." : "Başvurunuz alındı.");
      open(undefined);
      accept(false);
      go(1);
      refresh();
    } catch (e) {
      fail((e as Error).message);
    } finally {
      wait(false);
    }
  }
  return (
    <section className="panel stack management-panel">
      <h2>İnternet Hizmeti</h2>
      <p>
        Bu hizmet yalnızca başvuru ve yetki kaydı oluşturur. Gerçek ağa
        bağlanmaz ve bağlantıyı doğrulamaz.
      </p>
      {student && (
        <Link className="link" to="/ogrenci/basvuru?tur=internet">
          İnternet sorunu bildir
        </Link>
      )}
      {notice && <p role="status">{notice}</p>}
      {error && !dialog && <p role="alert">{error}</p>}
      {current?.error ? (
        <Failure error={current.error} retry={refresh} />
      ) : !data ? (
        <Loading />
      ) : (
        <>
          {student && data.eligibility.eligible && (
            <>
              <p>
                Kullanım koşulları · demo-1. Erişim kişiseldir. Hesabınızı
                paylaşmayın. Yurt kurallarına uyun. Konaklama sonunda erişim
                sona erer.
              </p>
              <label>
                <input
                  type="checkbox"
                  checked={accepted}
                  onChange={(e) => accept(e.target.checked)}
                />{" "}
                Kullanım koşullarını kabul ediyorum
              </label>
              <button
                disabled={!accepted || busy}
                onClick={() => submit()}
                className="btn primary"
              >
                İnternet başvurusu yap
              </button>
            </>
          )}
          {!data.items.length && (
            <Empty
              text={
                student && !data.eligibility.eligible
                  ? "Aktif konaklama yok."
                  : "Başvuru yok."
              }
            />
          )}
          {data.items.map((item) => (
            <article className="panel stack ticket management-card" key={item.id}>
              <div className="portal-line">
                <strong>
                  #{item.id} · {item.studentName}
                </strong>
                <Status value={item.status} />
              </div>
              {item.label && <p>{item.label}</p>}
              {student && item.status === "Etkin" && item.label && (
                <p>
                  Bağlantı yönergesi · Kampüsün duyurduğu ağı seçin ve kurumun
                  kendi giriş ekranını kullanın. Demo erişimi parola sağlamaz.
                </p>
              )}
              <ol className="management-history">
                {data.events
                  .filter((e) => e.internetAccessId === item.id)
                  .map((e, index) => (
                    <li key={index}>
                      {date(e.eventAt, true)} · {e.status} · {e.reason}
                    </li>
                  ))}
              </ol>
              {!student && !item.endedAt && (
                <div className="portal-line">
                  {next[item.status]?.map((status) => (
                    <button
                      className="btn"
                      key={status}
                      onClick={() => {
                        fail("");
                        open({ item, status });
                      }}
                    >
                      {commands[status]}
                    </button>
                  ))}
                </div>
              )}
            </article>
          ))}
          {data.items[0]?.total > 15 && (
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
                disabled={page * 15 >= data.items[0].total}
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
          title={commands[dialog.status]}
          close={() => {
            if (!busy) open(undefined);
          }}
        >
          <form
            className="stack"
            onSubmit={(e) => {
              e.preventDefault();
              submit(String(new FormData(e.currentTarget).get("reason")));
            }}
          >
            <p>
              #{dialog.item.id} · {dialog.item.studentName} ·{" "}
              {dialog.item.status} → {dialog.status}
            </p>
            <label className="field">
              Karar gerekçesi
              <textarea name="reason" required maxLength={400} />
            </label>
            {error && <p role="alert">{error}</p>}
            <div className="modal-foot">
              <button
                type="button"
                className="btn"
                disabled={busy}
                onClick={() => open(undefined)}
              >
                Vazgeç
              </button>
              <button className="btn primary" disabled={busy}>
                Kaydet
              </button>
            </div>
          </form>
        </Modal>
      )}
    </section>
  );
}
