import { validStudentName } from "./studentName";
import { CalendarField } from "./CalendarField";
import { useLeavePolicy } from "./useLeavePolicy";
import {
  useCallback,
  useId,
  useEffect,
  useRef,
  useState,
  type FormEvent,
  type ReactNode,
} from "react";
import { useBlocker } from "react-router-dom";
import { ArrowRight, CircleCheck, Info, Search } from "lucide-react";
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
  ApiFailure,
} from "./shared";
import { DepartureReview, type Departure } from "./DepartureReview";
import { EditConflict } from "./EditConflict";
import { collect, PaymentRecovery } from "./PaymentRecovery";
import { BedChooser } from "./BedChooser";
import type { Student, Room, SearchPage, StudentDetail } from "./records";
import type {
  TaskContext,
  TextKey,
  ChoiceKey,
  BirthKey,
  Draft,
  FormOption,
} from "./workflowTypes";
import { roomLabel } from "./location";
import "./workflow.css";

type Props = { kind: Action; row?: TaskContext; close: () => void };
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
    "Taslak Olarak Kaydet",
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
  assignments: "Görevi düzenle",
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
import {LengthHint} from "./LengthHint";
import { months, pad, validDay } from "./calendar";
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
function useLookup<T>(path: string, payload?: string, pinned = false) {
  const { sync } = useApp();
  const read = pinned ? undefined : sync.read;
  const [attempt, setAttempt] = useState(0);
  const key = JSON.stringify([path, payload, attempt]);
  const [result, setResult] = useState<{
    key: string;
    owner: typeof read;
    data?: T;
    error?: string;
  }>();
  useEffect(() => {
    if (!path) return;
    const abort = new AbortController();
    const timer = window.setTimeout(
      () => {
        const request =
          read && !payload
            ? read<T>(path, abort.signal)
            : api<T>(
                path,
                payload ? JSON.parse(payload) : undefined,
                abort.signal,
              );
        request
          .then((data) => {
            if (!abort.signal.aborted) setResult({ key, owner: read, data });
          })
          .catch((error) => {
            if (abort.signal.aborted) return;
            setResult((old) => ({
              key,
              owner: read,
              data: !payload && old?.key === key ? old.data : undefined,
              error: failure(error),
            }));
          });
      },
      payload ? 220 : 0,
    );
    return () => {
      window.clearTimeout(timer);
      abort.abort();
    };
  }, [key, path, payload, read]);
  const same = result?.key === key ? result : undefined;
  const pending = !!path && (!same || same.owner !== read);
  return {
    ...(pending && payload ? {} : same),
    pending,
    retry: () => setAttempt((n) => n + 1),
  };
}

function StudentSearch({
  kind,
  choose,
}: {
  kind: Action;
  choose: (student: Student) => void;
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
  const { data, error, retry } = useLookup<SearchPage<Student>>(
    "/students/search",
    JSON.stringify({ q: digits(q.trim()), filter, page, pageSize: 6 }),
  );
  const [focus, setFocus] = useState(0);
  const [expanded, expand] = useState(true);
  const list = useId();
  const input = useRef<HTMLInputElement>(null);
  const current = expanded && data?.items[focus];
  useEffect(() => {
    if (current && document.activeElement === input.current)
      document
        .getElementById(list + "-" + current.id)
        ?.scrollIntoView({ block: "nearest" });
  }, [list, current]);
  return (
    <div className="wf-search">
      <label className="field">
        Öğrenci ara
        <span className="wf-input">
          <Search size={18} aria-hidden />
          <input
            type="text"
            ref={input}
            role="combobox"
            aria-autocomplete="list"
            aria-expanded={expanded && !!data?.items.length}
            aria-controls={expanded && data?.items.length ? list : undefined}
            aria-activedescendant={
              current ? list + "-" + current.id : undefined
            }
            onClick={() => expand(true)}
            value={q}
            maxLength={150}
            placeholder="Ad, numara veya yatak"
            autoComplete="off"
            onChange={(e) => {
              expand(true);
              setQ(e.target.value);
              setPage(1);
              setFocus(0);
            }}
            onKeyDown={(e) => {
              const items = data?.items ?? [];
              if (e.key === "Escape" && expanded) {
                e.preventDefault();
                expand(false);
                return;
              }
              if (
                !expanded &&
                ["ArrowDown", "ArrowUp", "Enter"].includes(e.key)
              ) {
                e.preventDefault();
                expand(true);
                setFocus(
                  e.key === "ArrowUp" ? Math.max(0, items.length - 1) : 0,
                );
                return;
              }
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
      {!expanded ? null : error ? (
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
        <div
          className="wf-results"
          role="listbox"
          id={list}
          aria-label="Öğrenciler"
        >
          {data.items.map((s, index) => (
            <button
              key={s.id}
              type="button"
              role="option"
              id={list + "-" + s.id}
              tabIndex={-1}
              aria-selected={focus === index}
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
      {expanded && data && data.total > 6 && (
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

function BirthFields({
  value,
  change,
  today,
}: {
  value: Draft;
  change: (field: BirthKey, next: string) => void;
  today: string;
}) {
  const year = Number(today.slice(0, 4));
  const options: { field: BirthKey; text: string; entries: string[][] }[] = [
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
  const { data, error, retry } = useLookup<SearchPage<Room>>(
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
            {data.items.map((r) => (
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

const phonePattern = /^(?:0?[2-5][0-9]{9}|\+[1-9][0-9]{7,14})$/;

export function Workflow({ kind, row, close }: Props) {
  const { can, data, beds, toast, refresh, sync } = useApp();
  const [title, submitLabel, success] = labels[kind];
  const editable = !!edits[kind] && !!row?.id;
  const cancelling = kind === "assignments" && editable && row?.cancel === true;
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
  const [fields, setFields] = useState<Draft>(() => {
    if (needs) return newStudentFields();
    const [year, month, day] = String(row?.birthDate ?? "")
      .slice(0, 10)
      .split("-");
    return {
      ...row,
      ...(kind === "decide" ? {reason:""} : {}),
      amount: "",
      roomId: row?.roomId ?? undefined,
      year,
      month,
      day,
      initialCapacity: "0",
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
  const [basis, setBasis] = useState<{
    student: number;
    stay: number | null;
    placement: number | null;
    gate?: number;
  }>();
  const [chargeId, setChargeId] = useState<number | undefined>(row?.chargeId);
  const leave = useLeavePolicy(kind === "leaves", fields.startAt, fields.endAt);
  const [dirty, setDirty] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const [conflict, setConflict] = useState(false);
  const master =
    kind === "blocks" || kind === "staff" || kind === "duties"
      ? kind
      : undefined;
  const latest =
    conflict && master
      ? data[master].find(
          (r) => r.id === row?.id && r.version !== fields.version,
        )
      : undefined;
  const [uncertain, setUncertain] = useState(kind === "payments");
  const noPayment = useCallback(() => setUncertain(false), []);
  const submitting = useRef(false);
  const feedback = useRef<HTMLDivElement>(null);
  // H02. Ayrılış önizlemesi arka planda yenilenip eski onayı devralamaz.
  // Kilit altındaki yordam değişikliği 409 ile bildirir, ardından iki okuma da yenilenir.
  const profile = useLookup<StudentDetail>(
    studentId ? "/students/" + studentId : "",
    undefined,
    kind === "check-out",
  );
  const student = profile.data?.student;
  const stay = student?.stayId;
  const charges = (profile.data?.charges ?? []).filter((c) => c.balance > 0);
  const charge = chargeId
    ? charges.find((c) => c.chargeId === chargeId)
    : charges.length === 1
      ? charges[0]
      : undefined;
  const departure = useLookup<Departure>(
    kind === "check-out" && stay ? "/check-out/" + stay + "/preview" : "",
    undefined,
    true,
  );
  const reviewed =
    departure.data?.studentId === studentId && departure.data?.stayId === stay
      ? departure.data
      : undefined;
  const last = (profile.data?.gates ?? []).find((g) => g.stayId === stay);
  const direction = last?.direction === "Çıkış" ? "Giriş" : "Çıkış";
  // Yatak değişimi iznin konaklamasını değiştirmez. Devir, kapı hareketi
  // ve tahsilat ise daha dar bir işlem bağlamına bağlıdır.
  useEffect(() => {
    if (!basis && student && student.id === studentId)
      setBasis({
        student: student.id,
        stay: student.stayId,
        placement: student.placementId,
        gate: last?.id,
      });
  }, [basis, student, studentId, last?.id]);
  const replaced =
    needs &&
    basis &&
    student &&
    (basis.student !== student.id ||
      (kind !== "payments" && basis.stay !== stay) ||
      (kind === "transfer" && basis.placement !== student.placementId) ||
      (kind === "gate" && basis.gate !== last?.id));
  const newBalance =
    kind === "payments" &&
    fields.reviewedBalance !== undefined &&
    fields.reviewedBalance !== charge?.balance;
  const changedRecord =
    ((kind === "decide" || kind === "delete-draft") &&
      !data.leaves.some(
        (l) => l.id === row?.id && l.version === row?.version,
      )) ||
    (kind === "reverse" &&
      !data.payments.some((p) => p.id === row?.id && !p.reversalId));
  const available = beds;
  const bed = available.find((b) => b.bedId === bedId && b.state === "Boş");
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
 const amount =
  typeof fields.amount === "string"
    ? amountText(fields.amount ?? "")
    : "";

const validMoney =
  /^\d{1,10}([.]\d{1,2})?$/.test(amount) && +amount > 0;

const amountIssue = (() => {
  if (!fields.amount) return "";

  if (!validMoney) {
    if (!/^-?\d+(\.\d+)?$/.test(amount))
      return "Sıfırdan büyük bir tutar girin. Yalnızca rakam ve ondalık ayırıcı kullanın.";

    if (+amount <= 0)
      return "Sıfırdan büyük bir tutar girin.";

    const [whole, decimal = ""] = amount.split(".");

    if (whole.length > 10)
      return "Girilen tutar çok büyük.";

    if (decimal.length > 2)
      return "Sıfırdan büyük, en fazla iki ondalık basamaklı bir tutar girin.";

    return "Sıfırdan büyük bir tutar girin. Yalnızca rakam ve ondalık ayırıcı kullanın.";
  }

  if (kind === "payments" && charge && +amount > charge.balance)
    return "Tutar kalan borcu aşıyor.";

  return "";
})();
  const cannotSubmit =
    conflict ||
    busy ||
    sync.busy ||
    !!sync.stale ||
    profile.pending ||
    !!profile.error ||
    !!replaced ||
    newBalance ||
    changedRecord ||
    (needs && !basis) ||
    !can(kind) ||
    (kind === "decide" && fields.next === "Reddedildi" && !fields.reason?.trim()) ||
    !!reason ||
    (needs && (!student || student.id !== studentId)) ||
    (kind === "assignments" &&
      !cancelling &&
      !!fields.startAt &&
      !!fields.endAt &&
      fields.startAt >= fields.endAt) ||
    (kind === "leaves" &&
      (!!leave.issue || !fields.startAt ||
        !fields.endAt ||
        fields.startAt >= fields.endAt ||
        !fields.reason?.trim())) ||
    (kind === "charges" &&
      (!fields.feeTypeId ||
        !fields.period ||
        !fields.dueDate ||
        fields.dueDate < fields.period + "-01" ||
        !validMoney)) ||
    (housing && !bed) ||
    (kind === "payments" &&
      (!charge || !validMoney || +amount > charge.balance)) ||
    (kind === "beds" && !fields.roomId) ||
    (kind === "check-out" &&
      ((row?.departureRequest &&
        (row.stayId !== stay || row.placementId !== student?.placementId)) ||
        !reviewed?.preview ||
        (reviewed.stayBalance > 0 && !fields.confirmDebt)));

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
  function change<K extends keyof Draft>(key: K, value: Draft[K]) {
    if (kind === "payments" && key === "amount") {
      if (value && charge) setChargeId(charge.chargeId);
      setFields((prev) => ({
        ...prev,
        amount: typeof value === "string" ? value : "",
        reviewedBalance: value
          ? (prev.reviewedBalance ?? charge?.balance)
          : undefined,
      }));
    } else setFields((prev) => ({ ...prev, [key]: value }));
    setDirty(true);
    if (!uncertain) setError("");
  }
  function pick(s?: Student) {
    if (submitting.current || uncertain) return;
    if (
      studentId &&
      dirty &&
      !window.confirm("Bu öğrenci için girilen bilgiler silinsin mi?")
    )
      return;
    // Aynı kişiye dönüşte dahi bir önceki konaklamanın yanıtını kullanma.
    profile.retry();
    departure.retry();
    setStudentId(s?.id);
    setChargeId(undefined);
    if (!s) setBedId(undefined);
    setBasis(undefined);
    setFields(newStudentFields());
    setError("");
    setDirty(false);
  }
  function problem(text: string) {
    setError(text);
    window.requestAnimationFrame(() => feedback.current?.focus());
  }
  function payload() {
    const f = fields;
    // Arka plan yenilemesi, kullanıcının düzenlemeye başladığı sürümü değiştiremez.
    const original = editable ? { id: row!.id, version: f.version } : {};
    switch (kind) {
      case "students": {
        if (!validStudentName(f.firstName ?? "") || !validStudentName(f.lastName ?? ""))
          throw Error("Ad ve soyad yalnızca harf, boşluk, kesme işareti ve kısa çizgi içerebilir.");
        const birthDate = [f.year, f.month, f.day].join("-");
        if (!validDay(birthDate) || birthDate >= today)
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
          ...(!editable && f.admissionBlockId
            ? { admissionBlockId: Number(f.admissionBlockId) }
            : {}),
        };
      }
      case "blocks":
      case "staff":
        return { ...original, code: f.code, name: f.name };
      case "duties":
        return { ...original, name: f.name };
      case "rooms":
        if (!editable && (!/^\d{1,3}$/.test(f.initialCapacity ?? "") || Number(f.initialCapacity) > 500))
          throw Error("Başlangıç kapasitesi 0 ile 500 arasında olmalıdır.");
        return {
          initialCapacity: editable ? 0 : Number(f.initialCapacity),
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
        if (cancelling) return { ...original, cancel: true, reason: f.reason };
        if (!f.startAt || !f.endAt || f.endAt <= f.startAt)
          throw Error("Bitiş başlangıçtan sonra olmalıdır.");
        const period = { startAt: f.startAt, endAt: f.endAt };
        return kind === "leaves"
          ? { ...period, stayId: stay, reason: f.reason }
          : {
              ...period,
              ...original,
              reason: editable ? f.reason : undefined,
              blockId: f.blockId ? Number(f.blockId) : null,
              shift: !!f.shift,
              dutyId: Number(f.dutyId),
              staffId: Number(f.staffId),
            };
      }
      case "check-in":
        return { studentId, bedId };
      case "transfer":
        return { placementId: student?.placementId, bedId };
      case "check-out":
        return {
          stayId: stay,
          confirmDebt: f.confirmDebt,
          preview: reviewed!.preview,
        };
      case "gate":
        return { stayId: stay, direction };
      case "charges":
      case "payments": {
        const amount = amountText(f.amount ?? "");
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
        return {
          chargeId: charge.chargeId,
          amount,
          requestKey: crypto.randomUUID(),
        };
      }
      case "reverse":
        return { paymentId: f.id, reason: f.reason };
      case "decide":
        return { id: f.id, version: f.version, status: f.next,
          rejectionReason: f.next === "Reddedildi" ? f.reason?.trim() : undefined };
      case "delete-draft":
        return { id: f.id };
    }
  }

  const repeatable = !editable && (kind === "rooms" || kind === "beds");
  const nextInput = useRef<HTMLInputElement | null>(null);
  useEffect(() => {
    if (!busy && nextInput.current) {
      nextInput.current.focus();
      nextInput.current = null;
    }
  }, [busy, fields]);
  async function send(e: FormEvent<HTMLFormElement>) {
    e.preventDefault();
    if (submitting.current || cannotSubmit) return;
    const form = e.currentTarget;
    const repeat =
      repeatable &&
      (e.nativeEvent as SubmitEvent).submitter?.getAttribute("value") ===
        "repeat";
    submitting.current = true;
    setBusy(true);
    setError("");
    try {
      const body = payload();
      const receipt =
        "requestKey" in body && body.requestKey
          ? await collect({
              requestKey: body.requestKey,
              chargeId: body.chargeId,
              amount: body.amount,
            })
          : undefined;
      const direct = kind === "leaves" && (e.nativeEvent as SubmitEvent).submitter?.getAttribute("value") === "submitLeave";
      if (direct) await api("/managed-leaves", { ...body, action: "Gönder" });
      else if (kind !== "payments") await api("/" + kind, body);
      refresh();
      toast(
        direct ? "İzin talebi onaya gönderildi." : cancelling
          ? "Görev iptal edildi."
          : kind === "assignments" && editable
            ? "Görev güncellendi."
            : receipt
              ? success + " Makbuz #" + receipt
              : success,
      );
      if (repeat) {
        const key = kind === "rooms" ? "number" : "code";
        setFields((previous) => ({ ...previous, [key]: "", enabled: true }));
        setDirty(false);
        submitting.current = false;
        setBusy(false);
        nextInput.current = form.querySelector<HTMLInputElement>(
          `input[name="${key}"]`,
        );
      } else close();
    } catch (err) {
      const code = err instanceof ApiFailure ? err.code : undefined;
      if (kind === "check-out" && (code === "stale" || code === "debt")) {
        setFields(newStudentFields());
        setDirty(false);
        profile.retry();
        departure.retry();
        refresh();
        problem(
          "Ayrılış bilgileri değişti. Güncel bilgileri kontrol edip yeniden onaylayın.",
        );
      } else if (master && editable && code === "stale") {
        setConflict(true);
        problem(failure(err));
        refresh();
      } else if (housing && code === "bed_taken") {
        setBedId(undefined);
        problem("Bu yatak az önce doldu. Lütfen başka bir yatak seçin.");
        refresh();
      } else if (kind === "payments") {
        setUncertain(true);
        problem(failure(err));
      } else {
        if (err instanceof ApiFailure && err.status === 409) {
          // Yinelenen oda/yatak değerini düzeltmek mümkün. İlk yeni değişiklik korumayı geri açar.
          if (repeatable) setDirty(false);
          refresh();
        }
        problem(failure(err));
      }
      submitting.current = false;
      setBusy(false);
    }
  }

  function input(
    key: TextKey,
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
          pattern={key==="phone"?phonePattern.source:undefined}
          aria-invalid={key==="phone" && !!fields.phone && !phonePattern.test(fields.phone) || undefined}
          aria-describedby={key==="phone"?"phone-help":undefined}
          autoComplete="off"
          value={fields[key] ?? ""}
          onChange={(e) => change(key, key === "firstName" || key === "lastName" ? e.target.value : digits(e.target.value))}
        />
        <LengthHint value={fields[key]} max={maxLength}/>
      </label>
    );
  }
  function dropdown(key: ChoiceKey, label: string, items: FormOption[]) {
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
        aria-label={label}
        placeholder="Kısa bir açıklama yazın"
        maxLength={240}
        required
        rows={3}
        value={fields.reason ?? ""}
        onChange={(e) => change("reason", e.target.value)}
      />
      <LengthHint value={fields.reason} max={240}/>
    </label>
  );
  const timeFields = (
    <>
      <CalendarField
        key={"start" + studentId}
        name="startAt"
        min={kind === "leaves" ? leave.min : undefined}
        label="Başlangıç"
        kind="time"
        value={fields.startAt ?? ""}
        onChange={(v) => change("startAt", v)}
      />
      <CalendarField
        key={"end" + studentId}
        name="endAt"
        min={kind === "leaves" ? leave.min : undefined}
        label="Bitiş"
        kind="time"
        value={fields.endAt ?? ""}
        onChange={(v) => change("endAt", v)}
      />
      <small className="muted span">
        Tarihler İstanbul saatine göre kaydedilir.
        {kind === "leaves" && " " + leave.hint}
      </small>
      {leave.issue && <p className="error span" role="alert">{leave.issue}</p>}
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
        aria-invalid={!!amountIssue}
        aria-describedby={amountIssue?"amount-error":undefined}
        type="text"
        inputMode="decimal"
        required
        placeholder="0,00"
        maxLength={13}
        autoComplete="off"
        value={fields.amount}
        onChange={(e) => change("amount", digits(e.target.value))}
      />
      {amountIssue && <span className="error" role="alert" id="amount-error">{amountIssue}</span>}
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
            {!editable && (
              <label className="field">
                Kabul binası (isteğe bağlı)
                <select
                  name="admissionBlockId"
                  value={fields.admissionBlockId ?? ""}
                  onChange={(e) => change("admissionBlockId", e.target.value)}
                >
                  <option value="">Yalnız öğrenci kaydı</option>
                  {data.blocks.map((b) => (
                    <option key={b.id} value={b.id}>
                      {b.code} · {b.name}
                    </option>
                  ))}
                </select>
              </label>
            )}
            <small className="muted span">
              <span id="phone-help">{fields.phone && !phonePattern.test(fields.phone)
                ? "Geçersiz telefon numarası. 05XXXXXXXXX veya +905XXXXXXXXX biçiminde girin."
                : "Telefon isteğe bağlıdır. Örnek 05XXXXXXXXX veya +905XXXXXXXXX."}</span>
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
            {!editable && input("initialCapacity", "Başlangıç kapasitesi (0–500)", 3)}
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
                    (row.id && row.blockCode && row.roomNumber
                      ? roomLabel(row.blockCode, row.roomNumber)
                      : row.label) ||
                    row.roomId
                  }
                />
              </label>
            ) : (
              <RoomSearch
                value={fields.roomId ?? 0}
                change={(id) => change("roomId", id)}
              />
            )}
            {input("code", "Yatak kodu", 12)}
            {enabledField}
          </div>
        );
      case "assignments":
        if (cancelling)
          return (
            <div className="stack">
              <strong>
                {row?.staffName} · {row?.dutyName} · {row?.blockName}
              </strong>
              <p>
                {date(row?.startAt, true)} tarihli görev iptal edilecek. Kayıt
                geçmişte korunacak.
              </p>
              {reasonBox("İptal gerekçesi")}
            </div>
          );
        return (
          <div className="form-grid">
            <label className="field span">Kayıt türü
              <select disabled={editable} value={fields.shift?"shift":"assignment"} onChange={e=>change("shift",e.target.value==="shift")}>
                <option value="assignment">Personel görevlendirme</option>
                <option value="shift">Vardiya</option>
              </select>
            </label>
            {dropdown("staffId", "Personel", data.staff)}
            {dropdown("dutyId", "Görev", data.duties)}
            <label className="field span">
              Bina
              <select
                name="blockId"
                value={fields.blockId ?? ""}
                onChange={(e) => change("blockId", e.target.value)}
              >
                <option value="">Genel</option>
                {data.blocks.map((b) => (
                  <option key={b.id} value={b.id}>
                    {b.code} · {b.name}
                  </option>
                ))}
              </select>
            </label>
            {timeFields}
            {fields.startAt &&
              fields.endAt &&
              fields.startAt >= fields.endAt && (
                <p className="error span" role="alert">
                  Bitiş başlangıçtan sonra olmalıdır.
                </p>
              )}
            {editable && reasonBox("Değişiklik gerekçesi")}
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
        if (departure.error)
          return <Failure error={departure.error} retry={departure.retry} />;
        if (
          row?.departureRequest &&
          student &&
          (row.stayId !== stay || row.placementId !== student.placementId)
        )
          return (
            <p role="alert">
              Talebin yerleştirmesi değişti. Listeyi yenileyin.
            </p>
          );
        if (!reviewed) return <Loading />;
        return (
          <DepartureReview
            review={reviewed}
            confirmed={fields.confirmDebt === true}
            confirm={(value) => change("confirmDebt", value)}
          />
        );
      case "leaves":
        return (
          <>
            <div className="form-grid">
              {timeFields}
              {reasonBox("İzin gerekçesi")}
            </div>
            <Hint>
              Talebi taslak olarak kaydedebilir veya doğrudan onaya gönderebilirsiniz.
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
            <CalendarField
              key={"period" + studentId}
              name="period"
              label="Dönem"
              kind="month"
              value={fields.period}
              onChange={(v) => change("period", v)}
            />
            <CalendarField
              key={"due" + studentId}
              name="dueDate"
              label="Son ödeme tarihi"
              kind="day"
              value={fields.dueDate ?? ""}
              min={fields.period ? fields.period + "-01" : undefined}
              onChange={(v) => change("dueDate", v)}
            />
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
                {validMoney && !amountIssue && (
                  <div className="wf-balance">
                    Ödeme sonrası kalan <strong>{money(charge.balance - +amount)}</strong>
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
                <dd>{money(row?.amount ?? 0)}</dd>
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
            {kind === "decide" && row?.next === "Reddedildi" && reasonBox("Ret gerekçesi")}
            {kind === "delete-draft" && (
              <Hint>Bu taslak kalıcı olarak silinecek.</Hint>
            )}
          </>
        );
    }
  }

  if (uncertain)
    return (
      <Modal title={title} close={close}>
        <PaymentRecovery mandatory onDone={noPayment} onClose={close} />
        <div className="modal-foot">
          <button type="button" className="btn" onClick={close}>
            Vazgeç
          </button>
        </div>
      </Modal>
    );
  const danger =
    cancelling ||
    ["delete-draft", "reverse", "check-out"].includes(kind) ||
    ["İptal", "Reddedildi"].includes(row?.next ?? "");
  return (
    <Modal
      title={cancelling ? "Görevi iptal et" : editable ? edits[kind]! : title}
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
                ) : profile.error && !student ? (
                  <Failure error={profile.error} retry={profile.retry} />
                ) : !student ? (
                  <Loading />
                ) : (
                  <div className="wf-person" role="status">
                    <Avatar name={student.name} />
                    <span>
                      <strong>{student.name}</strong>
                      <small>
                        {student.number}
                        {kind === "check-out"
                          ? reviewed && " · " + reviewed.label
                          : student.label && " · " + student.label}
                      </small>
                    </span>
                    <button
                      type="button"
                      className="link wf-end"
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
          {sync.stale && <Failure error={sync.stale} retry={refresh} />}
          {profile.error && student && !sync.stale && (
            <Failure error={profile.error} retry={refresh} />
          )}
          {(replaced || changedRecord) && (
            <p role="alert" className="error">
              Kayıt başka bir oturumda değişti. İşlemi kapatıp güncel kaydı
              açın.
            </p>
          )}
          {newBalance && (
            <div className="error" role="alert">
              Bakiye değişti. Güncel tahakkuku kontrol edin.
              <button
                type="button"
                className="btn"
                onClick={() => change("amount", "")}
              >
                Tutarı temizle
              </button>
            </div>
          )}
          {housing && bedId && !bed && (
            <p role="alert" className="error">
              Bu yatak az önce doldu. Lütfen başka bir yatak seçin.
            </p>
          )}
        </fieldset>
        {error && (
          <div className="error" tabIndex={-1} role="alert" ref={feedback}>
            {error}
          </div>
        )}
        {conflict && (
          <EditConflict
            latest={latest}
            retry={refresh}
            load={(current) => {
              setFields({ ...current });
              setConflict(false);
              setDirty(false);
              setError("");
            }}
          />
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
              : cancelling
                ? "İptali onayla"
                : editable
                  ? "Değişiklikleri kaydet"
                  : submitLabel}
          </button>
          {kind === "leaves" && <button type="submit" value="submitLeave" className="btn primary" disabled={cannotSubmit}>Onaya Gönder</button>}
          {repeatable && (
            <button
              type="submit"
              value="repeat"
              className="btn"
              disabled={cannotSubmit}
            >
              Kaydet ve yeni ekle
            </button>
          )}
        </div>
      </form>
    </Modal>
  );
}
