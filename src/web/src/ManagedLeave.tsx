import { useState } from "react";
import { api, date, Modal } from "./shared";
import { CalendarField } from "./CalendarField";
import { useLeavePolicy } from "./useLeavePolicy";

type Draft = {
  id: number;
  version: string;
  reason: string;
  startAt: string;
  endAt: string;
  stayId?: number;
};
type Props = {
  name: string;
  placementId?: number;
  draft?: Draft;
  done: (message: string) => void;
};
export function ManagedLeave(props: Props) {
  const [rows, set] = useState<Draft[]>();
  const [loading, wait] = useState(false);
  const [error, fail] = useState("");
  async function open() {
    wait(true);
    fail("");
    try {
      set(
        props.placementId
          ? await api<Draft[]>(
              "/building/drafts?placementId=" + props.placementId,
            )
          : [],
      );
    } catch (e) {
      fail((e as Error).message);
    } finally {
      wait(false);
    }
  }
  return (
    <>
      <button className="btn" disabled={loading} onClick={open}>
        {props.draft ? "Taslağı düzenle" : "İzin talebi"}
      </button>
      {error && <span role="alert">{error}</span>}
      {rows && <Editor {...props} rows={rows} close={() => set(undefined)} />}
    </>
  );
}
function Editor({
  name,
  placementId,
  draft,
  rows,
  done,
  close,
}: Props & { rows: Draft[]; close: () => void }) {
  const [selected, pick] = useState(draft);
  const [start, from] = useState(draft?.startAt.slice(0, 16) ?? "");
  const [end, until] = useState(draft?.endAt.slice(0, 16) ?? "");
  const [reason, explain] = useState(draft?.reason ?? "");
  const [busy, wait] = useState(false);
  const [error, fail] = useState("");
  const policy = useLeavePolicy(true, start, end);
  function select(row?: Draft) {
    pick(row);
    from(row?.startAt.slice(0, 16) ?? "");
    until(row?.endAt.slice(0, 16) ?? "");
    explain(row?.reason ?? "");
    fail("");
  }
  async function save(action: string) {
    if (busy) return;
    if (
      action !== "İptal" &&
      (!start || !end || !reason.trim() || policy.issue)
    ) {
      fail(policy.issue || "Tarihleri ve gerekçeyi doldurun.");
      return;
    }
    wait(true);
    fail("");
    try {
      await api("/managed-leaves", {
        action,
        placementId,
        stayId: draft?.stayId,
        id: selected?.id,
        version: selected?.version,
        ...(action === "İptal" ? {} : { startAt: start, endAt: end, reason }),
      });
      close();
      done(
        action === "Gönder"
          ? "İzin onaya gönderildi."
          : action === "İptal"
            ? "Taslak iptal edildi."
            : "Taslak kaydedildi.",
      );
    } catch (e) {
      fail((e as Error).message);
      wait(false);
    }
  }
  return (
    <Modal title="İzin talebi" close={() => !busy && close()}>
      <div className="stack">
        <strong>{name}</strong>
        {!!rows.length && (
          <label className="field">
            Taslaklarım
            <select
              disabled={busy}
              value={selected?.id ?? ""}
              onChange={(e) =>
                select(rows.find((r) => r.id === Number(e.target.value)))
              }
            >
              <option value="">Yeni talep</option>
              {rows.map((r) => (
                <option key={r.id} value={r.id}>
                  #{r.id} · {date(r.startAt, true)} · {r.reason}
                </option>
              ))}
            </select>
          </label>
        )}
        <p>{policy.hint}</p>
        <fieldset className="stack" key={selected?.id ?? 0} disabled={busy}>
          <CalendarField
            kind="time"
            label="Başlangıç"
            initial={start}
            onChange={from}
            min={policy.min}
          />
          <CalendarField
            kind="time"
            label="Bitiş"
            initial={end}
            onChange={until}
            min={policy.min}
          />
          <label className="field">
            Gerekçe
            <textarea
              maxLength={240}
              value={reason}
              onChange={(e) => explain(e.target.value)}
            />
          </label>
        </fieldset>
        {(policy.issue || error) && <p role="alert">{policy.issue || error}</p>}
        <div className="toolbar">
          <button className="btn" disabled={busy} onClick={close}>
            Vazgeç
          </button>
          {selected && (
            <button
              className="btn danger"
              disabled={busy}
              onClick={() => save("İptal")}
            >
              Taslağı iptal et
            </button>
          )}
          <button
            className="btn"
            disabled={busy}
            onClick={() => save("Taslak")}
          >
            Taslak Olarak Kaydet
          </button>
          <button
            className="btn primary"
            disabled={busy}
            onClick={() => save("Gönder")}
          >
            Onaya Gönder
          </button>
        </div>
      </div>
    </Modal>
  );
}
