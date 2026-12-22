import { date, money } from "./shared";

export type Departure = {
  stayId: number;
  moveId?: number | null;
  internetStatus?: string | null;
  studentId: number;
  placementId: number;
  bedId: number;
  blockId: number;
  label: string;
  stayBalance: number;
  balance: number;
  leaves: {
    id: number;
    version: string;
    status: string;
    startAt: string;
    endAt: string;
  }[];
  preview: string;
};

type Props = {
  review: Departure;
  confirmed: boolean;
  confirm: (value: boolean) => void;
};

export function DepartureReview({ review, confirmed, confirm }: Props) {
  return (
    <>
      <p className="wf-hint">
        Bu işlem konaklamayı kalıcı olarak kapatır. Geçici çıkış için Giriş
        Çıkış sayfasını kullanın.
      </p>
      <dl className="wf-review">
        {review.internetStatus && <div><dt>Sona erecek demo erişimi</dt><dd>{review.internetStatus}</dd></div>}
        {review.moveId && <div><dt>Kapanacak taşıma talebi</dt><dd>#{review.moveId}</dd></div>}
        <div>
          <dt>Boşalacak yatak</dt>
          <dd>{review.label}</dd>
        </div>
        <div>
          <dt>İptal edilecek izin</dt>
          <dd>{review.leaves.length}</dd>
        </div>
        <div>
          <dt>Bu konaklamanın borcu</dt>
          <dd>{money(review.stayBalance)}</dd>
        </div>
        <div>
          <dt>Ayrılış sonrası toplam borç</dt>
          <dd>{money(review.balance)}</dd>
        </div>
      </dl>
      {review.leaves.length > 0 && (
        <div className="wf-history">
          {review.leaves.map((l) => (
            <span key={l.id}>
              #{l.id} · {date(l.startAt, true)} – {date(l.endAt, true)} ·{" "}
              {l.status}
            </span>
          ))}
        </div>
      )}
      {review.stayBalance > 0 && (
        <label className="wf-check">
          <input
            type="checkbox"
            required
            checked={confirmed}
            onChange={(e) => confirm(e.target.checked)}
          />
          {money(review.stayBalance)} borcun korunacağını ve ayrılışı
          onaylıyorum.
        </label>
      )}
    </>
  );
}
