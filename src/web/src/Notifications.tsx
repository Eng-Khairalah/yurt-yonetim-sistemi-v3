import { useEffect, useState } from "react";
import { Bell } from "lucide-react";
import { Link, useNavigate } from "react-router-dom";
import type { Reader } from "./freshness";
import { api, date, Empty, Failure, Loading, Modal } from "./shared";

type Notice = {
  topic: string;
  id: number;
  message: string;
  createdAt: string;
  readAt: string | null;
  unread: number;
  total: number;
};

function destination(home: string, topic: string) {
  const entry = /^Başvuru\/(\d+)\/(\d+)$/.exec(topic);
  if (home === "/" && entry)
    return "/programlar?id=" + entry[1] + "&application=" + entry[2];
  const program = /^(Program|Katılım)\/(\d+)$/.exec(topic);
  if (home === "/ogrenci" && program)
    return (
      "/ogrenci/" +
      (program[1] === "Program" ? "programlar" : "basvurularim") +
      "?id=" +
      program[2]
    );
  if (topic === "İzin") return (home === "/" ? "" : home) + "/izinler";
  if (topic === "Ayrılış" && home === "/") return "/yerlestirmeler";
  if (topic === "Konaklama" && home === "/ogrenci") return "/ogrenci/konaklama";
  if (topic === "Kabul" && home === "/bina") return "/bina/kabul";
  if (topic === "Taşıma") return (home === "/" ? "" : home) + "/tasima";
  if (topic === "Başvuru") return (home === "/" ? "" : home) + "/basvuru";
  if (topic === "İnternet") return (home === "/" ? "" : home) + "/internet";
  return home;
}
function Inbox({
  close,
  home,
  count,
  read,
}: {
  close: () => void;
  home: string;
  count: (value: number) => void;
  read: Reader;
}) {
  const navigate = useNavigate();
  const [history, archive] = useState(false);
  const [page, go] = useState(1);
  const [rev, reload] = useState(0);
  const [items, set] = useState<Notice[]>();
  const [error, fail] = useState("");
  const [busy, wait] = useState(false);
  useEffect(() => {
    const c = new AbortController();
    set(undefined);
    fail("");
    api<{ items: Notice[] }>("/notifications?page=" + page + "&unreadOnly=" + !history, undefined, c.signal)
      .then((r) => {
        if (!c.signal.aborted) {
          set(r.items);
          if (r.items.length || page === 1) count(r.items[0]?.unread ?? 0);
          else go(1);
        }
      })
      .catch((e) => {
        if (!c.signal.aborted) fail(e.message);
      });
    return () => c.abort();
  }, [page, rev, read, count, history]);
  const retry = () => reload((r) => r + 1);
  async function mark(id?: number, target?: string) {
    if (busy) return;
    wait(true);
    try {
      await api(id ? "/notifications/" + id + "/read" : "/notifications/read-all", {});
      count(id ? Math.max(0,(items?.[0]?.unread ?? 1)-1) : 0);
      if (target) {
        close();
        navigate(target);
      } else retry();
    } catch (e) {
      fail((e as Error).message);
    } finally {
      wait(false);
    }
  }
  return (
    <Modal title="Bildirimler" close={close}>
      {error ? (
        <Failure error={error} retry={retry} />
      ) : !items ? (
        <Loading />
      ) : (
        <div className="stack notification-list">
          <div className="portal-line">
            <strong role="status">
              {items[0]?.unread ?? 0} okunmamış bildirim
            </strong>
            <button className="btn" disabled={busy} onClick={retry}>
              Yenile
            </button>
          </div>
          <div className="toolbar">
            <button className="btn" disabled={busy} onClick={() => {go(1); archive(!history);}}>
              {history ? "Okunmamışlar" : "Bildirim geçmişi"}
            </button>
            {!history && items.length>0 && <button className="btn" disabled={busy} onClick={() => mark()}>
              Tümünü Okundu Olarak İşaretle
            </button>}
          </div>
          {!items.length && <Empty text={history ? "Henüz bildiriminiz yok." : "Okunmamış bildirim yok."} />}
          {items.map((item) => (
            <article key={item.id} className="panel stack">
              {item.topic.startsWith("Başvuru/") && <h3>Yeni Program Başvurusu</h3>}
              <strong>{item.message}</strong>
              <small>{date(item.createdAt, true)}</small>
              <Link
                className="link"
                to={destination(home, item.topic)}
                aria-disabled={busy}
                onClick={(event) => {
                  event.preventDefault();
                  if (busy) return;
                  const target = destination(home,item.topic);
                  if (!item.readAt) void mark(item.id,target);
                  else { close(); navigate(target); }
                }}
              >
                {item.topic.startsWith("Başvuru/") ? "Başvuruyu incele" : item.topic.split("/")[0]+" sayfasına git"}
              </Link>
              {item.readAt ? (
                <span>Okundu · {date(item.readAt, true)}</span>
              ) : (
                <button
                  disabled={busy}
                  className="btn"
                  onClick={() => mark(item.id)}
                >
                  Okundu Olarak İşaretle
                </button>
              )}
            </article>
          ))}
          {(page > 1 || items[0]?.total > 15) && (
            <div className="portal-line">
              <button
                className="btn"
                disabled={busy || page === 1}
                onClick={() => go(page - 1)}
              >
                Önceki
              </button>
              <span>Sayfa {page}</span>
              <button
                className="btn"
                disabled={busy || page * 15 >= (items[0]?.total ?? 0)}
                onClick={() => go(page + 1)}
              >
                Sonraki
              </button>
            </div>
          )}
        </div>
      )}
    </Modal>
  );
}

export function Notifications({
  beforeOpen,
  home,
  read,
}: {
  beforeOpen?: () => void;
  home: string;
  read: Reader;
}) {
  const [open, show] = useState(false);
  const [unread, count] = useState<number>();
  useEffect(() => {
    const c = new AbortController();
    read<{ unread: number }>("/session", c.signal)
      .then((s) => {
        if (!c.signal.aborted) count(s.unread);
      })
      .catch(() => {
        if (!c.signal.aborted) count(undefined);
      });
    return () => c.abort();
  }, [read]);
  return (
    <>
      <button
        className="icon-btn bell"
        aria-label="Bildirimler"
        aria-description={
          unread === undefined ? undefined : unread + " okunmamış bildirim"
        }
        aria-haspopup="dialog"
        onClick={() => {
          beforeOpen?.();
          show(true);
        }}
      >
        <Bell size={20} aria-hidden />
        {!!unread && <b aria-hidden>{unread > 99 ? "99+" : unread}</b>}
      </button>
      {open && (
        <Inbox
          close={() => show(false)}
          home={home}
          count={count}
          read={read}
        />
      )}
    </>
  );
}
