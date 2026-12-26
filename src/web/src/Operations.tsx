import {downloadReport} from "./reportCsv";
import {Receipt, paymentDate} from "./Receipt";
import {
  cell,
  type Lists,
  type Person,
  type Address,
  type ReportRecord,
} from "./operationTypes";
import { ManagedLeave } from "./ManagedLeave";
import { CalendarField } from "./CalendarField";
import { useEffect, useState, useId, type ReactNode } from "react";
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
} from "./shared";
import { locationSearch } from "./location";
import "./operations.css";
import { DepartureQueue } from "./Departure";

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

type Column<T extends object> = [
  string,
  string,
  ((row: T) => ReactNode)?,
  boolean?,
];
type OperationList = keyof Lists;
type OperationResult<T> = {
  items: T[];
  page: number;
  total: number;
  amount: number;
};
function useOperationList<T>(source: OperationList | undefined, query: string) {
  const { revision, refresh } = useApp();
  const key = JSON.stringify([source, revision, query]);
  const [result, set] = useState<{
    key: string;
    value?: OperationResult<T>;
    error?: string;
  }>();
  useEffect(() => {
    if (!source) return;
    const controller = new AbortController();
    const timer = window.setTimeout(() => {
      api<OperationResult<T>>(
        "/operations/" + source + "/search",
        JSON.parse(query),
        controller.signal,
      )
        .then((value) => {
          if (!controller.signal.aborted) set({ key, value });
        })
        .catch((e) => {
          if (!controller.signal.aborted) set({ key, error: e.message });
        });
    }, 120);
    return () => {
      window.clearTimeout(timer);
      controller.abort();
    };
  }, [key, query, source]);
  return {
    page: result?.key === key ? result.value : undefined,
    error: result?.key === key ? result.error : undefined,
    refresh,
  };
}
type Filters = Record<string, string>;
const perPage = 20;
const student: Column<Person> = [
  "studentName",
  "Öğrenci",
  (row) => (
    <Link className="op-person" to={`/ogrenciler/${row.studentId}`}>
      <strong>{row.studentName}</strong>
      <span className="muted">{row.studentNumber}</span>
    </Link>
  ),
];
const bed: Column<Address> = [
  "label",
  "Yatak",
  (row) => (
    <Link className="link" to={`/odalar/${row.roomId}`}>
      {row.label}
    </Link>
  ),
];
const amount = (key: string, label: string): Column<object> => [
  key,
  label,
  (row) => money(Number(cell(row, key))),
  true,
];
const when = (key: string, label: string, time = true): Column<object> => [
  key,
  label,
  (row) => date(String(cell(row, key) ?? ""), time),
];
const action = <T extends object>(render: (row: T) => ReactNode): Column<T> => [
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
  children,
}: {
  labels: string[];
  selected: number;
  change: (i: number) => void;
  children: ReactNode;
}) {
  const id = useId();
  return (
    <>
      <div
        className="operation-tabs"
        role="tablist"
        aria-label={labels.join(" / ")}
      >
        {labels.map((label, i) => (
          <button
            type="button"
            key={label}
            id={id + "-tab-" + i}
            role="tab"
            aria-controls={id + "-panel-" + i}
            aria-selected={selected === i}
            tabIndex={selected === i ? 0 : -1}
            onClick={() => change(i)}
            onKeyDown={(e) => {
              const n = labels.length;
              const next = (
                {
                  ArrowLeft: (i + n - 1) % n,
                  ArrowRight: (i + 1) % n,
                  Home: 0,
                  End: n - 1,
                } as Record<string, number>
              )[e.key];
              if (typeof next !== "number") return;
              e.preventDefault();
              change(next);
              document.getElementById(id + "-tab-" + next)?.focus();
            }}
          >
            {label}
          </button>
        ))}
      </div>
      {labels.map((label, i) => (
        <div
          key={label}
          role="tabpanel"
          hidden={selected !== i}
          id={id + "-panel-" + i}
          aria-labelledby={id + "-tab-" + i}
        >
          {selected === i ? children : null}
        </div>
      ))}
    </>
  );
}

function Grid<
  K extends OperationList | "report",
  T extends object = K extends OperationList ? Lists[K] : ReportRecord,
>({
  name,
  rows = [],
  source,
  columns,
  filters = {},
  blockId,
  total,
  hint = "Listede ara",
}: {
  name: string;
  rows?: T[];
  source?: K & OperationList;
  columns: Column<T>[];
  filters?: Filters;
  blockId?: number;
  total?: (rows: T[]) => ReactNode;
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
  const remote = useOperationList<T>(
    source,
    JSON.stringify({ ...state, blockId, pageSize: perPage }),
  );
  const fields = columns
    .map(([key]) => key)
    .filter(Boolean)
    .concat("studentNumber");
  const list =
    remote.page?.items ??
    rows.filter((row) => {
      if (!term) return true;
      const block = String(cell(row, "blockCode") ?? cell(row, "bina") ?? "");
      const room = String(cell(row, "roomNumber") ?? cell(row, "oda") ?? "");
      if (block && room) {
        const found = search.matches(
          block,
          room,
          String(cell(row, "bedCode") ?? cell(row, "yatak") ?? ""),
        );
        if (found || search.exact) return found;
      }
      return fields.some((key) =>
        String(cell(row, key) ?? "")
          .toLocaleLowerCase("tr-TR")
          .includes(term),
      );
    });
  if (!source && state.sort)
    list.sort((a, b) => {
      const x = cell(a, state.sort),
        y = cell(b, state.sort);
      const delta =
        typeof x === "number" && typeof y === "number"
          ? x - y
          : String(x ?? "").localeCompare(String(y ?? ""), "tr-TR", {
              numeric: true,
            });
      return state.desc ? -delta : delta;
    });
  const count = remote.page?.total ?? list.length;
  const pages = Math.max(1, Math.ceil(count / perPage));
  const page = remote.page?.page ?? Math.min(state.page, pages);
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
            {Object.entries(filters).map(([key, label]) => (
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
          <span>{count} kayıt</span>
          {!source && (
            <button className="btn" disabled={!count} onClick={() =>
              downloadReport(name,columns.map(([,label])=>label),list.map(row=>
                columns.map(([key,,render])=>{
                  const raw=cell(row,key);
                  if(typeof raw==="number") return raw;
                  const value=render?.(row);
                  return typeof value==="string" ? value : String(raw??"");
                })
              ))
            }>CSV indir</button>
          )}
          {total?.(list)}
          {remote.page && (source === "charges" || source === "payments") && (
            <strong>
              {source === "charges" ? "Kalan" : "Net"}{" "}
              {money(remote.page.amount)}
            </strong>
          )}
        </div>
      </div>
      {remote.error ? (
        <Failure error={remote.error} retry={remote.refresh} />
      ) : source && !remote.page ? (
        <Loading />
      ) : !count ? (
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
              {(source ? list : list.slice(start, start + perPage)).map(
                (row, i) => (
                  <tr key={String(cell(row, "id") ?? start + i)}>
                    {columns.map(([key, label, render, numeric]) => (
                      <td
                        key={label}
                        className={numeric ? "amount" : undefined}
                      >
                        {render ? render(row) : (cell(row, key) ?? "—")}
                      </td>
                    ))}
                  </tr>
                ),
              )}
            </tbody>
          </table>
        </div>
      )}
      {pages > 1 && (
        <div className="op-pages">
          <span>
            {start + 1}–{Math.min(start + perPage, count)} / {count}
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
import { months, validDay } from "./calendar";

export function Payments() {
  const { can, open, data } = useApp();
  const [tab, setTab] = useListState("mali", 0);
  const charges: Column<Lists["charges"]>[] = [
    student,
    ["feeTypeName", "Ücret"],
    [
      "period",
      "Dönem",
      (r) =>
        months[Number(r.period.slice(5, 7)) - 1] + " " + r.period.slice(0, 4),
    ],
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
  const payments: Column<Lists["payments"]>[] = [
    student,
    [
      "id",
      "Makbuz no",
      (r) => (
        <>
          <Receipt payment={r} student={r.studentName+" · "+r.studentNumber}/> {r.paymentMode === "Demo" && <strong>Deneme ödemesi</strong>}
        </>
      ),
    ],
    ["paidAt", "Ödeme zamanı", r=>paymentDate(r.paidAt)],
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
      <Tabs labels={["Tahakkuklar", "Ödemeler"]} selected={tab} change={setTab}>
        {!tab ? (
          <Grid
            name="Tahakkuklar"
            source="charges"
            columns={charges}
            hint={peopleHint}
            filters={{
              overdue: "Vadesi geçenler",
              open: "Borcu olanlar",
              partial: "Kısmi ödenenler",
              paid: "Ödenenler",
            }}
          />
        ) : (
          <Grid
            name="Ödemeler"
            source="payments"
            columns={payments}
            hint={peopleHint}
            filters={{ valid: "Geçerli", reversed: "İptal edilenler" }}
          />
        )}
      </Tabs>
    </div>
  );
}

export function Placements() {
  const { can, open } = useApp();
  const columns: Column<Lists["placements"]>[] = [
    student,
    bed,
    when("startAt", "Başlangıç"),
    when("endAt", "Bitiş"),
    ["active", "Durum", (r) => <Status value={r.endAt ? "Kapalı" : "Aktif"} />],
  ];
  if (can("transfer"))
    columns.push(
      action((r) => {
        const resident = r.active
          ? { studentId: r.studentId, stayId: r.stayId, placementId: r.id }
          : undefined;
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
      <DepartureQueue />
      <Grid
        name="Yerleştirmeler"
        source="placements"
        columns={columns}
        hint="Ad, numara veya yatak"
        filters={{ active: "Aktif atamalar", closed: "Kapalı atamalar" }}
      />
    </div>
  );
}

export function Leaves() {
  const { can, open, refresh, toast } = useApp();
  const columns: Column<Lists["leaves"]>[] = [
    student,
    when("startAt", "Başlangıç"),
    when("endAt", "Bitiş"),
    ["reason", "Gerekçe", (r) => <span className="op-note">{r.reason}
      {r.rejectionReason && <small>Ret gerekçesi · {r.rejectionReason}</small>}</span>],
    ["status", "Durum", (r) => <>
      <Status value={r.status} />
      {r.expired && <span className="badge red">Süresi doldu</span>}
    </>],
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
              <ManagedLeave name={r.studentName} draft={r} done={message=>{toast(message);refresh();}} />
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
        return r.status === "Onaylandı" && r.openStay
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
        source="leaves"
        columns={columns}
        hint={peopleHint}
        filters={{
          pending: "Onay bekleyenler",
          active: "Şu anda izinli",
          draft: "Taslaklar",
          accepted: "Onaylananlar",
          denied: "Reddedilenler",
          cancelled: "İptal edilenler",
        }}
      />
    </div>
  );
}

export function Gate() {
  return (
    <div className="stack">
      <Title
        title="Giriş Çıkış"
        subtitle="Geçici çıkışta yatak korunur. Kesin ayrılış için öğrenci profilini açın."
      >
        <Start kind="gate" primary>
          Geçişi kaydet
        </Start>
      </Title>
      <Grid<"gates">
        name="Kapı hareketleri"
        source="gates"
        hint={peopleHint}
        columns={[
          student,
          when("eventAt", "Geçiş zamanı"),
          ["direction", "Yön", (r) => <Status value={r.direction} />],
        ]}
        filters={{ enter: "Girişler", exit: "Çıkışlar" }}
      />
    </div>
  );
}

export function Staff() {
  const { can, open, data } = useApp();
  const [params] = useSearchParams();
  const block = data.blocks.find((b) => b.id === Number(params.get("bina")));
  const [tab, setTab] = useListState(
    "ekip",
    block || params.get("cizelge") === "1" ? 1 : 0,
  );
  const staff: Column<Lists["staff"]>[] = [
    ["code", "Sicil no"],
    ["name", "Ad soyad"],
    ["assignmentCount", "Görev sayısı"],
  ];
  const duties: Column<Lists["duties"]>[] = [["name", "Görev adı"]];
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
        {block ? (
          <button
            className="btn primary"
            onClick={() => open("assignments", { blockId: block.id })}
          >
            Görev ata
          </button>
        ) : (
          <Start kind="assignments" primary>
            Görev ata
          </Start>
        )}
      </Title>
      <Tabs
        labels={["Personel", "Görev çizelgesi", "Görev tanımları"]}
        selected={tab}
        change={setTab}
      >
        {tab === 0 && (
          <Grid
            name="Personel"
            source="staff"
            columns={staff}
            hint="Ad veya sicil numarası"
            filters={{
              idle: "Ataması olmayanlar",
              assigned: "Görev atananlar",
            }}
          />
        )}
        {tab === 1 && (
          <>
            {block && (
              <div className="toolbar">
                <strong>{block.name}</strong>
                <Link className="btn" to="/binalar">
                  Binalara dön
                </Link>
                <Link className="btn" to="/personel?cizelge=1">
                  Tüm binalar
                </Link>
              </div>
            )}
            <Grid<"assignments">
              name="Görev çizelgesi"
              source="assignments"
              blockId={block?.id}
              columns={[
                ["staffName", "Personel"],
                ["scheduleType", "Tür"],
                ["dutyName", "Görev"],
                ["blockName", "Bina"],
                when("startAt", "Başlangıç"),
                when("endAt", "Bitiş"),
                action((r) =>
                  r.cancelledAt ? (
                    <span>İptal edildi · {r.cancelReason}</span>
                  ) : r.editable ? (
                    <div className="op-actions">
                      <button
                        className="link"
                        onClick={() => open("assignments", r)}
                      >
                        Düzenle
                      </button>
                      <button
                        className="link"
                        onClick={() =>
                          open("assignments", { ...r, cancel: true })
                        }
                      >
                        İptal et
                      </button>
                    </div>
                  ) : (
                    <span>
                      {r.endAt <= data.asOf ? "Tamamlandı" : "Devam ediyor"}
                    </span>
                  ),
                ),
              ]}
              filters={{
                cancelled: "İptal edilen",
                active: "Devam eden",
                past: "Tamamlanan",
                next: "Yaklaşan",
              }}
            />
          </>
        )}
        {tab === 2 && (
          <Grid name="Görev tanımları" source="duties" columns={duties} />
        )}
      </Tabs>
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
  ["Oda kapasitesi", "Fiziksel kapasite, dolu, boş, bakımda ve işletmeye açık yatak sayıları."],
  ["İşletme kapasitesi dolu odalar", "Hizmete açık yataklarının tamamı dolu olan odalar. Bakımdaki yataklar fiziksel kapasiteye dahildir."],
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
function reportColumn(key: string): Column<ReportRecord> {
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
      (row) => (row[key] == null ? "—" : money(Number(cell(row, key)))),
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
  const [rows, setRows] = useState<ReportRecord[]>();
  const [error, setError] = useState("");
  const [load, reload] = useState(0);
  useEffect(() => {
    const controller = new AbortController();
    api<ReportRecord[]>(path, undefined, controller.signal)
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
  const columns: Column<ReportRecord>[] =
    report === 1
      ? [
          ["blockCode", "Bina"],
          ["roomNumber", "Oda"],
          ["bedCode", "Yatak no"],
          [
            "label",
            "Yatak",
            (r) => (
              <Link className="link" to={"/odalar/" + r.roomId}>
                {r.label}
              </Link>
            ),
          ],
          ["state", "Durum", (r) => <Status value={String(r.state)} />],
        ]
      : Object.keys(rows[0] ?? {}).map(reportColumn);
  return (
    <Grid<"report">
      name={reports[report][0]}
      rows={rows}
      columns={columns}
      total={(list) => {
        const sum = (key: string) =>
          list.reduce((n, row) => n + Number(row[key]), 0);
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
  const validDate = validDay(asOf);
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
            <CalendarField
              kind="day"
              label="Gün"
              max={today}
              value={validDate ? asOf : ""}
              error={dateError}
              onChange={(v) => changeFilter("asOf", v)}
            />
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
