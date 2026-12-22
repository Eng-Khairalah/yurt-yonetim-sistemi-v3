import { useEffect, useState, type FormEvent } from "react";
import { api, Failure, Loading, Modal, Status } from "./shared";

type Room = { id: number; number: string; enabled: boolean; total: number };
type Bed = {
  bedId: number;
  roomId: number;
  label: string;
  state: string;
  version: string;
};
type Result = { rooms: Room[]; beds: Bed[] };

export function BuildingRooms({
  revision,
  refresh,
}: {
  revision: number;
  refresh: () => void;
}) {
  const [page, go] = useState(1);
  const [result, set] = useState<{
    key: string;
    data?: Result;
    error?: string;
  }>();
  const [target, open] = useState<{ room: Room; bed?: Bed }>();
  const [busy, wait] = useState(false);
  const [issue, fail] = useState("");
  const [notice, tell] = useState("");
  const key = page + "/" + revision;
  useEffect(() => {
    const c = new AbortController();
    api<Result>("/building/rooms?page=" + page, undefined, c.signal)
      .then((data) => {
        if (!c.signal.aborted) set({ key, data });
      })
      .catch((e) => {
        if (!c.signal.aborted) set({ key, error: e.message });
      });
    return () => c.abort();
  }, [key, page]);
  async function submit(e: FormEvent<HTMLFormElement>) {
    e.preventDefault();
    if (!target || busy) return;
    const value = String(new FormData(e.currentTarget).get("value")).trim();
    if (!value) {
      fail("Alan boş bırakılamaz.");
      return;
    }
    wait(true);
    fail("");
    try {
      await api("/building/beds", {
        roomId: target.room.id,
        ...(target.bed
          ? {
              bedId: target.bed.bedId,
              version: target.bed.version,
              reason: value,
            }
          : { code: value }),
      });
      tell(target.bed ? "Yatak kapasiteden kaldırıldı." : "Yatak eklendi.");
      open(undefined);
      refresh();
    } catch (e) {
      fail((e as Error).message);
    } finally {
      wait(false);
    }
  }
  const current = result?.key === key ? result : undefined;
  const rooms = current?.data?.rooms;
  return (
    <section className="panel stack">
      <h2>Odalar ve yataklar</h2>
      {notice && <p role="status">{notice}</p>}
      {current?.error ? (
        <Failure error={current.error} retry={refresh} />
      ) : !rooms ? (
        <Loading />
      ) : !rooms.length ? (
        <p>Henüz oda yok.</p>
      ) : (
        rooms.map((room) => (
          <article key={room.id}>
            <div className="portal-line">
              <h3>Oda {room.number}</h3>
              {room.enabled ? (
                <button
                  className="btn"
                  onClick={() => {
                    fail("");
                    open({ room });
                  }}
                >
                  Yatak ekle
                </button>
              ) : (
                <span>Oda kapalı</span>
              )}
            </div>
            {current.data?.beds
              .filter((b) => b.roomId === room.id)
              .map((b) => (
                <div className="portal-line" key={b.bedId}>
                  <strong>{b.label}</strong>
                  <Status value={b.state} />
                  {b.state === "Boş" && (
                    <button
                      className="btn"
                      onClick={() => {
                        fail("");
                        open({ room, bed: b });
                      }}
                    >
                      Yatağı kaldır
                    </button>
                  )}
                </div>
              ))}
          </article>
        ))
      )}
      {rooms?.length && rooms[0].total > 10 ? (
        <nav aria-label="Oda sayfaları">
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
            disabled={page * 10 >= rooms[0].total}
            onClick={() => go(page + 1)}
          >
            Sonraki
          </button>
        </nav>
      ) : null}
      {target && (
        <Modal
          title={target.bed ? "Yatağı kaldır" : "Yatak ekle"}
          close={() => {
            if (!busy) open(undefined);
          }}
        >
          <form className="account-editor" onSubmit={submit}>
            <strong>{target.bed?.label ?? "Oda " + target.room.number}</strong>
            {target.bed && (
              <p>
                Bu yatak kalıcı olarak kapasiteden kaldırılır. Geçmiş kayıtlar
                korunur.
              </p>
            )}
            <label className="field">
              {target.bed ? "Kaldırma gerekçesi" : "Yatak kodu"}
              <input name="value" required maxLength={target.bed ? 240 : 12} />
            </label>
            {issue && <p role="alert">{issue}</p>}
            <div className="toolbar">
              <button
                type="button"
                className="btn"
                disabled={busy}
                onClick={() => open(undefined)}
              >
                Vazgeç
              </button>
              <button className="btn primary" disabled={busy}>
                {target.bed ? "Kaldırmayı onayla" : "Kaydet"}
              </button>
            </div>
          </form>
        </Modal>
      )}
    </section>
  );
}
