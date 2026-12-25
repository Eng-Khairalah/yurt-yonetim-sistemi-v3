import { useState } from "react";
import { useNavigate } from "react-router-dom";
import { api, Modal, useApp } from "./shared";

type Target = { kind: "Block" | "Room"; record: { id: number; version: string }; label: string };

export function RemoveRecord(props: Target) {
  const [target, select] = useState<Target>();
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);
  const { refresh, toast } = useApp();
  const navigate = useNavigate();
  const title = props.kind === "Room" ? "Odayı Sil" : "Binayı Sil";
  async function confirm(item: Target) {
    if (busy) return;
    setBusy(true);
    try {
      await api("/locations/remove", { kind: item.kind, id: item.record.id, version: item.record.version });
      select(undefined);
      toast(item.label + " silindi.");
      if (item.kind === "Room") navigate("/odalar", { replace: true });
      refresh();
    } catch (e) {
      setError(e instanceof Error ? e.message : "Kayıt silinemedi.");
    } finally {
      setBusy(false);
    }
  }
  return <>
    <button className="btn" onClick={() => { select(props); setError(""); }}>{title}</button>
    {target && <Modal title={title} close={() => !busy && select(undefined)}>
      <div className="stack">
        <strong>{target.label}</strong>
        <p>Bu işlem geri alınamaz. {target.kind === "Room"
          ? "Yatak veya yerleşim kaydı olan odalar silinemez."
          : "Oda, görev, hesap veya geçmiş kaydı bulunan binalar silinemez."}</p>
        {error && <p role="alert">{error}</p>}
        <div className="toolbar">
          <button data-autofocus className="btn" disabled={busy} onClick={() => select(undefined)}>Vazgeç</button>
          <button className="btn primary" disabled={busy} onClick={() => confirm(target)}>Silmeyi onayla</button>
        </div>
      </div>
    </Modal>}
  </>;
}
