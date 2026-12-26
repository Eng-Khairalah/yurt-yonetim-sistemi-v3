import { useEffect, useState, type FormEvent } from "react";
import { api, Loading, Title } from "./shared";
import "./accounts.css";

type Policy = { admissionFee: number; dueDays: number; maxLeaveDays: number; version: string };
const url = "/residence-policy";

export function PolicySettings() {
  const [policy, set] = useState<Policy>();
  const [busy, wait] = useState(false);
  const [error, fail] = useState("");
  const [saved, confirm] = useState(false);
  const [reload, refresh] = useState(0);
  useEffect(() => {
    const c = new AbortController();
    api<Policy>(url, undefined, c.signal).then(p => {
      if (!c.signal.aborted) set(p);
    }).catch(e => { if (!c.signal.aborted) fail(e.message); });
    return () => c.abort();
  }, [reload]);

  async function save(e: FormEvent<HTMLFormElement>) {
    e.preventDefault();
    if (!policy || busy) return;
    const fields = new FormData(e.currentTarget);
    const read = (key: string) => String(fields.get(key) ?? "").trim();
    const fee = read("fee").replace(",", ".");
    const due = read("due"), leave = read("leave");
    confirm(false);
    if (!/^\d{1,10}(\.\d{1,2})?$/.test(fee) || Number(fee) <= 0)
      return fail("Sıfırdan büyük, en fazla iki ondalık basamaklı ücret girin.");
    if (!/^\d{1,3}$/.test(due) || Number(due) > 365)
      return fail("Vade 0 ile 365 gün arasında olmalıdır.");
    if (!/^\d{1,3}$/.test(leave) || Number(leave) < 1 || Number(leave) > 365)
      return fail("İzin süresi 1 ile 365 gün arasında olmalıdır.");
    wait(true);
    fail("");
    try {
      set(await api<Policy>(url, {
        admissionFee: Number(fee), dueDays: Number(due),
        maxLeaveDays: Number(leave), version: policy.version,
      }));
      confirm(true);
    } catch (ex) { fail((ex as Error).message); }
    finally { wait(false); }
  }

  return <div className="stack">
    <Title title="Yurt Ayarları" />
    <section className="panel account-panel stack">
      <h2>Kabul ücreti ve izin süresi</h2>
      <p>Yeni konaklamalarda giriş ayı için bir kez Yurt ücreti oluşur. Mevcut borçlar değişmez. Vade, giriş tarihinden itibaren hesaplanır.</p>
      {!policy && !error && <Loading />}
      {policy && <form key={policy.version} className="stack" onSubmit={save} onChange={() => confirm(false)} noValidate>
        <label className="field">Kabul ücreti (₺)
          <input name="fee" inputMode="decimal" required disabled={busy} defaultValue={policy.admissionFee.toFixed(2).replace(".", ",")} />
        </label>
        <label className="field">Vade (gün)
          <input name="due" inputMode="numeric" required disabled={busy} defaultValue={policy.dueDays} />
        </label>
        <label className="field">Azami izin süresi (gün)
          <input name="leave" inputMode="numeric" required disabled={busy} defaultValue={policy.maxLeaveDays} />
        </label>
        <button className="btn primary" disabled={busy}>Ayarları kaydet</button>
      </form>}
      {saved && <p role="status">Ayarlar kaydedildi.</p>}
      {error && <><p role="alert" className="error">{error}</p>
        <button className="btn" disabled={busy} onClick={() => {
          fail(""); set(undefined); refresh(n => n+1);
        }}>Güncel ayarları yükle</button></>}
    </section>
  </div>;
}
