import { useState } from "react";
import {
  ArrowRight,
  BedSingle,
  CircleUserRound,
  Wrench,
  Check,
} from "lucide-react";
import { locationSearch, roomLabel } from "./location";
import type { BedChoice } from "./records";
export function BedChooser({
  beds,
  current,
  chosen,
  select,
}: {
  beds: BedChoice[];
  current?: string | null;
  chosen?: BedChoice;
  select: (bed: BedChoice) => void;
}) {
  const [block, setBlock] = useState<number>(chosen?.blockId ?? 0);
  const [room, setRoom] = useState<number>(chosen?.roomId ?? 0);
  const [q, setQ] = useState("");
  const blocks = [
    ...new Map(beds.map((b) => [b.blockId, b.blockCode])).entries(),
  ];
  const building = beds.filter((b) => !block || b.blockId === block);
  const rooms = [
    ...new Map(
      building.map((b) => [b.roomId, roomLabel(b.blockCode, b.roomNumber)]),
    ).entries(),
  ];
  const search = locationSearch(q);
  const visible = building.filter(
    (b) =>
      (!room || b.roomId === room) &&
      search.matches(b.blockCode, b.roomNumber, b.bedCode),
  );
  const groups = new Map<number, BedChoice[]>();
  for (const bed of visible) {
    if (!groups.has(bed.roomId)) groups.set(bed.roomId, []);
    groups.get(bed.roomId)!.push(bed);
  }
  return (
    <div className="wf-bed-picker">
      <div className="wf-comparison">
        <div>
          Mevcut yatak<strong>{current || "Atanmamış"}</strong>
        </div>
        <ArrowRight size={20} aria-hidden />
        <div>
          Yeni yatak<strong>{chosen?.label || "Seçin"}</strong>
        </div>
      </div>
      <div className="wf-bed-filters">
        <label className="field">
          Bina
          <select
            value={block}
            onChange={(e) => {
              setBlock(+e.target.value);
              setRoom(0);
            }}
          >
            <option value={0}>Tüm binalar</option>
            {blocks.map(([id, code]) => (
              <option key={id} value={id}>
                {code} Blok
              </option>
            ))}
          </select>
        </label>
        <label className="field">
          Oda
          <select value={room} onChange={(e) => setRoom(+e.target.value)}>
            <option value={0}>Tüm odalar</option>
            {rooms.map(([id, name]) => (
              <option key={id} value={id}>
                {name}
              </option>
            ))}
          </select>
        </label>
        <label className="field">
          Yatak ara
          <input
            type="search"
            value={q}
            placeholder="Oda veya yatak kodu"
            aria-describedby="bed-address-hint"
            onChange={(e) => setQ(e.target.value)}
            onKeyDown={(e) => {
              if (e.key === "Enter") e.preventDefault();
            }}
          />
        </label>
      </div>
      <small id="bed-address-hint" className="muted">
        Bina / Oda / Yatak biçimiyle tam adres arayın. Kısa kodlar birden fazla
        sonuç verebilir.
      </small>
      {!visible.length ? (
        <p className="wf-hint">
          Yatak bulunamadı. Bina, oda veya arama ölçütünü değiştirin.
        </p>
      ) : (
        <div
          className="wf-beds"
          role="region"
          aria-label="Odalar ve yataklar"
          tabIndex={0}
        >
          {[...groups].map(([id, group]) => (
            <section key={id}>
              <h3>
                {roomLabel(group[0].blockCode, group[0].roomNumber)}
                <small>
                  {group.filter((b) => b.state === "Boş").length} boş
                </small>
              </h3>
              <div>
                {group.map((b) => {
                  const free = b.state === "Boş";
                  const active = b.bedId === chosen?.bedId;
                  const Icon = active
                    ? Check
                    : free
                      ? BedSingle
                      : b.state === "Dolu"
                        ? CircleUserRound
                        : Wrench;
                  return (
                    <button
                      type="button"
                      key={b.bedId}
                      aria-pressed={active}
                      aria-label={`${b.label} · ${b.state}`}
                      disabled={!free}
                      data-state={b.state}
                      onClick={() => select(b)}
                    >
                      <Icon size={20} aria-hidden />
                      <span>
                        <strong>{b.label}</strong>
                        {b.state}
                      </span>
                    </button>
                  );
                })}
              </div>
            </section>
          ))}
        </div>
      )}
    </div>
  );
}
