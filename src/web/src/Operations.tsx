import { useEffect, useState, type ReactNode } from "react";
import { Link, useLocation, useSearchParams } from "react-router-dom";
import {
  ArrowDown,
  ArrowUp,
  ArrowUpDown,
  ChevronLeft,
  ChevronRight,
  Plus,
  Search,
} from "lucide-react";
import {
  api,
  date,
  Empty,
  Failure,
  Loading,
  money,
  Status,
  Title,
  useApp,
  type Action,
  type User,
  type Row,
} from "./shared";
import { locationSearch } from "./location";
import "./operations.css";

// Listeye geri dönüldüğünde kişisel arama metni yalnızca sekme belleğinden okunur.
const sessionLists = new WeakMap<User, Map<string, unknown>>();
function useListState<T>(name: string, initial: T): [T, (value: T) => void] {
  const { key, pathname } = useLocation();
  const { user } = useApp();
  const recent = sessionLists.get(user) ?? new Map<string, unknown>();
  if (!sessionLists.has(user)) sessionLists.set(user, recent);
  const id = pathname + ":" + key + ":" + name;
  const [saved, setSaved] = useState(() => ({
    id,
    value: (recent.get(id) as T | undefined) ?? initial,
  }));
  const value =
    saved.id === id
      ? saved.value
      : ((recent.get(id) as T | undefined) ?? initial);
  return [
    value,
    (next) => {
      recent.set(id, next);
      if (recent.size > 80) recent.delete(recent.keys().next().value!);
      setSaved({ id, value: next });
    },
  ];
}

type Column = [string, string, ((row: Row) => ReactNode)?, boolean?];
type Filters = Record<string, [string, (row: Row) => boolean]>;
const perPage = 20;
const student: Column = [
  "studentName",
  "Öğrenci",
  (row) => (
    <Link className="op-person" to={`/ogrenciler/${row.studentId}`}>
      <strong>{row.studentName}</strong>
      <span className="muted">{row.studentNumber}</span>
    </Link>
  ),
];
const bed: Column = [
  "label",
  "Yatak",
  (row) => (
    <Link className="link" to={`/odalar/${row.roomId}`}>
      {row.label}
    </Link>
  ),
];
const amount = (key: string, label: string): Column => [
  key,
  label,
  (row) => money(row[key]),
  true,
];
const when = (key: string, label: string, time = true): Column => [
  key,
  label,
  (row) => date(row[key], time),
];
const action = (render: (row: Row) => ReactNode): Column => [
  "",
  "İşlemler",
  render,
];

function Start({
  kind,
  children,
  primary = false,
}: {
  kind: Action;
  children: string;
  primary?: boolean;
}) {
  const { can, open } = useApp();
  return can(kind) ? (
    <button
      className={primary ? "btn primary" : "btn"}
      onClick={() => open(kind)}
    >
      {primary && <Plus size={18} aria-hidden="true" />}
      {children}
    </button>
  ) : null;
}

function Tabs({
  labels,
  selected,
  change,
}: {
  labels: string[];
  selected: number;
  change: (i: number) => void;
}) {
  return (
    <div className="tabs">
      {labels.map((label, i) => (
        <button
          key={label}
          className={i === selected ? "active" : ""}
          aria-pressed={i === selected}
          onClick={() => change(i)}
        >
          {label}
        </button>
      ))}
    </div>
  );
}

function Grid({
  name,
  rows,
  columns,
  filters = {},
  total,
  hint = "Listede ara",
}: {
  name: string;
  rows: Row[];
  columns: Column[];
  filters?: Filters;
  total?: (rows: Row[]) => ReactNode;
  hint?: string;
}) {
  const requested =
    new URLSearchParams(useLocation().search).get("filter") ?? "";
  const clean = { q: "", filter: "", page: 1, sort: "", desc: false };
  const [state, setState] = useListState(name, {
    ...clean,
    filter: Object.hasOwn(filters, requested) ? requested : "",
  });
  const update = (patch: Partial<typeof state>) =>
    setState({ ...state, page: 1, ...patch });
  const search = locationSearch(state.q);
  const { term } = search;
  const matches = filters[state.filter]?.[1];
  const fields = columns
    .map(([key]) => key)
    .filter(Boolean)
    .concat("studentNumber");
  const list = rows.filter((row) => {
    if (matches && !matches(row)) return false;
    if (!term) return true;
    const block = row.blockCode ?? row.bina;
    const room = row.roomNumber ?? row.oda;
    if (block && room) {
      const found = search.matches(block, room, row.bedCode ?? row.yatak);
      if (found || search.exact) return found;
    }
    return fields.some((key) =>
      String(row[key] ?? "")
        .toLocaleLowerCase("tr-TR")
        .includes(term),
    );
  });
  if (state.sort)
    list.sort((a, b) => {
      const x = a[state.sort],
        y = b[state.sort];
      const delta =
        typeof x === "number" && typeof y === "number"
          ? x - y
          : String(x ?? "").localeCompare(String(y ?? ""), "tr-TR", {
              numeric: true,
            });
      return state.desc ? -delta : delta;
    });
  const pages = Math.max(1, Math.ceil(list.length / perPage));
  const page = Math.min(state.page, pages);
  const start = (page - 1) * perPage;
  const navigate = (next: number) => {
    setState({ ...state, page: next });
    document.getElementById("op-heading")?.focus();
  };
  return (
    <section className="panel ops-grid" aria-label={name}>
      <div className="op-bar toolbar">
        <label className="op-search">
          <Search size={18} aria-hidden="true" />
          <input
            type="search"
            aria-label={hint}
            placeholder={hint}
            value={state.q}
            onChange={(e) => update({ q: e.target.value })}
          />
        </label>
        {Object.keys(filters).length > 0 && (
          <select
            aria-label="Kayıt filtresi"
            value={state.filter}
            onChange={(e) => update({ filter: e.target.value })}
          >
            <option value="">Tüm kayıtlar</option>
            {Object.entries(filters).map(([key, [label]]) => (
              <option key={key} value={key}>
                {label}
              </option>
            ))}
          </select>
        )}
        {(state.q || state.filter || state.sort) && (
          <button className="link" onClick={() => setState(clean)}>
            Sıfırla
          </button>
        )}
        <div
          id="op-heading"
          tabIndex={-1}
          className="op-count"
          aria-live="polite"
        >
          <span>{list.length} kayıt</span>
          {total?.(list)}
        </div>
      </div>
      {!list.length ? (
        <Empty
          text={
            term || state.filter
              ? "Filtrelerle eşleşen kayıt yok."
              : "Henüz kayıt yok."
          }
        />
      ) : (
        <div
          className="table-wrap"
          tabIndex={0}
          role="region"
          aria-label={name + " tablosu"}
        >
          <table>
            <thead>
              <tr>
                {columns.map(([key, label, , numeric]) => {
                  const sorted = state.sort === key && key !== "";
                  const Icon = sorted
                    ? state.desc
                      ? ArrowDown
                      : ArrowUp
                    : ArrowUpDown;
                  return (
                    <th
                      key={label}
                      scope="col"
                      className={numeric ? "amount" : undefined}
                      aria-sort={
                        sorted
                          ? state.desc
                            ? "descending"
                            : "ascending"
                          : undefined
                      }
                    >
                      {key ? (
                        <button
                          className="op-sort"
                          onClick={() =>
                            update({ sort: key, desc: sorted && !state.desc })
                          }
                        >
                          {label}
                          <Icon size={14} aria-hidden="true" />
                        </button>
                      ) : (
                        label
                      )}
                    </th>
                  );
                })}
              </tr>
            </thead>
            <tbody>
              {list.slice(start, start + perPage).map((row, i) => (
                <tr key={row.id ?? start + i}>
                  {columns.map(([key, label, render, numeric]) => (
                    <td key={label} className={numeric ? "amount" : undefined}>
                      {render ? render(row) : (row[key] ?? "—")}
                    </td>
                  ))}
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
      {pages > 1 && (
        <div className="op-pages">
          <span>
            {start + 1}–{Math.min(start + perPage, list.length)} / {list.length}
          </span>
          <button
            className="btn"
            aria-label="Önceki sayfa"
            disabled={page <= 1}
            onClick={() => navigate(page - 1)}
          >
            <ChevronLeft size={18} />
          </button>
          <span>
            {page} / {pages}
          </span>
          <button
            className="btn"
            aria-label="Sonraki sayfa"
            disabled={page === pages}
            onClick={() => navigate(page + 1)}
          >
            <ChevronRight size={18} />
          </button>
        </div>
      )}
    </section>
  );
}

const peopleHint = "Öğrenci adı veya numarası";
const month = new Intl.DateTimeFormat("tr-TR-u-nu-latn", {
  month: "long",
  year: "numeric",
  timeZone: "UTC",
});

export function Payments() {
  const { can, open, data } = useApp();
  const [tab, setTab] = useListState("mali", 0);
  const charges: Column[] = [
    student,
    ["feeTypeName", "Ücret"],
    ["period", "Dönem", (r) => month.format(new Date(r.period.slice(0, 10)))],
    when("dueDate", "Vade", false),
    amount("amount", "Tutar"),
    amount("paid", "Ödenen"),
    amount("balance", "Bakiye"),
    [
      "overdue",
      "Durum",
      (r) => (
        <Status
          value={
            r.overdue
              ? "Gecikmiş"
              : !r.balance
                ? "Ödendi"
                : r.paid
                  ? "Kısmi"
                  : "Bekliyor"
          }
        />
      ),
    ],
  ];
  if (can("payments"))
    charges.push(
      action((r) =>
        r.balance > 0 ? (
          <button
            className="link"
            onClick={() =>
              open("payments", { studentId: r.studentId, chargeId: r.id })
            }
          >
            Ödeme al
          </button>
        ) : (
          "—"
        ),
      ),
    );
  const payments: Column[] = [
    student,
    ["id", "Makbuz no"],
    when("paidAt", "Ödeme zamanı"),
    amount("amount", "Tutar"),
    [
      "reversedAt",
      "Durum",
      (r) => <Status value={r.reversalId ? "İptal" : "Geçerli"} />,
    ],
    [
      "reason",
      "İptal bilgisi",
      (r) =>
        r.reversalId ? (
          <span className="op-note">
            {date(r.reversedAt, true)} · {r.reason}
          </span>
        ) : (
          "—"
        ),
    ],
  ];
  if (can("reverse"))
    payments.push(
      action((r) =>
        !r.reversalId ? (
          <button className="link" onClick={() => open("reverse", r)}>
            İptal et
          </button>
        ) : (
          "—"
        ),
      ),
    );
  return (
    <div className="stack">
      <Title
        title="Ücretler ve Ödemeler"
        subtitle={`Vadesi geçen borçlar ${date(data.asOf)} tarihine göre hesaplanır.`}
      >
        <Start kind="charges">Ücret ekle</Start>
        <Start kind="payments" primary>
          Ödeme al
        </Start>
      </Title>
      <Tabs
        labels={["Tahakkuklar", "Ödemeler"]}
        selected={tab}
        change={setTab}
      />
      {!tab ? (
        <Grid
          name="Tahakkuklar"
          rows={data.charges}
          columns={charges}
          hint={peopleHint}
          filters={{
            overdue: ["Vadesi geçenler", (r) => r.overdue],
            open: ["Borcu olanlar", (r) => r.balance > 0],
            partial: ["Kısmi ödenenler", (r) => r.paid > 0 && r.balance > 0],
            paid: ["Ödenenler", (r) => !r.balance],
          }}
          total={(rows) => (
            <strong>
              Kalan {money(rows.reduce((s, r) => s + r.balance, 0))}
            </strong>
          )}
        />
      ) : (
        <Grid
          name="Ödemeler"
          rows={data.payments}
          columns={payments}
          hint={peopleHint}
          filters={{
            valid: ["Geçerli", (r) => !r.reversalId],
            reversed: ["İptal edilenler", (r) => r.reversalId],
          }}
          total={(rows) => (
            <strong>
              Net{" "}
              {money(
                rows.reduce((s, r) => s + (r.reversalId ? 0 : r.amount), 0),
              )}
            </strong>
          )}
        />
      )}
    </div>
  );
}

export function Placements() {
  const { data, can, open } = useApp();
  const columns: Column[] = [
    student,
    bed,
    when("startAt", "Başlangıç"),
    when("endAt", "Bitiş"),
    ["active", "Durum", (r) => <Status value={r.endAt ? "Kapalı" : "Aktif"} />],
  ];
  if (can("transfer"))
    columns.push(
      action((r) => {
        const resident = data.residents.find((s) => s.placementId === r.id);
        return resident ? (
          <div className="op-actions">
            <button className="link" onClick={() => open("transfer", resident)}>
              Oda değiştir
            </button>
            <button
              className="link"
              onClick={() => open("check-out", resident)}
            >
              Ayrılış
            </button>
          </div>
        ) : (
          "—"
        );
      }),
    );
  return (
    <div className="stack">
      <Title
        title="Yerleştirmeler"
        subtitle="Güncel yatak atamaları ve oda değişikliği geçmişi."
      >
        <Start kind="transfer">Oda değiştir</Start>
        <Start kind="check-in" primary>
          Yatak ata
        </Start>
      </Title>
      <Grid
        name="Yerleştirmeler"
        rows={data.placements.map((r) => ({ ...r, active: !r.endAt }))}
        columns={columns}
        hint="Ad, numara veya yatak"
        filters={{
          active: ["Aktif atamalar", (r) => r.active],
          closed: ["Kapalı atamalar", (r) => !r.active],
        }}
      />
    </div>
  );
}

export function Leaves() {
  const { data, can, open } = useApp();
  const columns: Column[] = [
    student,
    when("startAt", "Başlangıç"),
    when("endAt", "Bitiş"),
    ["reason", "Gerekçe", (r) => <span className="op-note">{r.reason}</span>],
    ["status", "Durum", (r) => <Status value={r.status} />],
  ];
  if (can("decide"))
    columns.push(
      action((r) => {
        const decide = (next: string, label: string) => (
          <button
            className="link"
            onClick={() => open("decide", { ...r, next })}
          >
            {label}
          </button>
        );
        if (r.status === "Taslak")
          return (
            <div className="op-actions">
              {decide("Bekliyor", "Onaya gönder")}
              <button className="link" onClick={() => open("delete-draft", r)}>
                Taslağı sil
              </button>
            </div>
          );
        if (r.status === "Bekliyor")
          return (
            <div className="op-actions">
              {decide("Onaylandı", "Onayla")}
              {decide("Reddedildi", "Reddet")}
              {decide("İptal", "İptal et")}
            </div>
          );
        return r.status === "Onaylandı" &&
          data.residents.some((s) => s.stayId === r.stayId)
          ? decide("İptal", "İptal et")
          : "—";
      }),
    );
  return (
    <div className="stack">
      <Title
        title="İzinler"
        subtitle="Taslakları onaya gönderin ve izin kararlarını takip edin."
      >
        <Start kind="leaves" primary>
          İzin talebi oluştur
        </Start>
      </Title>
      <Grid
        name="İzinler"
        rows={data.leaves}
        columns={columns}
        hint={peopleHint}
        filters={{
          pending: ["Onay bekleyenler", (r) => r.status === "Bekliyor"],
          active: ["Şu anda izinli", (r) => r.active],
          draft: ["Taslaklar", (r) => r.status === "Taslak"],
          accepted: ["Onaylananlar", (r) => r.status === "Onaylandı"],
          denied: ["Reddedilenler", (r) => r.status === "Reddedildi"],
          cancelled: ["İptal edilenler", (r) => r.status === "İptal"],
        }}
      />
    </div>
  );
}

export function Gate() {
  const { data } = useApp();
  return (
    <div className="stack">
      <Title
        title="Giriş Çıkış"
        subtitle="Geçici çıkışta yatak korunur. Kesin ayrılış için öğrenci profilini açın."
      >
        <Start kind="gate" primary>
          Geçiş kaydet
        </Start>
      </Title>
      <Grid
        name="Kapı hareketleri"
        rows={data.gates}
        hint={peopleHint}
        columns={[
          student,
          when("eventAt", "Geçiş zamanı"),
          ["direction", "Yön", (r) => <Status value={r.direction} />],
        ]}
        filters={{
          enter: ["Girişler", (r) => r.direction === "Giriş"],
          exit: ["Çıkışlar", (r) => r.direction === "Çıkış"],
        }}
      />
    </div>
  );
}

export function Staff() {
  const { can, open, data } = useApp();
  const [tab, setTab] = useListState("ekip", 0);
  const staff: Column[] = [
    ["code", "Sicil no"],
    ["name", "Ad soyad"],
    ["assignmentCount", "Görev sayısı"],
  ];
  const duties: Column[] = [["name", "Görev adı"]];
  if (can("staff")) {
    staff.push(
      action((r) => (
        <div className="op-actions">
          <button className="link" onClick={() => open("staff", r)}>
            Düzenle
          </button>
          <button
            className="link"
            onClick={() => open("assignments", { staffId: r.id })}
          >
            Görev ata
          </button>
        </div>
      )),
    );
    duties.push(
      action((r) => (
        <button className="link" onClick={() => open("duties", r)}>
          Düzenle
        </button>
      )),
    );
  }
  return (
    <div className="stack">
      <Title
        title="Personel ve Görevler"
        subtitle="Personel kayıtları, görev tanımları ve çalışma saatleri."
      >
        <Start kind="staff">Personel ekle</Start>
        <Start kind="duties">Görev tanımla</Start>
        <Start kind="assignments" primary>
          Görev ata
        </Start>
      </Title>
      <Tabs
        labels={["Personel", "Görev çizelgesi", "Görev tanımları"]}
        selected={tab}
        change={setTab}
      />
      {tab === 0 && (
        <Grid
          name="Personel"
          rows={data.staff}
          columns={staff}
          hint="Ad veya sicil numarası"
          filters={{
            idle: ["Ataması olmayanlar", (r) => !r.assignmentCount],
            assigned: ["Görev atananlar", (r) => r.assignmentCount > 0],
          }}
        />
      )}
      {tab === 1 && (
        <Grid
          name="Görev çizelgesi"
          rows={data.assignments}
          columns={[
            ["staffName", "Personel"],
            ["dutyName", "Görev"],
            when("startAt", "Başlangıç"),
            when("endAt", "Bitiş"),
          ]}
          filters={{
            active: [
              "Devam eden",
              (r) => r.startAt <= data.asOf && data.asOf < r.endAt,
            ],
            past: ["Tamamlanan", (r) => r.endAt <= data.asOf],
            next: ["Yaklaşan", (r) => r.startAt > data.asOf],
          }}
        />
      )}
      {tab === 2 && (
        <Grid name="Görev tanımları" rows={data.duties} columns={duties} />
      )}
    </div>
  );
}

const reports = [
  [
    "Gün sonu doluluğu",
    "Seçilen günün sonunda her odada kalan öğrenci sayısı.",
  ],
  ["Boş yataklar", "Şu anda hizmete açık ve atama yapılabilecek yataklar."],
  ["Güncel yerleşim", "Açık ataması bulunan öğrenciler ve yatakları."],
  ["Oda kapasitesi", "Kullanılabilir, dolu ve boş yatak sayıları."],
  ["Tam dolu odalar", "Kullanılabilir yataklarının tamamı dolu olan odalar."],
  [
    "Yurtta kalmayan öğrenciler",
    "Açık konaklaması olmayan tüm kayıtlı öğrenciler.",
  ],
  ["Yatak geçmişi", "1043 numaralı öğrencinin kronolojik atamaları."],
  [
    "Öğrenci bakiyeleri",
    "İptal edilen ödemeler düşüldükten sonra her öğrencinin kalan borcu.",
  ],
  [
    "Vadesi geçmiş ücretler",
    "15 Ekim 2026 gün sonunda vadesi geçmiş bakiyeler. Düzenleme zamanı bilinmeyen eski tahakkuklar hariçtir.",
  ],
  [
    "Ödeme istatistikleri",
    "1 Eylül – 31 Ekim 2026 arasındaki geçerli ödemeler.",
  ],
  [
    "İzinli öğrenciler",
    "15 Ekim 2026 saat 12.00’de onaylı izni süren öğrenciler. Yalnız o an için belgelenmiş kararlar gösterilir.",
  ],
  ["Son geçişler", "Kapı hareketi bulunmayanlar dahil tüm güncel sakinler."],
  [
    "Görev dağılımı",
    "Görev almayanlar dahil her personelin toplam atama sayısı.",
  ],
  [
    "Borçlu ayrılanlar",
    "1 Eylül – 31 Ekim 2026 arasında ayrılıp hâlâ borcu bulunan öğrenciler.",
  ],
];
const captions: Record<string, string> = {
  "öğrenci no": "Öğrenci no",
  numara: "Öğrenci no",
  adSoyad: "Ad soyad",
  kalanOgrenci: "Kalan öğrenci",
  gecikmeGunu: "Gecikme (gün)",
  enAz: "En düşük",
  enCok: "En yüksek",
  baslangic: "Başlangıç",
  bitis: "Bitiş",
  sonHareket: "Son hareket",
  hareketAni: "Geçiş zamanı",
  personelKodu: "Sicil no",
  gorevSayisi: "Görev sayısı",
  ayrilmaAni: "Ayrılış zamanı",
};
function reportColumn(key: string): Column {
  const title =
    captions[key] ?? key[0].toLocaleUpperCase("tr-TR") + key.slice(1);
  if (
    [
      "tahakkuk",
      "net ödeme",
      "bakiye",
      "kalan",
      "ortalama",
      "enAz",
      "enCok",
    ].includes(key)
  )
    return [
      key,
      title,
      (row) => (row[key] == null ? "—" : money(row[key])),
      true,
    ];
  if (
    [
      "başlangıç",
      "bitiş",
      "baslangic",
      "bitis",
      "hareketAni",
      "ayrilmaAni",
      "vade",
    ].includes(key)
  )
    return when(key, title, key !== "vade");
  return [key, title];
}

function Result({ path, report }: { path: string; report: number }) {
  const [rows, setRows] = useState<Row[]>();
  const [error, setError] = useState("");
  const [load, reload] = useState(0);
  useEffect(() => {
    const controller = new AbortController();
    api<Row[]>(path, undefined, controller.signal)
      .then((list) => {
        if (!controller.signal.aborted) setRows(list);
      })
      .catch((e) => {
        if (!controller.signal.aborted) setError(e.message);
      });
    return () => controller.abort();
  }, [path, load]);
  if (error)
    return (
      <Failure
        error={error}
        retry={() => {
          setError("");
          reload(load + 1);
        }}
      />
    );
  if (!rows) return <Loading />;
  const columns: Column[] =
    report === 1
      ? [
          ["blockCode", "Bina"],
          ["roomNumber", "Oda"],
          ["bedCode", "Yatak no"],
          bed,
          ["state", "Durum", (r) => <Status value={r.state} />],
        ]
      : Object.keys(rows[0] ?? {}).map(reportColumn);
  return (
    <Grid
      name={reports[report][0]}
      rows={rows}
      columns={columns}
      total={(list) => {
        const sum = (key: string) => list.reduce((n, row) => n + row[key], 0);
        if (report === 0) return <strong>{sum("kalanOgrenci")} öğrenci</strong>;
        if (report === 7) return <strong>Bakiye {money(sum("bakiye"))}</strong>;
        if (report === 8 || report === 13)
          return <strong>Kalan {money(sum("kalan"))}</strong>;
        return null;
      }}
    />
  );
}

export function Reports() {
  const { data, revision, refresh } = useApp();
  const [filters, setFilters] = useSearchParams();
  const index = Number(filters.get("rapor"));
  const report = Number.isInteger(index) && reports[index] ? index : 0;
  const today = data.asOf.slice(0, 10);
  const asOf = filters.get("asOf") ?? today;
  const block = filters.get("blockId") ?? "";
  const [year, month, day] = asOf.split("-").map(Number);
  const leap = year % 4 === 0 && (year % 100 !== 0 || year % 400 === 0);
  const days = [0, 31, leap ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
  const validDate =
    /^[0-9]{4}-[0-9]{2}-[0-9]{2}$/.test(asOf) &&
    year > 0 &&
    day >= 1 &&
    day <= days[month];
  const dateError = !validDate
    ? "Geçerli bir rapor günü seçin."
    : asOf > today
      ? "İstanbul saatine göre bugün veya daha eski bir gün seçin."
      : "";

  function changeFilter(key: string, value: string) {
    const next = new URLSearchParams(filters);
    if (value === "" && key !== "asOf") next.delete(key);
    else next.set(key, value);
    setFilters(next, { replace: true, preventScrollReset: true });
  }

  useEffect(() => {
    // Sunucunun İstanbul duvar saatini kullan. Yalnızca gün belirtilmediyse
    // yeni gün seçilir. Kullanıcının belirlediği tarih ve bina korunur.
    const [hour, minute, second] = data.asOf.slice(11).split(":").map(Number);
    const elapsed = (hour * 3600 + minute * 60 + second) * 1000;
    if (!Number.isFinite(elapsed) || elapsed < 0 || elapsed >= 86400000) return;
    const timer = window.setTimeout(refresh, 86400000 - elapsed + 100);
    return () => window.clearTimeout(timer);
  }, [data.asOf, refresh]);

  const query = new URLSearchParams();
  if (!report) query.set("asOf", asOf);
  if (block) query.set("blockId", block);
  const path =
    report > 1
      ? "/reports/" + (report - 1)
      : (report ? "/availability" : "/report") +
        (query.size ? "?" + query.toString() : "");
  return (
    <div className="stack">
      <Title
        title="Raporlar"
        subtitle="Tarihe göre doluluğu inceleyin veya bir sorgu seçin."
      />
      <section className="panel op-report">
        <div className="toolbar">
          <label className="field">
            Rapor
            <select
              value={report}
              onChange={(e) => changeFilter("rapor", e.target.value)}
            >
              {reports.map(([label], i) => (
                <option value={i} key={label}>
                  {i > 1 ? "Q" + String(i - 1).padStart(2, "0") + " · " : ""}
                  {label}
                </option>
              ))}
            </select>
          </label>
          {report < 2 && (
            <label className="field">
              Bina
              <select
                value={block}
                onChange={(e) => changeFilter("blockId", e.target.value)}
              >
                <option value="">Tüm binalar</option>
                {data.blocks.map((b) => (
                  <option key={b.id} value={b.id}>
                    {b.code} · {b.name}
                  </option>
                ))}
              </select>
            </label>
          )}
          {!report && (
            <label className="field">
              Gün
              <input
                type="date"
                value={validDate ? asOf : ""}
                required
                max={today}
                aria-invalid={!!dateError}
                aria-describedby={dateError ? "report-day-error" : undefined}
                onChange={(e) => changeFilter("asOf", e.target.value)}
              />
            </label>
          )}
        </div>
        <p className="muted">{reports[report][1]}</p>
      </section>
      {!report && dateError ? (
        <p role="alert" className="error" id="report-day-error">
          {dateError}
        </p>
      ) : (
        <Result key={path + ":" + revision} path={path} report={report} />
      )}
    </div>
  );
}
