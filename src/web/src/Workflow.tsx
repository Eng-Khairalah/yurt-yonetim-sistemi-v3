import {
  useEffect,
  useRef,
  useState,
  type FormEvent,
  type ReactNode,
} from "react";
import { useBlocker } from "react-router-dom";
import {
  ArrowRight,
  BedSingle,
  Check,
  CircleCheck,
  CircleUserRound,
  Info,
  Search,
  Wrench,
} from "lucide-react";
import {
  api,
  Avatar,
  date,
  digits,
  Failure,
  Loading,
  Modal,
  money,
  useApp,
  type Action,
  type Row,
} from "./shared";
import "./workflow.css";

type Props = { kind: Action; row?: Row; close: () => void };
const labels: Record<Action, [string, string, string]> = {
  students: ["Yeni öğrenci", "Öğrenciyi kaydet", "Öğrenci kaydedildi."],
  blocks: ["Yeni bina", "Binayı kaydet", "Bina kaydedildi."],
  rooms: ["Yeni oda", "Odayı kaydet", "Oda kaydedildi."],
  beds: ["Yeni yatak", "Yatağı kaydet", "Yatak kaydedildi."],
  staff: ["Yeni personel", "Personeli kaydet", "Personel kaydedildi."],
  duties: ["Yeni görev", "Görevi kaydet", "Görev kaydedildi."],
  assignments: ["Görev ata", "Görev ata", "Görev atandı."],
  "check-in": ["Yatak ata", "Yatak ata", "Yatak atandı ve konaklama başladı."],
  transfer: ["Oda değiştir", "Oda değiştir", "Yatak değiştirildi."],
  "check-out": ["Yurttan ayrılış", "Ayrılışı onayla", "Konaklama sona erdi."],
  charges: ["Ücret oluştur", "Ücret oluştur", "Ücret oluşturuldu."],
  payments: ["Ödeme al", "Ödeme al", "Ödeme kaydedildi."],
  reverse: ["Ödemeyi iptal et", "İptali onayla", "Ödeme iptal edildi."],
  leaves: [
    "İzin talebi oluştur",
    "Taslağı kaydet",
    "İzin taslağı oluşturuldu.",
  ],
  decide: ["İzin kararı", "Kararı kaydet", "İzin durumu güncellendi."],
  "delete-draft": [
    "İzin taslağını sil",
    "Taslağı sil",
    "İzin taslağı silindi.",
  ],
  gate: ["Giriş çıkış kaydı", "Geçişi kaydet", "Kapı hareketi kaydedildi."],
};
const edits: Partial<Record<Action, string>> = {
  students: "Öğrenciyi düzenle",
  rooms: "Odayı düzenle",
  beds: "Yatağı düzenle",
  blocks: "Binayı düzenle",
  staff: "Personeli düzenle",
  duties: "Görevi düzenle",
};
const needsStudent: Action[] = [
  "check-in",
  "transfer",
  "check-out",
  "gate",
  "leaves",
  "charges",
  "payments",
];
const months = [
  "Ocak",
  "Şubat",
  "Mart",
  "Nisan",
  "Mayıs",
  "Haziran",
  "Temmuz",
  "Ağustos",
  "Eylül",
  "Ekim",
  "Kasım",
  "Aralık",
];
const pad = (n: number) => String(n).padStart(2, "0");
const amountText = (value: string) =>
  digits(value).trim().replace(/[٫,]/g, ".");
const failure = (err: unknown) =>
  err instanceof Error && !(err instanceof TypeError)
    ? err.message
    : "Bağlantı kurulamadı. İnternet bağlantınızı kontrol edip yeniden deneyin.";

function Hint({ children }: { children: ReactNode }) {
  return (
    <div className="wf-hint">
      <Info size={18} aria-hidden />
      <div>{children}</div>
    </div>
  );
}

// Önceki sonucu bir sonraki aramanın yanıtı gibi göstermemek için her isteği girdisine bağla.
function useLookup<T>(path: string, payload?: string) {
  const [attempt, setAttempt] = useState(0);
  const key = JSON.stringify([path, payload, attempt]);
  const [result, setResult] = useState<{
    key: string;
    data?: T;
    error?: string;
  }>();
  useEffect(() => {
    if (!path) return;
    const abort = new AbortController();
    const timer = window.setTimeout(
      () => {
        api<T>(path, payload ? JSON.parse(payload) : undefined, abort.signal)
          .then((data) => {
            if (!abort.signal.aborted) setResult({ key, data });
          })
          .catch((error) => {
            if (!abort.signal.aborted)
              setResult({ key, error: failure(error) });
          });
      },
      payload ? 220 : 0,
    );
    return () => {
      window.clearTimeout(timer);
      abort.abort();
    };
  }, [key, path, payload]);
  return {
    ...(result?.key === key ? result : {}),
    retry: () => setAttempt((n) => n + 1),
  };
}

function StudentSearch({
  kind,
  choose,
}: {
  kind: Action;
  choose: (student: Row) => void;
}) {
  const [q, setQ] = useState("");
  const [page, setPage] = useState(1);
  const filter =
    kind === "check-in" ? "inactive" : kind === "payments" ? "debt" : "active";
  const scope =
    filter === "inactive"
      ? "Açık konaklaması olmayanlar"
      : filter === "debt"
        ? "Borcu olanlar"
        : "Yurtta kalanlar";
  const { data, error, retry } = useLookup<{ items: Row[]; total: number }>(
    "/students/search",
    JSON.stringify({ q: digits(q.trim()), filter, page, pageSize: 6 }),
  );
  const [focus, setFocus] = useState(0);
  return (
    <div className="wf-search">
      <label className="field">
        Öğrenci ara
        <span className="wf-input">
          <Search size={18} aria-hidden />
          <input
            type="search"
            value={q}
            maxLength={150}
            placeholder="Ad, numara veya yatak"
            autoComplete="off"
            onChange={(e) => {
              setQ(e.target.value);
              setPage(1);
              setFocus(0);
            }}
            onKeyDown={(e) => {
              const items = data?.items ?? [];
              if (e.key === "Enter") {
                e.preventDefault();
                if (items[focus]) choose(items[focus]);
              }
              if (
                items.length &&
                (e.key === "ArrowDown" || e.key === "ArrowUp")
              ) {
                e.preventDefault();
                setFocus(
                  (focus + (e.key === "ArrowDown" ? 1 : -1) + items.length) %
                    items.length,
                );
              }
            }}
          />
        </span>
      </label>
      <span className="muted" aria-live="polite">
        {scope}
        {data && ` · ${data.total} öğrenci`}
      </span>
      {error ? (
        <Failure error={error} retry={retry} />
      ) : !data ? (
        <Loading />
      ) : !data.items.length ? (
        <Hint>
          {q
            ? "Eşleşme bulunamadı. Adı veya numarayı kontrol edin."
            : filter === "inactive"
              ? "Uygun öğrenci bulunamadı. Önce öğrenci kaydı oluşturun."
              : filter === "debt"
                ? "Açık borç yok. Önce ücret oluşturun."
                : "Kayıt bulunamadı. Önce yatak atayın."}
        </Hint>
      ) : (
        <div className="wf-results">
          {data.items.map((s, index) => (
            <button
              key={s.id}
              type="button"
              className={focus === index ? "wf-highlight" : ""}
              onClick={() => choose(s)}
              onFocus={() => setFocus(index)}
            >
              <Avatar name={s.name} />
              <span>
                <strong>{s.name}</strong>
                <small>{s.number}</small>
              </span>
              <span className="wf-end">
                {filter === "debt" ? money(s.balance) : s.label}
              </span>
              <ArrowRight size={17} aria-hidden />
            </button>
          ))}
        </div>
      )}
      {data && data.total > 6 && (
        <div className="wf-pages">
          <button
            type="button"
            className="btn"
            disabled={page === 1}
            onClick={() => {
              setPage(page - 1);
              setFocus(0);
            }}
          >
            Önceki
          </button>
          <span>
            {page} / {Math.ceil(data.total / 6)}
          </span>
          <button
            type="button"
            className="btn"
            disabled={page * 6 >= data.total}
            onClick={() => {
              setPage(page + 1);
              setFocus(0);
            }}
          >
            Sonraki
          </button>
        </div>
      )}
    </div>
  );
}

function BedChooser({
  beds,
  current,
  chosen,
  select,
}: {
  beds: Row[];
  current?: string;
  chosen?: Row;
  select: (bed: Row) => void;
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
      building.map((b) => [b.roomId, b.blockCode + b.roomNumber]),
    ).entries(),
  ];
  const visible = building.filter(
    (b) =>
      (!room || b.roomId === room) &&
      b.label
        .toLocaleLowerCase("tr-TR")
        .includes(digits(q.trim()).toLocaleLowerCase("tr-TR")),
  );
  const groups = new Map<number, Row[]>();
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
            onChange={(e) => setQ(e.target.value)}
            onKeyDown={(e) => {
              if (e.key === "Enter") e.preventDefault();
            }}
          />
        </label>
      </div>
      {!visible.length ? (
        <Hint>Yatak bulunamadı. Bina, oda veya arama ölçütünü değiştirin.</Hint>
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
                {group[0].blockCode}
                {group[0].roomNumber}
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

function BirthFields({
  value,
  change,
  today,
}: {
  value: Row;
  change: (field: string, next: string) => void;
  today: string;
}) {
  const year = Number(today.slice(0, 4));
  const options = [
    {
      field: "day",
      text: "Doğum günü",
      entries: Array.from({ length: 31 }, (_, i) => [pad(i + 1), pad(i + 1)]),
    },
    {
      field: "month",
      text: "Doğum ayı",
      entries: months.map((m, i) => [pad(i + 1), m]),
    },
    {
      field: "year",
      text: "Doğum yılı",
      entries: Array.from({ length: year - 1899 }, (_, i) => [
        String(year - i),
        String(year - i),
      ]),
    },
  ];
  return (
    <div className="wf-date span">
      {options.map(({ field, text, entries }) => (
        <label className="field" key={field}>
          {text}
          <select
            aria-label={text}
            name={field}
            value={value[field] || ""}
            required
            onChange={(e) => change(field, e.target.value)}
          >
            <option value="">Seçin</option>
            {entries.map(([id, label]) => (
              <option key={id} value={id}>
                {label}
              </option>
            ))}
          </select>
        </label>
      ))}
    </div>
  );
}

function RoomSearch({
  value,
  change,
}: {
  value: number;
  change: (roomId: number) => void;
}) {
  const [q, setQ] = useState("");
  const { data, error, retry } = useLookup<Row>(
    "/rooms/search",
    JSON.stringify({ page: 1, pageSize: 100, q: digits(q), sort: "label" }),
  );
  return (
    <div className="span wf-search">
      <label className="field">
        Oda ara
        <input
          type="search"
          value={q}
          placeholder="Bina veya oda"
          onChange={(e) => {
            setQ(e.target.value);
            change(0);
          }}
          maxLength={150}
        />
      </label>
      {error ? (
        <Failure error={error} retry={retry} />
      ) : !data ? (
        <Loading />
      ) : data.total === 0 ? (
        <Hint>
          Oda bulunamadı. Aramayı değiştirin veya önce bir oda oluşturun.
        </Hint>
      ) : (
        <label className="field">
          Oda
          <select
            required
            value={value || ""}
            onChange={(e) => change(+e.target.value)}
          >
            <option value="">Oda seçin</option>
            {data.items.map((r: Row) => (
              <option key={r.id} value={r.id}>
                {r.label}
              </option>
            ))}
          </select>
          {data.total > 100 && (
            <small>İlk 100 oda gösteriliyor. Listeyi aramayla daraltın.</small>
          )}
        </label>
      )}
    </div>
  );
}

export function Workflow({ kind, row, close }: Props) {
  const { user, can, data, beds, toast, refresh } = useApp();
  const [title, submitLabel, success] = labels[kind];
  const editable = !!edits[kind] && !!row?.id;
  const housing = kind === "check-in" || kind === "transfer";
  const needs = needsStudent.includes(kind);
  const today = data.asOf.slice(0, 10);
  function newStudentFields() {
    return {
      period: today.slice(0, 7),
      feeTypeId: data.feeTypes[0]?.id,
      amount: "",
      confirmDebt: false,
    };
  }
  const [fields, setFields] = useState<Row>(() => {
    if (needs) return newStudentFields();
    const [year, month, day] = String(row?.birthDate ?? "")
      .slice(0, 10)
      .split("-");
    return {
      ...row,
      year,
      month,
      day,
      enabled: row?.bedEnabled ?? row?.enabled ?? true,
    };
  });
  const [studentId, setStudentId] = useState<number | undefined>(() =>
    !needs
      ? undefined
      : (row?.studentId ??
        (row?.preferredBedId || row?.chargeId ? undefined : row?.id)),
  );
  const [bedId, setBedId] = useState<number | undefined>(row?.preferredBedId);
  const [freshBeds, setFreshBeds] = useState<Row[]>();
  const [chargeId, setChargeId] = useState<number | undefined>(row?.chargeId);
  const [dirty, setDirty] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const [uncertain, setUncertain] = useState(false);
  const submitting = useRef(false);
  const retryKey = useRef<{ key: string; payment: string } | null>(null);
  const feedback = useRef<HTMLDivElement>(null);
  const profile = useLookup<Row>(studentId ? "/students/" + studentId : "");
  const student = profile.data?.student as Row | undefined;
  const stay = student?.stayId;
  const charges: Row[] = (profile.data?.charges ?? []).filter(
    (c: Row) => c.balance > 0,
  );
  const charge = chargeId
    ? charges.find((c) => c.chargeId === chargeId)
    : charges.length === 1
      ? charges[0]
      : undefined;
  const impacted: Row[] = (profile.data?.leaves ?? []).filter(
    (l: Row) =>
      l.stayId === stay &&
      (l.status === "Taslak" ||
        l.status === "Bekliyor" ||
        (l.status === "Onaylandı" && l.endAt > profile.data?.asOf)),
  );
  const last = (profile.data?.gates ?? []).find((g: Row) => g.stayId === stay);
  const direction = last?.direction === "Çıkış" ? "Giriş" : "Çıkış";
  const available = freshBeds ?? beds;
  const bed = available.find((b) => b.bedId === bedId && b.state === "Boş");
  const debt = Number(student?.stayBalance) > 0;
  const reason =
    student && kind === "check-in" && stay
      ? "Öğrencinin açık konaklaması var. Yatak değişikliği için Oda değiştir işlemini kullanın."
      : student && kind === "payments" && !charges.length
        ? "Öğrencinin ödenmemiş ücreti yok. Gerekirse önce ücret oluşturun."
        : student && kind !== "payments" && kind !== "check-in" && !stay
          ? "Açık konaklama yok. Önce Yatak ata işlemini kullanın."
          : housing && !available.some((b) => b.state === "Boş")
            ? "Boş yatak bulunmuyor. Odalar ve Yataklar sayfasından kapasiteyi kontrol edin."
            : kind === "assignments" &&
                (!data.staff.length || !data.duties.length)
              ? "Önce personel ve görev kayıtlarını oluşturun."
              : kind === "rooms" && !data.blocks.length
                ? "Önce bir bina oluşturun."
                : "";
  const amount = amountText(fields.amount ?? "");
  const validMoney = /^\d{1,10}([.]\d{1,2})?$/.test(amount) && +amount > 0;
  const cannotSubmit =
    busy ||
    !can(kind) ||
    !!reason ||
    (needs && (!student || student.id !== studentId)) ||
    (kind === "leaves" &&
      (!fields.startAt ||
        !fields.endAt ||
        fields.startAt >= fields.endAt ||
        !fields.reason?.trim())) ||
    (kind === "charges" &&
      (!fields.feeTypeId ||
        !fields.period ||
        fields.period > today.slice(0, 7) ||
        !fields.dueDate ||
        fields.dueDate < fields.period + "-01" ||
        !validMoney)) ||
    (housing && !bed) ||
    (kind === "payments" &&
      (!charge || !validMoney || +amount > charge.balance)) ||
    (kind === "beds" && !fields.roomId) ||
    (kind === "check-out" && debt && !fields.confirmDebt);

  // Form, Outlet dışında yaşar. Temiz bir form da başka sayfaya taşınmamalı.
  const blocker = useBlocker(true);
  useEffect(() => {
    if (blocker.state !== "blocked") return;
    if (
      submitting.current ||
      (dirty && !window.confirm("Kaydedilmemiş değişiklikler silinsin mi?"))
    ) {
      blocker.reset();
      return;
    }
    close();
    blocker.proceed();
  }, [blocker, close, dirty]);
  useEffect(() => {
    if (!dirty && !busy) return;
    function warn(e: BeforeUnloadEvent) {
      e.preventDefault();
      e.returnValue = true;
    }
    window.addEventListener("beforeunload", warn);
    return () => window.removeEventListener("beforeunload", warn);
  }, [dirty, busy]);
  function dismiss() {
    if (
      !submitting.current &&
      (!dirty || window.confirm("Kaydedilmemiş değişiklikler silinsin mi?"))
    )
      close();
  }
  function change(key: string, value: unknown) {
    setFields((prev) => ({ ...prev, [key]: value }));
    setDirty(true);
    if (!uncertain) setError("");
  }
  function pick(s?: Row) {
    if (submitting.current || uncertain) return;
    if (
      studentId &&
      dirty &&
      !window.confirm("Bu öğrenci için girilen bilgiler silinsin mi?")
    )
      return;
    // Aynı kişiye dönüşte dahi bir önceki konaklamanın yanıtını kullanma.
    profile.retry();
    retryKey.current = null;
    setStudentId(s?.id);
    setChargeId(undefined);
    if (!s) setBedId(undefined);
    setFreshBeds(undefined);
    setFields(newStudentFields());
    setError("");
    setDirty(false);
  }
  function problem(text: string) {
    setError(text);
    window.requestAnimationFrame(() => feedback.current?.focus());
  }
  function payload(): Row {
    const f = fields;
    const original = editable ? { id: row!.id, version: row!.version } : {};
    switch (kind) {
      case "students": {
        const birthDate = [f.year, f.month, f.day].join("-");
        const birthday = new Date(birthDate + "T00:00:00Z");
        if (
          Number.isNaN(+birthday) ||
          birthday.toISOString().slice(0, 10) !== birthDate ||
          birthDate >= today
        )
          throw Error(
            "Geçmişte bir doğum tarihi seçin. Gün ve ayı kontrol edin.",
          );
        return {
          ...original,
          number: f.number,
          firstName: f.firstName,
          lastName: f.lastName,
          birthDate,
          phone: f.phone || null,
        };
      }
      case "blocks":
      case "staff":
        return { id: original.id, code: f.code, name: f.name };
      case "duties":
        return { id: original.id, name: f.name };
      case "rooms":
        return {
          ...original,
          blockId: Number(f.blockId),
          number: f.number,
          enabled: f.enabled,
        };
      case "beds":
        return {
          ...original,
          roomId: Number(f.roomId),
          code: f.code,
          enabled: f.enabled,
        };
      case "assignments":
      case "leaves": {
        if (f.endAt <= f.startAt)
          throw Error("Bitiş başlangıçtan sonra olmalıdır.");
        const period = { startAt: f.startAt, endAt: f.endAt };
        return kind === "leaves"
          ? { ...period, stayId: stay, reason: f.reason }
          : { ...period, dutyId: Number(f.dutyId), staffId: Number(f.staffId) };
      }
      case "check-in":
        return { studentId, bedId };
      case "transfer":
        return { placementId: student?.placementId, bedId };
      case "check-out":
        return { stayId: stay, confirmDebt: f.confirmDebt };
      case "gate":
        return { stayId: stay, direction };
      case "charges":
      case "payments": {
        const amount = amountText(f.amount);
        if (!/^\d{1,10}([.]\d{1,2})?$/.test(amount) || +amount <= 0)
          throw Error(
            "Pozitif bir tutar girin. En fazla iki ondalık basamak kullanın.",
          );
        if (kind === "charges")
          return {
            stayId: stay,
            amount,
            period: f.period + "-01",
            feeTypeId: Number(f.feeTypeId),
            dueDate: f.dueDate,
          };
        if (!charge || +amount > charge.balance)
          throw Error("Tutar kalan borcu aşamaz.");
        const payment =
          user.id + "/" + charge.chargeId + "/" + Number(amount).toFixed(2);
        if (!retryKey.current || retryKey.current.payment !== payment)
          retryKey.current = { key: crypto.randomUUID(), payment };
        return {
          chargeId: charge.chargeId,
          amount,
          requestKey: retryKey.current.key,
        };
      }
      case "reverse":
        return { paymentId: f.id, reason: f.reason };
      case "decide":
        return { id: f.id, version: f.version, status: f.next };
      case "delete-draft":
        return { id: f.id };
    }
  }

  async function send(e: FormEvent<HTMLFormElement>) {
    e.preventDefault();
    if (submitting.current || cannotSubmit) return;
    submitting.current = true;
    setBusy(true);
    setError("");
    try {
      const body = payload();
      await api("/" + kind, body);
      refresh();
      toast(success);
      close();
    } catch (err) {
      const code = (err as Row).code;
      if (housing && code === "bed_taken") {
        setBedId(undefined);
        setFreshBeds([]);
        try {
          setFreshBeds(await api<Row[]>("/beds"));
          problem("Bu yatak az önce doldu. Lütfen başka bir yatak seçin.");
        } catch {
          problem("Bu yatak az önce doldu. Yatak listesi yenilenemedi.");
        }
      } else if (code === "network" && kind === "payments") {
        setUncertain(true);
        problem(
          "Ödeme yanıtı alınamadı. Aynı istekle tekrar deneyin. Ödeme kaydedildiyse ikinci kez alınmaz.",
        );
      } else {
        problem(failure(err));
      }
      submitting.current = false;
      setBusy(false);
    }
  }

  function input(
    key: string,
    label: string,
    maxLength: number,
    type = "text",
    wide = false,
  ) {
    return (
      <label className={"field" + (wide ? " span" : "")}>
        {label}
        <input
          type={type}
          name={key}
          aria-label={label}
          maxLength={maxLength}
          required={key !== "phone"}
          autoComplete="off"
          value={fields[key] ?? ""}
          onChange={(e) => change(key, digits(e.target.value))}
        />
      </label>
    );
  }
  function dropdown(key: string, label: string, items: Row[]) {
    return (
      <label className="field">
        {label}
        <select
          name={key}
          aria-label={label}
          value={fields[key] ?? ""}
          required
          onChange={(e) => change(key, Number(e.target.value))}
        >
          <option value="">Seçin</option>
          {items.map((r) => (
            <option key={r.id} value={r.id}>
              {r.code ? r.code + " · " : ""}
              {r.name}
            </option>
          ))}
        </select>
      </label>
    );
  }
  const reasonBox = (label: string) => (
    <label className="field span">
      {label}
      <textarea
        name="reason"
        placeholder="Kısa bir açıklama yazın"
        maxLength={240}
        required
        rows={3}
        value={fields.reason ?? ""}
        onChange={(e) => change("reason", e.target.value)}
      />
    </label>
  );
  const timeFields = (
    <>
      {input("startAt", "Başlangıç", 20, "datetime-local")}
      {input("endAt", "Bitiş", 20, "datetime-local")}
      <small className="muted span">
        Tarihler İstanbul saatine göre kaydedilir.
      </small>
    </>
  );
  const enabledField = (
    <label className="wf-check span">
      <input
        type="checkbox"
        checked={fields.enabled}
        onChange={(e) => change("enabled", e.target.checked)}
      />
      Hizmete açık
    </label>
  );
  const amountField = (
    <label className="field span">
      Tutar (₺)
      <input
        aria-label="Tutar (₺)"
        name="amount"
        type="text"
        inputMode="decimal"
        required
        placeholder="0,00"
        maxLength={13}
        autoComplete="off"
        readOnly={uncertain}
        value={fields.amount}
        onChange={(e) => change("amount", digits(e.target.value))}
      />
    </label>
  );
  function controls() {
    switch (kind) {
      case "students":
        return (
          <div className="form-grid">
            {input("number", "Öğrenci numarası", 20, "text", true)}
            {input("firstName", "Ad", 60)}
            {input("lastName", "Soyad", 60)}
            <BirthFields value={fields} change={change} today={today} />
            {input("phone", "Telefon", 24, "tel", true)}
            <small className="muted span">
              Telefon bilgisi isteğe bağlıdır.
            </small>
          </div>
        );
      case "blocks":
        return (
          <div className="form-grid">
            {input("code", "Bina kodu", 12)}
            {input("name", "Bina adı", 80)}
          </div>
        );
      case "staff":
        return (
          <div className="form-grid">
            {input("code", "Personel kodu", 20)}
            {input("name", "Ad soyad", 100)}
          </div>
        );
      case "duties":
        return input("name", "Görev adı", 80);
      case "rooms":
        return (
          <div className="form-grid">
            {dropdown("blockId", "Bina", data.blocks)}
            {input("number", "Oda numarası", 12)}
            {enabledField}
          </div>
        );
      case "beds":
        return (
          <div className="form-grid">
            {row?.roomId ? (
              <label className="field">
                Oda
                <input
                  readOnly
                  value={
                    row.roomLabel ||
                    (row.id ? row.blockCode + row.roomNumber : row.label) ||
                    row.roomId
                  }
                />
              </label>
            ) : (
              <RoomSearch
                value={fields.roomId}
                change={(id) => change("roomId", id)}
              />
            )}
            {input("code", "Yatak kodu", 12)}
            {enabledField}
          </div>
        );
      case "assignments":
        return (
          <div className="form-grid">
            {dropdown("staffId", "Personel", data.staff)}
            {dropdown("dutyId", "Görev", data.duties)}
            {timeFields}
          </div>
        );
      case "check-in":
      case "transfer":
        return (
          <BedChooser
            key={studentId + "/" + stay + "/" + student?.placementId}
            beds={available}
            current={student?.label}
            chosen={bed}
            select={(b) => {
              setBedId(b.bedId);
              setDirty(true);
              setError("");
            }}
          />
        );
      case "check-out":
        return (
          <>
            <Hint>
              Bu işlem konaklamayı kalıcı olarak kapatır. Geçici çıkış için
              Giriş Çıkış sayfasını kullanın.
            </Hint>
            <dl className="wf-review">
              <div>
                <dt>Boşalacak yatak</dt>
                <dd>{student?.label}</dd>
              </div>
              <div>
                <dt>İptal edilecek izin</dt>
                <dd>{impacted.length}</dd>
              </div>
              <div>
                <dt>Bu konaklamanın borcu</dt>
                <dd>{money(student!.stayBalance)}</dd>
              </div>
              <div>
                <dt>Ayrılış sonrası toplam borç</dt>
                <dd>{money(student!.balance)}</dd>
              </div>
            </dl>
            {!!impacted.length && (
              <div className="wf-history">
                {impacted.map((l) => (
                  <span key={l.id}>
                    {date(l.startAt, true)} – {date(l.endAt, true)} · {l.status}
                  </span>
                ))}
              </div>
            )}
            {debt && (
              <label className="wf-check">
                <input
                  type="checkbox"
                  required
                  checked={fields.confirmDebt}
                  onChange={(e) => change("confirmDebt", e.target.checked)}
                />
                {money(student!.stayBalance)} borcun korunacağını ve ayrılışı
                onaylıyorum.
              </label>
            )}
          </>
        );
      case "leaves":
        return (
          <>
            <div className="form-grid">
              {timeFields}
              {reasonBox("İzin gerekçesi")}
            </div>
            {fields.startAt &&
              fields.endAt &&
              fields.endAt <= fields.startAt && (
                <p role="alert" className="error">
                  Bitiş başlangıçtan sonra olmalıdır.
                </p>
              )}
            <Hint>
              Talep taslak olarak açılır. İzinler sayfasından onaya
              gönderebilirsiniz.
            </Hint>
          </>
        );
      case "gate":
        return (
          <>
            <dl className="wf-review">
              <div>
                <dt>Son hareket</dt>
                <dd>
                  {last
                    ? `${last.direction} · ${date(last.eventAt, true)}`
                    : "Hareket yok"}
                </dd>
              </div>
              <div>
                <dt>Kaydedilecek hareket</dt>
                <dd>{direction}</dd>
              </div>
            </dl>
            <Hint>
              Geçiş anı otomatik kaydedilir. Yatak ataması ve konaklama devam
              eder.
            </Hint>
          </>
        );
      case "charges":
        return (
          <div className="form-grid">
            {dropdown("feeTypeId", "Ücret türü", data.feeTypes)}
            <label className="field">
              Dönem
              <input
                type="month"
                name="period"
                required
                max={today.slice(0, 7)}
                value={fields.period}
                onChange={(e) => change("period", e.target.value)}
              />
            </label>
            <label className="field span">
              Son ödeme tarihi
              <input
                type="date"
                name="dueDate"
                required
                min={fields.period + "-01"}
                value={fields.dueDate ?? ""}
                onChange={(e) => change("dueDate", e.target.value)}
              />
            </label>
            {amountField}
            {fields.dueDate && fields.dueDate < fields.period + "-01" && (
              <p role="alert" className="error">
                Vade dönemden önce olamaz.
              </p>
            )}
          </div>
        );
      case "payments":
        return (
          <>
            <label className="field">
              Tahakkuk
              <select
                name="chargeId"
                aria-label="Tahakkuk"
                required
                value={charge?.chargeId ?? ""}
                disabled={uncertain}
                onChange={(e) => {
                  setChargeId(+e.target.value);
                  change("amount", "");
                }}
              >
                <option value="">Tahakkuk seçin</option>
                {charges.map((c) => (
                  <option key={c.chargeId} value={c.chargeId}>
                    {c.feeTypeName} · {date(c.period)} · {money(c.balance)}
                  </option>
                ))}
              </select>
            </label>
            {charge && (
              <>
                <dl className="wf-review">
                  <div>
                    <dt>Son ödeme tarihi</dt>
                    <dd>{date(charge.dueDate)}</dd>
                  </div>
                  <div>
                    <dt>Kalan borç</dt>
                    <dd>{money(charge.balance)}</dd>
                  </div>
                </dl>
                <div className="wf-payment">
                  {amountField}
                  <button
                    type="button"
                    className="btn"
                    disabled={uncertain}
                    onClick={() =>
                      change(
                        "amount",
                        Number(charge.balance).toFixed(2).replace(".", ","),
                      )
                    }
                  >
                    Tümünü al
                  </button>
                </div>
                {/^\d{1,10}([.]\d{1,2})?$/.test(amountText(fields.amount)) &&
                  +amountText(fields.amount) > 0 && (
                    <div className="wf-balance">
                      {+amountText(fields.amount) > charge.balance ? (
                        "Tutar kalan borcu aşıyor."
                      ) : (
                        <>
                          Ödeme sonrası kalan{" "}
                          <strong>
                            {money(charge.balance - +amountText(fields.amount))}
                          </strong>
                        </>
                      )}
                    </div>
                  )}
              </>
            )}
          </>
        );
      case "reverse":
        return (
          <>
            <dl className="wf-review">
              <div>
                <dt>Öğrenci</dt>
                <dd>
                  {row?.studentName} · {row?.studentNumber}
                </dd>
              </div>
              <div>
                <dt>Ödeme tarihi</dt>
                <dd>{date(row?.paidAt, true)}</dd>
              </div>
              <div>
                <dt>İptal tutarı</dt>
                <dd>{money(row?.amount)}</dd>
              </div>
            </dl>
            {reasonBox("İptal gerekçesi")}
            <Hint>
              Ödemenin tamamı iptal edilir ve tutar yeniden borca eklenir.
              Makbuz saklanır.
            </Hint>
          </>
        );
      case "decide":
      case "delete-draft":
        return (
          <>
            <dl className="wf-review">
              <div>
                <dt>Öğrenci</dt>
                <dd>
                  {row?.studentName} · {row?.studentNumber}
                </dd>
              </div>
              <div>
                <dt>Başlangıç</dt>
                <dd>{date(row?.startAt, true)}</dd>
              </div>
              <div>
                <dt>Bitiş</dt>
                <dd>{date(row?.endAt, true)}</dd>
              </div>
              <div>
                <dt>Gerekçe</dt>
                <dd>{row?.reason}</dd>
              </div>
              <div>
                <dt>Karar</dt>
                <dd>
                  {row?.status} → {row?.next || "Silinecek"}
                </dd>
              </div>
            </dl>
            {kind === "delete-draft" && (
              <Hint>Bu taslak kalıcı olarak silinecek.</Hint>
            )}
          </>
        );
    }
  }

  const danger =
    ["delete-draft", "reverse", "check-out"].includes(kind) ||
    ["İptal", "Reddedildi"].includes(row?.next);
  return (
    <Modal
      title={editable ? edits[kind]! : title}
      close={dismiss}
      wide={housing}
    >
      <form onSubmit={send} className="wf-form">
        <fieldset disabled={busy}>
          {!can(kind) ? (
            <Hint>
              Bu işlem için yetkiniz yok. Bir yöneticiyle iletişime geçin.
            </Hint>
          ) : (
            <>
              {needs &&
                (!studentId ? (
                  <StudentSearch kind={kind} choose={pick} />
                ) : profile.error ? (
                  <Failure error={profile.error} retry={profile.retry} />
                ) : !student ? (
                  <Loading />
                ) : (
                  <div className="wf-person">
                    <Avatar name={student.name} />
                    <span>
                      <strong>{student.name}</strong>
                      <small>
                        {student.number}
                        {student.label && " · " + student.label}
                      </small>
                    </span>
                    <button
                      type="button"
                      className="link wf-end"
                      disabled={uncertain}
                      onClick={() => pick()}
                    >
                      Değiştir
                    </button>
                  </div>
                ))}
              {reason ? (
                <Hint>{reason}</Hint>
              ) : (
                (!needs || student) && controls()
              )}
            </>
          )}
          {freshBeds && !freshBeds.length && error && (
            <button
              className="btn"
              type="button"
              onClick={() =>
                api<Row[]>("/beds")
                  .then(setFreshBeds)
                  .catch((e) => problem(failure(e)))
              }
            >
              Yatakları yenile
            </button>
          )}
        </fieldset>
        {error && (
          <div className="error" tabIndex={-1} role="alert" ref={feedback}>
            {error}
          </div>
        )}
        <div className="modal-foot">
          <button
            className="btn"
            type="button"
            onClick={dismiss}
            disabled={busy}
          >
            Vazgeç
          </button>
          <button
            type="submit"
            className={"btn " + (danger ? "danger" : "primary")}
            disabled={cannotSubmit}
          >
            {!busy && <CircleCheck size={17} aria-hidden />}
            {busy
              ? "Kaydediliyor…"
              : uncertain
                ? "Aynı ödemeyi tekrar dene"
                : editable
                  ? "Değişiklikleri kaydet"
                  : submitLabel}
          </button>
        </div>
      </form>
    </Modal>
  );
}
