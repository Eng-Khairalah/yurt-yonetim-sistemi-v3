import "./management.css";
import { CalendarField } from "./CalendarField";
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

type Building = { id: number; code: string; name: string };
type Issue = {
  id: number;
  subject: string;
  studentName: string;
  studentNumber: string;
  label: string;
  createdAt: string;
  body: string;
  status: string;
};
type Access = {
  studentNumber: string;
  acceptedAt: string;
  id: number;
  status: string;
  studentName: string;
  version: string;
  label: string | null;
  endedAt: string | null;
  total: number;
};
type Ledger = {
  eligibility: {
    eligible: boolean;
    activeCount: number;
    pendingCount: number;
    suspendedCount: number;
    total: number;
    canSeeIssues: boolean;
  };
  blocks: Building[];
  report: { blockCode: string | null; status: string; total: number }[];
  issues: Issue[];
  issueCounts: { total: number; openCount: number };
  replies: {
    serviceTicketId: number;
    actor: string;
    status: string;
    createdAt: string;
    body: string;
  }[];
  items: Access[];
  events: {
    internetAccessId: number;
    actor?: string;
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
  const [resetDates, reset] = useState(0);
  const [firstDay, first] = useState("");
  const [query, filter] = useState("");
  const [issues, showIssues] = useState(false);
  const [blocks, setBlocks] = useState<Building[]>([]);
  const key = path + "/" + page + "/" + revision + "/" + query;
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
    api<Ledger>(
      path + "?page=" + page + (query ? "&" + query : ""),
      undefined,
      c.signal,
    )
      .then((data) => {
        if (!c.signal.aborted) {
          if (data.blocks) setBlocks(data.blocks);
          if (page > 1 && !(issues ? data.issues : data.items).length)
            go(page - 1);
          else set({ key, data });
        }
      })
      .catch((e) => {
        if (!c.signal.aborted) set({ key, error: e.message });
      });
    return () => c.abort();
  }, [page, key, path, query, issues]);
  const current = result?.key === key ? result : undefined;
  const data = current?.data;
  const total = data
    ? student
      ? data.items[0]?.total
      : issues
        ? data.issueCounts.total
        : data.eligibility.total
    : 0;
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
      <details>
        <summary>Bağlantı ve kullanım kuralları</summary>
        <p>
          İdari simülasyon · Örnek ağ adı YYS-Demo. Gerçek bağlantı için
          binanızdaki kurum duyurusunu izleyin. Hesabınızı paylaşmayın. Destek
          için İnternet kategorisinde arıza bildirin.
        </p>
      </details>
      {!student && (
        <form
          className="toolbar"
          onSubmit={(e) => {
            e.preventDefault();
            const params = new URLSearchParams();
            new FormData(e.currentTarget).forEach((v, k) => {
              if (String(v).trim()) params.set(k, String(v).trim());
            });
            go(1);
            filter(params.toString());
          }}
          onReset={() => {
            reset(n=>n+1);
            first("");
            go(1);
            filter("");
          }}
        >
          <label className="field">
            Öğrenci veya talep
            <input
              type="search"
              name="q"
              maxLength={100}
              placeholder="Ad, soyad, öğrenci no veya talep no"
            />
          </label>
          {!local && (
            <label className="field">
              Bina
              <select name="blockId">
                <option value="">Tüm binalar</option>
                {blocks.map((b) => (
                  <option key={b.id} value={b.id}>
                    {b.code} · {b.name}
                  </option>
                ))}
              </select>
            </label>
          )}
          <label className="field">
            Erişim durumu
            <select name="status">
              <option value="">Tümü</option>
              {[
                "Bekliyor",
                "Etkin",
                "Askıda",
                "İptal",
                "Reddedildi",
                "Sona erdi",
              ].map((s) => (
                <option key={s}>{s}</option>
              ))}
            </select>
          </label>
          <CalendarField key={"from"+resetDates} kind="day" optional name="from" label="İlk Gün" onChange={first} />
          <CalendarField key={"until"+resetDates} kind="day" optional name="until" label="Son Gün" min={firstDay} />
          <button className="btn primary">Filtrele</button>
          <button className="btn" type="reset">
            Temizle
          </button>
        </form>
      )}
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
          {!student && (
            <>
              <div className="metrics">
                <div>
                  Aktif Kullanıcılar{" "}
                  <strong>{data.eligibility.activeCount}</strong>
                </div>
                <div>
                  Bekleyen Talepler{" "}
                  <strong>{data.eligibility.pendingCount}</strong>
                </div>
                <div>
                  Askıya Alınanlar{" "}
                  <strong>{data.eligibility.suspendedCount}</strong>
                </div>
                {data.eligibility.canSeeIssues && (
                  <div>
                    Açık Sorunlar <strong>{data.issueCounts.openCount}</strong>
                  </div>
                )}
              </div>
              <p className="muted">
                Sayılar tüm eşleşmeleri kapsar. Bina güncel yerleşime göre
                belirlenir. Erişim durumu filtresi sorunlara uygulanmaz.
              </p>
              <details>
                <summary>
                  İnternet raporu · {data.eligibility.total} kayıt
                </summary>
                <div
                  className="table-wrap"
                  tabIndex={0}
                  role="region"
                  aria-label="İnternet raporu"
                >
                  <table>
                    <thead>
                      <tr>
                        <th>Bina</th>
                        <th>Durum</th>
                        <th>Adet</th>
                      </tr>
                    </thead>
                    <tbody>
                      {data.report.map((r) => (
                        <tr key={JSON.stringify([r.blockCode, r.status])}>
                          <td>{r.blockCode ?? "Güncel yerleşim yok"}</td>
                          <td>{r.status}</td>
                          <td>{r.total}</td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
              </details>
              <div className="toolbar">
                <button
                  className="btn"
                  aria-pressed={!issues}
                  onClick={() => {
                    showIssues(false);
                    go(1);
                  }}
                >
                  Erişim talepleri
                </button>
                {data.eligibility.canSeeIssues && (
                  <button
                    className="btn"
                    aria-pressed={issues}
                    onClick={() => {
                      showIssues(true);
                      go(1);
                    }}
                  >
                    İnternet sorunları ({data.issueCounts.total})
                  </button>
                )}
              </div>
              {issues ? (
                <>
                  <Link
                    className="link"
                    to={local ? "/bina/basvuru" : "/basvuru"}
                  >
                    Başvurularda yanıtla ve durum güncelle
                  </Link>
                  {!data.issues.length && (
                    <Empty text="İnternet sorunu bulunamadı." />
                  )}
                  {data.issues.map((i) => (
                    <details key={i.id}>
                      <summary>
                        #{i.id} · {i.subject} · {i.status} ·{" "}
                        {date(i.createdAt, true)}
                      </summary>
                      <p>
                        {i.studentName} · {i.studentNumber} · {i.label}
                      </p>
                      <p>{i.body}</p>
                      <ol>
                        {data.replies
                          .filter((r) => r.serviceTicketId === i.id)
                          .map((r, k) => (
                            <li key={k}>
                              {date(r.createdAt, true)} · {r.status} · {r.actor} · {r.body}
                            </li>
                          ))}
                      </ol>
                    </details>
                  ))}
                </>
              ) : (
                !!data.items.length && (
                  <div
                    className="table-wrap"
                    tabIndex={0}
                    role="region"
                    aria-label="İnternet erişim talepleri"
                  >
                    <table>
                      <thead>
                        <tr>
                          <th>Talep ve öğrenci</th>
                          <th>Bina ve yatak</th>
                          <th>Başvuru</th>
                          <th>Durum</th>
                          <th>İşlemler</th>
                        </tr>
                      </thead>
                      <tbody>
                        {data.items.map((item) => (
                          <tr key={item.id}>
                            <td>
                              #{item.id} · {item.studentName}
                              <br />
                              {item.studentNumber}
                            </td>
                            <td>{item.label ?? "Güncel yerleşim yok"}</td>
                            <td>{date(item.acceptedAt, true)}</td>
                            <td>
                              <Status value={item.status} />
                              <ol className="management-history">
                                {data.events
                                  .filter((e) => e.internetAccessId === item.id)
                                  .map((e, k) => (
                                    <li key={k}>
                                      {date(e.eventAt, true)} · {e.status} ·{" "}
                                      {e.actor} · {e.reason}
                                    </li>
                                  ))}
                              </ol>
                            </td>
                            <td>
                              {!item.endedAt &&
                                next[item.status]?.map((status) => (
                                  <button
                                    key={status}
                                    className="btn"
                                    onClick={() => {
                                      fail("");
                                      open({ item, status });
                                    }}
                                  >
                                    {commands[status]}
                                  </button>
                                ))}
                            </td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  </div>
                )
              )}
            </>
          )}
          {!issues && !data.items.length && (
            <Empty
              text={
                student && !data.eligibility.eligible
                  ? "Aktif konaklama yok."
                  : "Başvuru yok."
              }
            />
          )}
          {student &&
            data.items.map((item) => (
              <article
                className="panel stack ticket management-card"
                key={item.id}
              >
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
              </article>
            ))}
          {total > 15 && (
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
                disabled={page * 15 >= total}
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
