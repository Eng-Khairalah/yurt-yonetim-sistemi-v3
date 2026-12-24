import { useCallback, useEffect, useRef, useState } from "react";
import { api, money, date, useApp, ApiFailure } from "./shared";

type Intent = {
  requestKey: string;
  chargeId: number;
  amount: number;
  mode: "Personel" | "Demo";
  createdAt: string;
  expired: boolean;
  paymentId: number | null;
};
export type Installment = {
  chargeId: number;
  amount: string;
  requestKey: string;
};
const intents = "/payment-intents";

// Önce sunucuya bağlı istek, sonra mali kayıt. Başarılı yanıt yoksa
// kullanıcıya sonucu göstermek için istek sunucuda açık kalır.
export async function collect(payment: Installment) {
  const prepared = await api<Intent>(intents, payment);
  if (
    prepared.requestKey !== payment.requestKey ||
    prepared.chargeId !== payment.chargeId ||
    prepared.amount !== Number(payment.amount) ||
    prepared.paymentId ||
    prepared.expired
  )
    throw new ApiFailure(
      "Açık ödeme isteğini kontrol edin.",
      409,
      "payment_intent",
    );
  const receipt = await api<{ id: number }>("/payments", payment);
  // Makbuz geldikten sonra yalnız teslim bildirimi başarısız olabilir.
  // Açık kalan bildirimi sonraki sorgu bulur. Formu tekrar tahsilata açma.
  try {
    await api(intents + "/" + payment.requestKey + "/acknowledge", {});
  } catch (error) {
    if (!(error instanceof ApiFailure)) throw error;
  }
  return receipt.id;
}

type RecoveryProps = {
  mandatory?: boolean;
  onDone?: () => void;
  onClose?: () => void;
};
export function PaymentRecovery(props: RecoveryProps) {
  const { refresh, toast } = useApp();
  return <Recovery {...props} refresh={refresh} toast={toast} />;
}
export function Recovery({
  refresh,
  toast,
  prefix = "",
  onBlocked,
  mandatory = false,
  onDone,
  onClose,
}: RecoveryProps & {
  refresh: () => void;
  toast: (s: string) => void;
  prefix?: string;
  onBlocked?: (b: boolean) => void;
}) {
  const intents = prefix + "/payment-intents";
  const [item, setItem] = useState<Intent>();
  const [problem, setProblem] = useState("");
  const [checking, setChecking] = useState(true);
  const [sending, setSending] = useState(false);
  const active = useRef(false);
  const counter = useRef(0);
  const read = useCallback(async () => {
    if (active.current) return;
    const seq = ++counter.current;
    setChecking(true);
    onBlocked?.(true);
    try {
      const current = await api<Intent | undefined>(intents + "/current");
      if (seq !== counter.current) return;
      setItem(current);
      onBlocked?.(!!current);
      setProblem("");
      if (current?.paymentId) refresh();
      if (!current && mandatory) {
        onDone?.();
      }
    } catch {
      if (seq === counter.current)
        setProblem(
          "Ödeme bilgilerine ulaşılamıyor. Yeni bir tahsilat başlatmadan önce bağlantıyı kontrol edin.",
        );
    } finally {
      if (seq === counter.current) setChecking(false);
    }
  }, [mandatory, refresh, onDone, intents, onBlocked]);
  useEffect(() => {
    void read();
    window.addEventListener("online", read);
    window.addEventListener("focus", read);
    return () => {
      ++counter.current;
      window.removeEventListener("online", read);
      window.removeEventListener("focus", read);
    };
  }, [read]);

  async function resolve(action: "retry" | "acknowledge" | "cancel") {
    if (active.current || !item) return;
    active.current = true;
    setSending(true);
    setProblem("");
    ++counter.current;
    try {
      const path = intents + "/" + item.requestKey;
      if (action === "retry") {
        const latest = await api<
          Intent & { cancelledAt: string | null; acknowledgedAt: string | null }
        >(path);
        if (
          !latest.paymentId &&
          !latest.expired &&
          !latest.cancelledAt &&
          !latest.acknowledgedAt
        ) {
          await api(prefix + "/payments", {
            requestKey: item.requestKey,
            chargeId: item.chargeId,
            amount: item.amount.toFixed(2),
          });
        }
      } else {
        await api(path + "/" + action, {});
        toast(
          action === "cancel"
            ? "Ödeme isteği iptal edildi."
            : "Makbuz kontrol edildi.",
        );
        refresh();
        setItem(undefined);
        onBlocked?.(false);
        onClose?.();
        return;
      }
    } catch (err) {
      if (err instanceof ApiFailure && err.code === "amount") {
        toast(
          "Bakiye değişti. Ödenmemiş isteği iptal edip ücreti kontrol edin.",
        );
      }
    } finally {
      active.current = false;
      setSending(false);
    }
    await read();
  }

  if (!item && !problem && (!mandatory || (prefix && !checking))) return null;
  return (
    <section
      className="panel stack payment-recovery"
      aria-label="Bekleyen ödeme"
      aria-live="polite"
    >
      <strong>
        {checking || sending
          ? "Ödeme sonucu kontrol ediliyor"
          : item?.paymentId
            ? "Ödeme kaydedildi"
            : "Bekleyen ödeme"}
      </strong>
      {problem ? (
        <>
          <p role="alert">{problem}</p>
          <button
            type="button"
            className="btn"
            disabled={checking}
            onClick={read}
          >
            Sonucu kontrol et
          </button>
        </>
      ) : (
        item && (
          <>
            <div>
              Tahakkuk #{item.chargeId} · {money(item.amount)} ·{" "}
              {date(item.createdAt, true)}
            </div>
            {item.mode === "Demo" && (
              <p>Deneme ödemesi — gerçek para çekilmez</p>
            )}
            {item.paymentId ? (
              <p>
                Makbuz #{item.paymentId} · Bu ödeme için tekrar işlem yapmayın.
              </p>
            ) : (
              <p>
                {item.expired
                  ? "İsteğin süresi doldu. Tahsilat yapılmadı."
                  : "Henüz makbuz yok. Tekrar denerseniz aynı istek kullanılacak."}
              </p>
            )}
            <div className="toolbar">
              {item.paymentId ? (
                <button
                  className="btn primary"
                  type="button"
                  disabled={checking || sending}
                  onClick={() => resolve("acknowledge")}
                >
                  Makbuzu gördüm
                </button>
              ) : (
                <>
                  {!item.expired && (
                    <button
                      className="btn primary"
                      type="button"
                      disabled={checking || sending}
                      onClick={() => resolve("retry")}
                    >
                      Aynı ödemeyi tekrar dene
                    </button>
                  )}
                  <button
                    className="btn"
                    type="button"
                    disabled={checking || sending}
                    onClick={() => resolve("cancel")}
                  >
                    İsteği iptal et
                  </button>
                </>
              )}
            </div>
          </>
        )
      )}
    </section>
  );
}
