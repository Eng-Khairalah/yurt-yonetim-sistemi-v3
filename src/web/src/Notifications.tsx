import { useEffect, useState } from "react";
import { Bell } from "lucide-react";
import { api, date, Empty, Failure, Loading, Modal } from "./shared";

type Notice = {
  id: number;
  message: string;
  createdAt: string;
  readAt: string | null;
  unread: number;
  total: number;
};

function Inbox({ close }: { close: () => void }) {
  const [page, go] = useState(1);
  const [rev, reload] = useState(0);
  const [items, set] = useState<Notice[]>();
  const [error, fail] = useState("");
  const [busy, wait] = useState(false);
  useEffect(() => {
    const c = new AbortController();
    set(undefined);
    fail("");
    api<{ items: Notice[] }>("/notifications?page=" + page, undefined, c.signal)
      .then((r) => {
        if (!c.signal.aborted) set(r.items);
      })
      .catch((e) => {
        if (!c.signal.aborted) fail(e.message);
      });
    return () => c.abort();
  }, [page, rev]);
  const retry = () => reload((r) => r + 1);
  async function mark(id: number) {
    wait(true);
    try {
      await api("/notifications/" + id + "/read", {});
      retry();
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
        <div className="stack">
          <div className="portal-line">
            <strong role="status">
              {items[0]?.unread ?? 0} okunmamış bildirim
            </strong>
            <button className="btn" disabled={busy} onClick={retry}>
              Yenile
            </button>
          </div>
          {!items.length && <Empty text="Henüz bildiriminiz yok." />}
          {items.map((item) => (
            <article key={item.id} className="panel stack">
              <strong>{item.message}</strong>
              <small>{date(item.createdAt, true)}</small>
              {item.readAt ? (
                <span>Okundu · {date(item.readAt, true)}</span>
              ) : (
                <button
                  disabled={busy}
                  className="btn"
                  onClick={() => mark(item.id)}
                >
                  Okundu işaretle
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

export function Notifications({ beforeOpen }: { beforeOpen?: () => void }) {
  const [open, show] = useState(false);
  return (
    <>
      <button
        className="icon-btn"
        aria-label="Bildirimler"
        aria-haspopup="dialog"
        onClick={() => {
          beforeOpen?.();
          show(true);
        }}
      >
        <Bell size={20} aria-hidden />
      </button>
      {open && <Inbox close={() => show(false)} />}
    </>
  );
}
