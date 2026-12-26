import { useState } from "react";
import { api, Modal } from "./shared";

type Slot = { bedId: number; version: string; label: string; state: string };
type Props = {
  room: { id: number; version: string; number: string };
  beds: Slot[];
  addOne?: boolean;
  slot?: Slot;
  refresh: () => void;
};

export function CapacityEditor(props: Props) {
  const [snapshot, setSnapshot] = useState<Props>();
  const [message, setMessage] = useState("");
  return (
    <>
      <button
        className="btn"
        onClick={() => {
          setSnapshot(props);
          setMessage("");
        }}
      >
        {props.addOne ? "Yatak Ekle" : props.slot ? "Yatak Durumunu Düzenle" : "Oda Kapasitesini Düzenle"}
      </button>
      {message && <span role="status">{message}</span>}
      {snapshot && (
        <Editor
          {...snapshot}
          close={() => setSnapshot(undefined)}
          saved={() => {
            setSnapshot(undefined);
            setMessage("Oda kapasitesi ve yatak durumu güncellendi.");
            props.refresh();
          }}
        />
      )}
    </>
  );
}

function Editor({
  room,
  beds,
  slot,
  addOne,
  close,
  saved,
}: Props & { close: () => void; saved: () => void }) {
  const current = beds.filter((b) => b.state !== "Kaldırıldı");
  const expected = current.length;
  const [value, setValue] = useState(String(expected + (addOne ? 1 : 0)));
  const [reason, setReason] = useState("");
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);
  const target = /^\d+$/.test(value) ? Number(value) : -1;
  const valid = target >= 0 && Math.abs(target - expected) <= 500;
  const count = Math.max(0, expected - target);
  const selection = current
    .filter((b) => b.state === "Boş" || b.state === "Bakımda")
    .sort((a, b) => b.bedId - a.bedId)
    .slice(0, count);
  async function save(bed?: Slot) {
    if (busy) return;
    setBusy(true);
    setError("");
    try {
      await api("/building/capacity", {
        roomId: room.id,
        roomVersion: room.version,
        expected,
        target,
        selection: (bed ? [bed] : selection).map((b) => ({
          id: b.bedId,
          version: b.version,
        })),
        maintenance: bed ? bed.state === "Boş" : null,
        reason: count ? reason.trim() : null,
      });
      saved();
    } catch (e) {
      setError(e instanceof Error ? e.message : "İşlem tamamlanamadı.");
      setBusy(false);
    }
  }
  return (
    <Modal title={addOne ? "Yatak Ekle" : slot ? slot.label : "Oda Kapasitesini Düzenle"} close={() => !busy && close()}>
      <div className="stack">
        <p>
          Oda {room.number} · Kapasite {expected} · Dolu{" "}
          {current.filter((b) => b.state === "Dolu").length} · Bakımda{" "}
          {current.filter((b) => b.state === "Bakımda").length}
        </p>
        <label className="field">
          Yeni kapasite
          <input
            readOnly={!!slot || addOne}
            inputMode="numeric"
            value={value}
            disabled={busy}
            onChange={(e) => setValue(e.target.value)}
          />
        </label>
        {!valid ? (
          <p role="alert">
            Sıfır veya daha büyük bir tam sayı girin. Bir işlemde en fazla 500
            yatak değiştirilebilir.
          </p>
        ) : target > expected ? (
          <p>{target - expected} yatak benzersiz kodlarla eklenecek.</p>
        ) : count ? (
          selection.length !== count ? (
            <p role="alert">Dolu yataklar kaldırılamaz.</p>
          ) : (
            <>
              <p>
                Kalıcı olarak kaldırılacak yataklar:{" "}
                {selection.map((b) => b.label).join(", ")}. Geçmiş kayıtlar
                korunur.
              </p>
              <label className="field">
                Kaldırma gerekçesi
                <input
                  disabled={busy}
                  maxLength={240}
                  value={reason}
                  onChange={(e) => setReason(e.target.value)}
                />
              </label>
            </>
          )
        ) : (
          current
            .filter((b) => (!slot || b.bedId===slot.bedId) && (b.state === "Boş" || b.state === "Bakımda"))
            .map((b) => (
              <div className="portal-line" key={b.bedId}>
                {b.label}
                <button className="btn" disabled={busy} onClick={() => save(b)}>
                  {b.state === "Boş" ? "Bakıma al" : "Hizmete aç"}
                </button>
              </div>
            ))
        )}
        {error && <p role="alert">{error}</p>}
        <div className="toolbar">
          <button className="btn" disabled={busy} onClick={close}>
            Vazgeç
          </button>
          {target !== expected && (
            <button
              className="btn primary"
              disabled={
                busy ||
                !valid ||
                selection.length !== count ||
                (!!count && !reason.trim())
              }
              onClick={() => save()}
            >
              {count ? "Kaldırmayı onayla" : addOne ? "Yatağı ekle" : "Yatakları ekle"}
            </button>
          )}
        </div>
      </div>
    </Modal>
  );
}
