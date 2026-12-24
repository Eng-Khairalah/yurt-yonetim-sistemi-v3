import {Receipt, paymentDate} from "./Receipt";
import { useEffect, useRef, useState, type FormEvent } from "react";
import { api, date, money, Failure, Loading, Modal } from "./shared";
import { Recovery } from "./PaymentRecovery";

type Bill = {
  chargeId: number;
  name: string;
  dueDate: string;
  amount: number;
  balance: number;
};
type Ledger = {
  summary: { demo: boolean; total: number };
  charges: Bill[];
  receipts: {
    id: number;
    chargeId: number;
    paidAt: string;
    amount: number;
    reversedAt: string | null;
    paymentMode: string;
  }[];
};
const warning = "Deneme ödemesi — gerçek para çekilmez";

export function StudentLedger({
  student,
  revision,
  refresh,
}: {
  student: string;
  revision: number;
  refresh: () => void;
}) {
  const [page, go] = useState(1);
  const [result, set] = useState<{
    key: string;
    data?: Ledger;
    error?: string;
  }>();
  const [bill, choose] = useState<Bill>();
  const [blocked, block] = useState(true);
  const [attempt, retry] = useState(0);
  const [message, tell] = useState("");
  const [busy, wait] = useState(false);
  const lock = useRef(false);
  const key = page + "/" + revision;
  useEffect(() => {
    const c = new AbortController();
    api<Ledger>("/student/ledger?page=" + page, undefined, c.signal)
      .then((data) => {
        if (!c.signal.aborted) set({ key, data });
      })
      .catch((e) => {
        if (!c.signal.aborted) set({ key, error: e.message });
      });
    return () => c.abort();
  }, [key, page]);
  const ledger = result?.key === key ? result.data : undefined;
  const current = ledger?.charges.find((r) => r.chargeId === bill?.chargeId);
  async function submit(e: FormEvent<HTMLFormElement>) {
    e.preventDefault();
    if (lock.current || blocked || !bill || current?.balance !== bill.balance)
      return;
    const amount = String(new FormData(e.currentTarget).get("amount"))
      .trim()
      .replace(",", ".");
    if (
      !/^\d+(\.\d{1,2})?$/.test(amount) ||
      Number(amount) <= 0 ||
      Number(amount) > bill.balance
    ) {
      tell("Kalan borcu aşmayan pozitif bir tutar girin.");
      return;
    }
    lock.current = true;
    wait(true);
    tell("");
    try {
      const data = {
        chargeId: bill.chargeId,
        amount,
        requestKey: crypto.randomUUID(),
      };
      const prepared = await api<{
        paymentId: number | null;
        expired: boolean;
      }>("/student/payment-intents", data);
      if (!prepared.paymentId && !prepared.expired)
        await api("/student/payments", data);
    } catch (e) {
      tell((e as Error).message);
    } finally {
      lock.current = false;
      choose(undefined);
      wait(false);
      block(true);
      retry(attempt + 1);
      refresh();
    }
  }
  return (
    <section className="panel stack">
      <h2>Ücretlerim</h2>
      <Recovery
        key={attempt}
        prefix="/student"
        refresh={refresh}
        toast={tell}
        onBlocked={block}
        mandatory
      />
      {message && !bill && <p role="status">{message}</p>}
      {result?.key === key && result.error ? (
        <Failure error={result.error} retry={refresh} />
      ) : !ledger ? (
        <Loading />
      ) : (
        <>
          {!ledger.charges.length && <p>Henüz tahakkuk yok.</p>}
          {ledger.receipts.length>0 && <h3>Ödeme geçmişi ve tahakkuklar</h3>}
          {ledger.charges.map((r) => (
            <div key={r.chargeId}>
              <div className="portal-line">
                <strong>
                  {r.name} #{r.chargeId}
                </strong>
                <span>Vade {date(r.dueDate)}</span>
                <span>Kalan {money(r.balance)}</span>
                {ledger.summary.demo && r.balance > 0 && !blocked && (
                  <button
                    className="btn primary"
                    onClick={() => {
                      tell("");
                      choose(r);
                    }}
                  >
                    Deneme ödemesi yap
                  </button>
                )}
              </div>
              {ledger.receipts
                .filter((p) => p.chargeId === r.chargeId)
                .map((p) => (
                  <p key={p.id}>
                    <Receipt payment={p} student={student}/> · {paymentDate(p.paidAt)} · {money(p.amount)}{" "}
                    ·{" "}
                    {p.paymentMode === "Demo" ? warning : "Personel tahsilatı"}{" "}
                    {p.reversedAt && "· İptal edildi"}
                  </p>
                ))}
            </div>
          ))}
          {ledger.summary.total > 20 && (
            <nav>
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
                disabled={page * 20 >= ledger.summary.total}
                onClick={() => go(page + 1)}
              >
                Sonraki
              </button>
            </nav>
          )}
        </>
      )}
      {bill && (
        <Modal
          title="Deneme ödemesi"
          close={() => {
            if (!busy) choose(undefined);
          }}
        >
          <form className="account-editor" onSubmit={submit}>
            <strong>{warning}</strong>
            <p>
              {bill.name} #{bill.chargeId} · Kalan {money(bill.balance)}
            </p>
            <label className="field">
              Tutar (TL)
              <input
                name="amount"
                inputMode="decimal"
                autoComplete="off"
                required
                maxLength={14}
              />
            </label>
            {message && <p role="alert">{message}</p>}
            {ledger && current?.balance !== bill.balance && (
              <p role="alert">Bakiye değişti. Formu yeniden açın.</p>
            )}
            <button
              className="btn primary"
              disabled={busy || blocked || current?.balance !== bill.balance}
            >
              Deneme ödemesini onayla
            </button>
          </form>
        </Modal>
      )}
    </section>
  );
}
