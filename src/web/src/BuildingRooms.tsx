import { CapacityEditor } from "./CapacityEditor";
import { useEffect, useState } from "react";
import { api, Failure, Loading, Status } from "./shared";

type Room = { version: string; id: number; number: string; enabled: boolean; total: number };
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
  const current = result?.key === key ? result : undefined;
  const rooms = current?.data?.rooms;
  return (
    <section className="panel stack">
      <h2>Odalar ve yataklar</h2>
      <p>Yalnızca kendi binanızdaki etkin odaların kapasitesini ve bakım durumunu değiştirebilirsiniz.</p>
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
              {room.enabled ? <CapacityEditor room={room} beds={current.data?.beds.filter(b => b.roomId === room.id) ?? []} refresh={refresh} /> : <span>Oda kapalı</span>}
            </div>
            {current.data?.beds
              .filter((b) => b.roomId === room.id)
              .map((b) => (
                <div className="portal-line" key={b.bedId}>
                  <strong>{b.label}</strong>
                  <Status value={b.state} />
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
    </section>
  );
}
