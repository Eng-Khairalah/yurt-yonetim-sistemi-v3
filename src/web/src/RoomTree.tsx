import { useEffect, useState } from "react";
import { Link } from "react-router-dom";
import { api, useApp } from "./shared";
import type { Room, Bed, SearchPage } from "./records";

export function RoomTree() {
  const { data, revision } = useApp();
  const [block, setBlock] = useState(0);
  const [open, show] = useState(false);
  return (
    <div className="room-tree">
      <button type="button" aria-expanded={open} onClick={() => show(!open)}>
        Odalar ve Yataklar <span aria-hidden>{open ? "−" : "+"}</span>
      </button>
      {open && (
        <>
          <select
            aria-label="Bina seç"
            value={block}
            onChange={(e) => setBlock(Number(e.target.value))}
          >
            <option value={0}>Bina seçin</option>
            {data.blocks.map((b) => (
              <option key={b.id} value={b.id}>
                {b.code} · {b.name} ({b.available} boş)
              </option>
            ))}
          </select>
          {block > 0 && <Rooms key={block} block={block} revision={revision} />}
        </>
      )}
    </div>
  );
}

function Rooms({ block, revision }: { block: number; revision: number }) {
  const [page, go] = useState(1);
  const [room, select] = useState(0);
  const [retry, again] = useState(0);
  const key = [block, page, revision, retry].join("/");
  const [result, set] = useState<{
    key: string;
    data?: SearchPage<Room>;
    error?: string;
  }>();
  useEffect(() => {
    const c = new AbortController();
    api<SearchPage<Room>>(
      "/rooms/search",
      { blockId: block, page, pageSize: 20, sort: "label" },
      c.signal,
    )
      .then((data) => {
        if (!c.signal.aborted) set({ key, data });
      })
      .catch((e) => {
        if (!c.signal.aborted) set({ key, error: e.message });
      });
    return () => c.abort();
  }, [block, key, page]);
  if (result?.key !== key)
    return <small role="status">Odalar yükleniyor…</small>;
  if (!result.data)
    return (
      <>
        <small role="alert">{result.error}</small>
        <button onClick={() => again(retry + 1)}>Yeniden dene</button>
      </>
    );
  const { items, total, pageSize } = result.data;
  const current = items.find((r) => r.id === room);
  function change(next: number) {
    select(0);
    go(next);
  }
  return (
    <>
      {items.length ? (
        <select
          aria-label="Oda seç"
          value={current?.id ?? 0}
          onChange={(e) => select(Number(e.target.value))}
        >
          <option value={0}>Oda seçin</option>
          {items.map((r) => (
            <option key={r.id} value={r.id}>
              {r.number} · {r.enabled ? r.available + " boş" : "Kapalı"}
            </option>
          ))}
        </select>
      ) : (
        <small>Oda bulunamadı.</small>
      )}
      {total > pageSize && (
        <div className="room-pages">
          <button
            aria-label="Önceki odalar"
            disabled={page === 1}
            onClick={() => change(page - 1)}
          >
            ‹
          </button>
          {page} / {Math.ceil(total / pageSize)}
          <button
            aria-label="Sonraki odalar"
            disabled={page * pageSize >= total}
            onClick={() => change(page + 1)}
          >
            ›
          </button>
        </div>
      )}
      {current && <Beds key={current.id} room={current} />}
    </>
  );
}

function Beds({ room }: { room: Room }) {
  const {
    sync: { read },
  } = useApp();
  const [attempt, retry] = useState(0);
  const [result, set] = useState<{ beds?: Bed[]; error?: string }>({});
  useEffect(() => {
    const c = new AbortController();
    read<Bed[]>("/beds?roomId=" + room.id, c.signal)
      .then((beds) => {
        if (!c.signal.aborted) set({ beds });
      })
      .catch((e) => {
        if (!c.signal.aborted) set({ error: e.message });
      });
    return () => c.abort();
  }, [room.id, read, attempt]);
  return (
    <>
      <Link to={"/odalar/" + room.id}>{room.label} odasını aç</Link>
      {result.error ? (
        <>
          <small role="alert">{result.error}</small>
          <button onClick={() => retry(attempt + 1)}>Yeniden dene</button>
        </>
      ) : !result.beds ? (
        <small role="status">Yataklar yükleniyor…</small>
      ) : !result.beds.length ? (
        <small>Yatak tanımlanmadı.</small>
      ) : (
        result.beds.map((b) => (
          <small key={b.id}>
            {b.bedCode} · {b.state}
          </small>
        ))
      )}
    </>
  );
}
