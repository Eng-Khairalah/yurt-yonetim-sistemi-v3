import { useEffect, useLayoutEffect, useRef, useState } from "react";
import type { ReactNode } from "react";
import { Link, useLocation, useNavigate, useParams } from "react-router-dom";
import {
  ArrowDownAZ,
  ArrowLeft,
  ArrowUpAZ,
  BedDouble,
  Building2,
  ChevronLeft,
  ChevronRight,
  CircleCheck,
  CircleUserRound,
  DoorOpen,
  Pencil,
  Plus,
  Search,
  UserPlus,
  Wrench,
} from "lucide-react";
import {
  api,
  Avatar,
  date,
  digits,
  Empty,
  Failure,
  Loading,
  money,
  Status,
  Title,
  useApp,
} from "./shared";
import type { Row, User } from "./shared";
import "./directory.css";

type Query = {
  q: string;
  filter: string;
  blockId: number | null;
  sort: string;
  desc: boolean;
  page: number;
  pageSize: number;
};
type Page = { items: Row[]; total: number; page: number; pageSize: number };
type Entry = { query?: Query; page?: Page; detail?: Row; left?: number };

// Arama metni ve listeyi yalnızca oturum nesnesi yaşadığı sürece bellekte tut.
// Geri gezinmede ilk çizim, tarayıcının kaydırma konumunu geri yükleyebileceği yükseklikte olur.
const historyCache = new WeakMap<User, Map<string, Entry>>();
function remember(user: User, key: string, entry: Entry) {
  const cache = historyCache.get(user) ?? new Map<string, Entry>();
  if (!historyCache.has(user)) historyCache.set(user, cache);
  cache.delete(key);
  cache.set(key, entry);
  if (cache.size > 32) cache.delete(cache.keys().next().value!);
}

const roomFilters = [
  ["all", "Tüm odalar"],
  ["available", "Boş yatağı olan"],
  ["occupied", "Öğrenci kalan"],
  ["full", "Tam dolu"],
  ["disabled", "Kapalı"],
];
const studentFilters = [
  ["all", "Tüm öğrenciler"],
  ["active", "Yurtta kalan"],
  ["inactive", "Konaklamayan"],
  ["debt", "Borcu olan"],
];
const roomSorts = [
  ["label", "Oda kodu"],
  ["number", "Oda numarası"],
  ["capacity", "Kapasite"],
  ["occupied", "Dolu yatak"],
  ["available", "Boş yatak"],
];
const studentSorts = [
  ["number", "Öğrenci no"],
  ["name", "Ad soyad"],
  ["bed", "Yatak"],
  ["balance", "Bakiye"],
];

export function Students() {
  return <Directory key={useLocation().key} rooms={false} />;
}

export function Rooms() {
  return <Directory key={useLocation().key} rooms />;
}

function Directory({ rooms }: { rooms: boolean }) {
  const { user, can, open, revision, data } = useApp();
  const { key, search, pathname } = useLocation();
  const navigate = useNavigate();
  const filters = rooms ? roomFilters : studentFilters;
  const sorts = rooms ? roomSorts : studentSorts;
  const fromDashboard = new URLSearchParams(search).get("filter");
  const defaults: Query = {
    q: "",
    filter: "all",
    sort: rooms ? "label" : "number",
    desc: false,
    blockId:
      data.blocks.find(
        (b) => b.id === Number(new URLSearchParams(search).get("bina")),
      )?.id ?? null,
    page: 1,
    pageSize: 20,
  };
  const [saved] = useState(() => historyCache.get(user)?.get(key));
  const [query, setQuery] = useState<Query>(
    () =>
      saved?.query ?? {
        ...defaults,
        filter:
          filters.find(([value]) => value === fromDashboard)?.[0] ?? "all",
      },
  );
  const [page, setPage] = useState<Page | undefined>(saved?.page);
  const [error, setError] = useState("");
  const [pending, setPending] = useState(true);
  const table = useRef<HTMLDivElement>(null);
  const searchInput = useRef<HTMLInputElement>(null);
  const top = useRef<HTMLDivElement>(null);
  const initialLeft = useRef(saved?.left ?? 0);

  useLayoutEffect(() => {
    if (table.current) table.current.scrollLeft = initialLeft.current;
  }, []);

  useLayoutEffect(() => {
    const viewport = table.current;
    return () =>
      remember(user, key, { query, page, left: viewport?.scrollLeft ?? 0 });
  }, [user, key, query, page]);

  useEffect(() => {
    const abort = new AbortController();
    const timer = window.setTimeout(
      async () => {
        try {
          const result = await api<Page>(
            rooms ? "/rooms/search" : "/students/search",
            query,
            abort.signal,
          );
          if (abort.signal.aborted) return;
          const last = Math.max(1, Math.ceil(result.total / query.pageSize));
          if (query.page > last) {
            setQuery({ ...query, page: last });
            return;
          }
          setPage(result);
          setError("");
        } catch (e) {
          if (!abort.signal.aborted) setError((e as Error).message);
        } finally {
          if (!abort.signal.aborted) setPending(false);
        }
      },
      query.q ? 220 : 0,
    );
    return () => {
      abort.abort();
      window.clearTimeout(timer);
    };
  }, [rooms, revision, query]);

  function update(patch: Partial<Query>) {
    setPending(true);
    setError("");
    setQuery((prev) => ({ ...prev, page: 1, ...patch }));
  }

  function reset() {
    if (fromDashboard)
      navigate(pathname, { replace: true, preventScrollReset: true });
    else {
      update(defaults);
      searchInput.current?.focus();
    }
  }

  function turn(next: number) {
    update({ page: next });
    top.current?.focus({ preventScroll: true });
    top.current?.scrollIntoView({ block: "start" });
  }

  const total = page?.total ?? 0;
  const start = page ? (page.page - 1) * page.pageSize : 0;
  const hasFilter = !!(query.q || query.blockId || query.filter !== "all");
  const selected = data.blocks.find((b) => b.id === query.blockId);
  const entity = rooms ? "oda" : "öğrenci";
  const vacancies =
    rooms && query.filter === "available" && !query.q
      ? data.blocks.reduce(
          (sum, b) =>
            sum + (!query.blockId || query.blockId === b.id ? b.available : 0),
          0,
        )
      : null;
  return (
    <div className="stack directory">
      {rooms ? (
        <Title
          title="Odalar ve Yataklar"
          subtitle="Binalar, oda kapasitesi ve güncel yatak durumu"
        >
          {can("blocks") && (
            <button className="btn" onClick={() => open("blocks")}>
              <Building2 size={18} />
              Yeni bina
            </button>
          )}
          {can("rooms") && data.blocks.length > 0 && (
            <button
              className="btn primary"
              onClick={() =>
                open("rooms", { blockId: query.blockId ?? undefined })
              }
            >
              <Plus size={18} />
              Yeni oda
            </button>
          )}
        </Title>
      ) : (
        <Title
          title="Öğrenciler"
          subtitle="Öğrenci kayıtları, konaklama ve borç bilgileri"
        >
          {can("students") && (
            <button className="btn primary" onClick={() => open("students")}>
              <UserPlus size={18} />
              Yeni öğrenci
            </button>
          )}
        </Title>
      )}
      <div className="panel directory-index" ref={top} tabIndex={-1}>
        <div className="directory-filters">
          <label className="directory-search">
            <Search size={18} aria-hidden="true" />
            <input
              type="search"
              ref={searchInput}
              aria-label={rooms ? "Oda ara" : "Öğrenci ara"}
              placeholder={
                rooms ? "Bina veya oda kodu ara" : "Ad, numara veya yatak ara"
              }
              value={query.q}
              maxLength={150}
              onChange={(e) => update({ q: digits(e.target.value) })}
            />
          </label>
          <select
            value={query.blockId ?? ""}
            aria-label="Bina"
            onChange={(e) =>
              update({ blockId: Number(e.target.value) || null })
            }
          >
            <option value="">Tüm binalar</option>
            {data.blocks.map((b) => (
              <option key={b.id} value={b.id}>
                {b.code} · {b.name}
              </option>
            ))}
          </select>
          <select
            value={query.filter}
            aria-label={rooms ? "Oda durumu" : "Konaklama durumu"}
            onChange={(e) => update({ filter: e.target.value })}
          >
            {filters.map(([v, name]) => (
              <option key={v} value={v}>
                {name}
              </option>
            ))}
          </select>
          <div className="directory-sort">
            <select
              aria-label="Sıralama ölçütü"
              value={query.sort}
              onChange={(e) => update({ sort: e.target.value })}
            >
              {sorts.map(([v, name]) => (
                <option key={v} value={v}>
                  {name}
                </option>
              ))}
            </select>
            <button
              className="btn"
              aria-label={query.desc ? "Artan sırala" : "Azalan sırala"}
              title={query.desc ? "Azalan" : "Artan"}
              onClick={() => update({ desc: !query.desc })}
            >
              {query.desc ? <ArrowUpAZ size={18} /> : <ArrowDownAZ size={18} />}
            </button>
          </div>
        </div>
        <div className="directory-meta">
          <span role="status">
            {error
              ? "Liste alınamadı"
              : pending
                ? "Aranıyor…"
                : `${total} ${entity}${vacancies === null ? "" : " · " + vacancies + " boş yatak"}`}
          </span>
          {hasFilter && (
            <span className="directory-criteria">
              {[
                query.q,
                selected?.code,
                query.filter !== "all" &&
                  filters.find(([v]) => v === query.filter)?.[1],
              ]
                .filter(Boolean)
                .join(" · ")}
            </span>
          )}
          {rooms && selected && can("blocks") && (
            <button className="link" onClick={() => open("blocks", selected)}>
              Binayı düzenle
            </button>
          )}
          <button className="link" onClick={reset}>
            Sıfırla
          </button>
        </div>
        {error ? (
          <Failure error={error} retry={() => update(query)} />
        ) : !page ? (
          <Loading />
        ) : !page.items.length ? (
          <Empty
            text={
              hasFilter
                ? "Eşleşen kayıt bulunamadı. Filtreleri sıfırlayıp yeniden deneyin."
                : rooms
                  ? "Henüz oda yok. Önce bina, ardından oda ekleyin."
                  : "Henüz öğrenci kaydı yok."
            }
          />
        ) : (
          <>
            <div
              className="table-wrap"
              ref={table}
              aria-busy={pending}
              inert={pending}
              tabIndex={0}
              role="region"
              aria-label={rooms ? "Oda listesi" : "Öğrenci listesi"}
            >
              {rooms ? (
                <RoomRows items={page.items} />
              ) : (
                <StudentRows items={page.items} />
              )}
            </div>
            <div className="directory-pages">
              <span>
                {start + 1}–{start + page.items.length} / {total} {entity}
              </span>
              <label>
                Sayfa boyutu
                <select
                  aria-label="Sayfa boyutu"
                  value={query.pageSize}
                  onChange={(e) => update({ pageSize: Number(e.target.value) })}
                >
                  {[10, 20, 50, 100].map((n) => (
                    <option value={n} key={n}>
                      {n}
                    </option>
                  ))}
                </select>
              </label>
              <div>
                <button
                  className="btn"
                  aria-label="Önceki sayfa"
                  disabled={pending || page.page <= 1}
                  onClick={() => turn(page.page - 1)}
                >
                  <ChevronLeft size={17} />
                </button>
                <span>
                  {page.page} / {Math.ceil(total / page.pageSize)}
                </span>
                <button
                  className="btn"
                  aria-label="Sonraki sayfa"
                  disabled={pending || start + page.items.length >= total}
                  onClick={() => turn(page.page + 1)}
                >
                  <ChevronRight size={17} />
                </button>
              </div>
            </div>
          </>
        )}
      </div>
    </div>
  );
}

function StudentRows({ items }: { items: Row[] }) {
  const { can, open } = useApp();
  return (
    <table>
      <thead>
        <tr>
          <th>Öğrenci</th>
          <th>Öğrenci no</th>
          <th>Konaklama</th>
          <th>Yatak</th>
          <th className="amount">Bakiye</th>
          <th>İşlemler</th>
        </tr>
      </thead>
      <tbody>
        {items.map((s) => {
          const action = s.stayId ? "transfer" : "check-in";
          return (
            <tr key={s.id}>
              <td>
                <Link
                  to={`/ogrenciler/${s.id}`}
                  className="person directory-name"
                  state={{ directoryBack: "Öğrenciler" }}
                >
                  <Avatar name={s.name} />
                  <span>{s.name}</span>
                </Link>
              </td>
              <td>{s.number}</td>
              <td>
                <Status value={s.stayId ? "Konaklıyor" : "Konaklamıyor"} />
              </td>
              <td>
                {s.label ? (
                  <Link
                    className="link"
                    to={`/odalar/${s.roomId}`}
                    state={{ directoryBack: "Öğrenciler" }}
                  >
                    {s.label}
                  </Link>
                ) : (
                  "—"
                )}
              </td>
              <td className="amount">{money(s.balance)}</td>
              <td>
                {can(action) ? (
                  <button className="link" onClick={() => open(action, s)}>
                    {s.stayId ? "Oda değiştir" : "Yatak ata"}
                  </button>
                ) : (
                  <Link
                    className="link"
                    to={`/ogrenciler/${s.id}`}
                    state={{ directoryBack: "Öğrenciler" }}
                  >
                    Profili aç
                  </Link>
                )}
              </td>
            </tr>
          );
        })}
      </tbody>
    </table>
  );
}

function RoomRows({ items }: { items: Row[] }) {
  const { open, can } = useApp();
  return (
    <table>
      <thead>
        <tr>
          <th>Oda</th>
          <th>Durum</th>
          <th>Kapasite</th>
          <th>Dolu</th>
          <th>Boş</th>
          <th>Doluluk</th>
          <th>İşlemler</th>
        </tr>
      </thead>
      <tbody>
        {items.map((r) => (
          <tr key={r.id}>
            <td>
              <Link
                className="link directory-name"
                to={`/odalar/${r.id}`}
                state={{ directoryBack: "Odalar ve Yataklar" }}
              >
                {r.label}
              </Link>
            </td>
            <td>
              <Status
                value={
                  !r.enabled
                    ? "Kapalı"
                    : !r.capacity
                      ? "Kullanılabilir yatak yok"
                      : !r.available
                        ? "Tam dolu"
                        : "Yer var"
                }
              />
            </td>
            <td>{r.capacity}</td>
            <td>{r.occupied}</td>
            <td>{r.available}</td>
            <td>
              {r.capacity ? (
                <progress
                  value={r.occupied}
                  max={r.capacity}
                  aria-label={`${r.label} doluluk`}
                />
              ) : (
                "—"
              )}
            </td>
            <td>
              <div className="directory-inline">
                <Link
                  className="link"
                  to={`/odalar/${r.id}`}
                  state={{ directoryBack: "Odalar ve Yataklar" }}
                >
                  Yatakları gör
                </Link>
                {can("rooms") && (
                  <button
                    className="icon-btn"
                    aria-label={`${r.label} odasını düzenle`}
                    onClick={() => open("rooms", r)}
                  >
                    <Pencil size={16} />
                  </button>
                )}
              </div>
            </td>
          </tr>
        ))}
      </tbody>
    </table>
  );
}

export function Profile() {
  return <Details key={useLocation().key} room={false} />;
}

export function RoomDetail() {
  return <Details key={useLocation().key} room />;
}

function Details({ room }: { room: boolean }) {
  const { id } = useParams();
  const { key, state } = useLocation();
  const {
    user,
    sync: { read },
    setStudent,
  } = useApp();
  const navigate = useNavigate();
  const [record, setRecord] = useState<Row | undefined>(
    () => historyCache.get(user)?.get(key)?.detail,
  );
  const [error, setError] = useState("");
  const [attempt, setAttempt] = useState(0);
  const back = state?.directoryBack;
  useEffect(() => {
    const abort = new AbortController();
    const recordId = encodeURIComponent(id ?? "");
    const detail = room
      ? Promise.all([
          read<Row>("/rooms/" + recordId, abort.signal),
          read<Row[]>("/beds?roomId=" + recordId, abort.signal),
        ]).then(([metadata, slots]) => ({ ...metadata, slots }))
      : read<Row>("/students/" + recordId, abort.signal);
    detail
      .then((row) => {
        if (abort.signal.aborted) return;
        setRecord(row);
        setError("");
        remember(user, key, { detail: row });
      })
      .catch((e) => {
        if (!abort.signal.aborted) setError(e.message);
      });
    return () => abort.abort();
  }, [id, room, user, read, key, attempt]);

  useEffect(() => {
    if (!room && record && !error) {
      setStudent(record.student);
      return () => setStudent();
    }
  }, [room, record, setStudent, error]);

  return (
    <div className="stack directory">
      {back ? (
        <button className="link directory-back" onClick={() => navigate(-1)}>
          <ArrowLeft size={17} />
          {back}
        </button>
      ) : (
        <Link
          className="link directory-back"
          to={room ? "/odalar" : "/ogrenciler"}
        >
          <ArrowLeft size={17} />
          {room ? "Odalar ve Yataklar" : "Öğrenciler"}
        </Link>
      )}
      {error ? (
        <Failure
          error={error}
          retry={() => {
            setError("");
            setAttempt((n) => n + 1);
          }}
        />
      ) : !record ? (
        <Loading />
      ) : room ? (
        <RoomInfo room={record} />
      ) : (
        <StudentInfo detail={record} />
      )}
    </div>
  );
}

function RoomInfo({ room }: { room: Row }) {
  const { open, can, data } = useApp();
  const block = data.blocks.find((b) => b.id === room.blockId);
  // Başlık sayıları ve kartlar aynı oda yanıtından hesaplanır.
  const slots: Row[] = room.slots;
  const occupied = slots.filter((b) => b.state === "Dolu").length;
  const available = slots.filter((b) => b.state === "Boş").length;
  return (
    <>
      <Title title={`${room.label} odası`} subtitle={block?.name}>
        {block && can("blocks") && (
          <button className="btn" onClick={() => open("blocks", block)}>
            Binayı düzenle
          </button>
        )}
        {can("rooms") && (
          <button className="btn" onClick={() => open("rooms", room)}>
            <Pencil size={16} />
            Odayı düzenle
          </button>
        )}
        {can("beds") && (
          <button
            className="btn primary"
            onClick={() => open("beds", { roomId: room.id, label: room.label })}
          >
            <Plus size={18} />
            Yatak ekle
          </button>
        )}
      </Title>
      <section className="panel">
        <div className="panel-head">
          <h2>Yataklar</h2>
          <span className="muted">
            {room.enabled
              ? `${occupied + available} kullanılabilir · ${occupied} dolu · ${available} boş`
              : "Oda kullanıma kapalı"}
          </span>
        </div>
        {!slots.length ? (
          <Empty text="Bu odada henüz yatak tanımlanmadı." />
        ) : (
          <ul className="directory-beds">
            {slots.map((b) => {
              const Icon = !b.enabled
                ? Wrench
                : b.studentId
                  ? CircleUserRound
                  : CircleCheck;
              return (
                <li key={b.id}>
                  <div className="directory-bed-label">
                    <Icon size={21} aria-hidden="true" />
                    <strong>{b.label}</strong>
                    <Status value={b.state} />
                  </div>
                  {b.studentId ? (
                    <Link
                      className="person directory-name"
                      to={`/ogrenciler/${b.studentId}`}
                      state={{ directoryBack: `${room.label} odası` }}
                    >
                      <Avatar name={b.studentName} />
                      <span>
                        {b.studentName}
                        <small>{b.studentNumber}</small>
                      </span>
                    </Link>
                  ) : !b.enabled ? (
                    <span className="muted">
                      {b.state === "Kaldırıldı"
                        ? "Kalıcı olarak kaldırıldı"
                        : room.enabled
                          ? "Yatak bakımda"
                          : "Oda kapalı"}
                    </span>
                  ) : (
                    can("check-in") && (
                      <button
                        className="link"
                        onClick={() =>
                          open("check-in", { preferredBedId: b.id })
                        }
                      >
                        Yatak ata
                      </button>
                    )
                  )}
                  {can("beds") && b.state !== "Kaldırıldı" && (
                    <button
                      className="icon-btn"
                      aria-label={`${b.label} yatağını düzenle`}
                      onClick={() =>
                        open("beds", {
                          ...b,
                          enabled: b.bedEnabled,
                          roomLabel: room.label,
                        })
                      }
                    >
                      <Pencil size={17} />
                    </button>
                  )}
                </li>
              );
            })}
          </ul>
        )}
      </section>
    </>
  );
}

function History({
  title,
  headers,
  items,
  cells,
  actions,
}: {
  title: string;
  headers: string[];
  items: Row[];
  cells: (r: Row) => ReactNode;
  actions?: ReactNode;
}) {
  return (
    <section className="panel">
      <div className="panel-head">
        <h2>{title}</h2>
        {actions}
      </div>
      {!items.length ? (
        <Empty text="Henüz kayıt yok." />
      ) : (
        <div
          className="table-wrap"
          tabIndex={0}
          role="region"
          aria-label={title}
        >
          <table>
            <thead>
              <tr>
                {headers.map((h) => (
                  <th
                    key={h}
                    className={
                      ["Tutar", "Bakiye", "Ödenen"].includes(h)
                        ? "amount"
                        : undefined
                    }
                  >
                    {h}
                  </th>
                ))}
              </tr>
            </thead>
            <tbody>
              {items.map((item) => (
                <tr key={item.id}>{cells(item)}</tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </section>
  );
}

import { AssignAdmission } from "./Admissions";
function StudentInfo({ detail }: { detail: Row }) {
  const { open, can } = useApp();
  const s = detail.student;
  const stay = detail.stays.find((r: Row) => r.id === s.stayId);
  const lastGate = detail.gates.find((r: Row) => r.stayId === s.stayId);
  const affected = detail.leaves.filter(
    (l: Row) =>
      l.stayId === s.stayId &&
      (["Taslak", "Bekliyor"].includes(l.status) ||
        (l.status === "Onaylandı" && l.endAt > detail.asOf)),
  );
  const roomLink = (r: Row) => (
    <Link
      className="link"
      to={`/odalar/${r.roomId}`}
      state={{ directoryBack: "Öğrenci profili" }}
    >
      {r.label}
    </Link>
  );
  return (
    <>
      <Title title={s.name} subtitle={`Öğrenci no · ${s.number}`}>
        {!stay && can("students") && (
          <AssignAdmission id={s.id} version={s.version} />
        )}
        {can("students") && (
          <button className="btn" onClick={() => open("students", s)}>
            <Pencil size={16} />
            Düzenle
          </button>
        )}
        {can("payments") && s.balance > 0 && (
          <button className="btn" onClick={() => open("payments", s)}>
            Ödeme al
          </button>
        )}
        {can("check-in") && (
          <button
            className="btn primary"
            onClick={() => open(stay ? "transfer" : "check-in", s)}
          >
            <BedDouble size={18} />
            {stay ? "Oda değiştir" : "Yatak ata"}
          </button>
        )}
      </Title>
      <section className="panel directory-overview">
        <dl>
          <div>
            <dt>Doğum tarihi</dt>
            <dd>{date(s.birthDate)}</dd>
          </div>
          <div>
            <dt>Telefon</dt>
            <dd>{s.phone || "Belirtilmedi"}</dd>
          </div>
          <div>
            <dt>Güncel yatak</dt>
            <dd>{s.label ? roomLink(s) : "Atanmadı"}</dd>
          </div>
          <div>
            <dt>Konaklama</dt>
            <dd>
              {stay ? (
                <Status
                  value={
                    lastGate?.direction === "Çıkış" ? "Geçici çıkış" : "Yurtta"
                  }
                />
              ) : detail.stays.length ? (
                <Status value="Ayrıldı" />
              ) : (
                "Başlamadı"
              )}
            </dd>
          </div>
          <div>
            <dt>Toplam borç</dt>
            <dd>{money(s.balance)}</dd>
          </div>
        </dl>
        {!stay && (
          <p className="muted">
            Açık konaklama yok.{" "}
            {can("check-in")
              ? "Yeni konaklamayı başlatmak için yatak atayın."
              : "Yatak atamasını operasyon ekibi yapabilir."}
          </p>
        )}
      </section>
      <History
        title="Yatak geçmişi"
        items={detail.placements}
        headers={["Yatak", "Başlangıç", "Bitiş"]}
        cells={(p) => (
          <>
            <td>{roomLink(p)}</td>
            <td>{date(p.startAt, true)}</td>
            <td>
              {p.endAt ? date(p.endAt, true) : <Status value="Devam ediyor" />}
            </td>
          </>
        )}
      />
      <History
        title="Konaklamalar"
        items={detail.stays}
        headers={["Yurda giriş", "Kesin ayrılış", "Bakiye"]}
        cells={(t) => (
          <>
            <td>{date(t.startAt, true)}</td>
            <td>{t.endAt ? date(t.endAt, true) : "Devam ediyor"}</td>
            <td className="amount">{money(t.balance)}</td>
          </>
        )}
      />
      <History
        title="Ücretler"
        items={detail.charges}
        headers={["Tür", "Dönem", "Vade", "Tutar", "Ödenen", "Bakiye", "Durum"]}
        actions={
          stay &&
          can("charges") && (
            <button className="btn" onClick={() => open("charges", s)}>
              Ücret ekle
            </button>
          )
        }
        cells={(c) => (
          <>
            <td>{c.feeTypeName}</td>
            <td>{date(c.period)}</td>
            <td>{date(c.dueDate)}</td>
            <td className="amount">{money(c.amount)}</td>
            <td className="amount">{money(c.paid)}</td>
            <td className="amount">{money(c.balance)}</td>
            <td>
              <div className="directory-inline">
                <Status
                  value={
                    c.balance === 0
                      ? "Ödendi"
                      : c.overdue
                        ? "Gecikmiş"
                        : c.paid
                          ? "Kısmi"
                          : "Bekliyor"
                  }
                />
                {can("payments") && c.balance > 0 && (
                  <button
                    className="link"
                    onClick={() =>
                      open("payments", { studentId: s.id, chargeId: c.id })
                    }
                  >
                    Ödeme al
                  </button>
                )}
              </div>
            </td>
          </>
        )}
      />
      <History
        title="Ödeme geçmişi"
        items={detail.payments}
        headers={["Tarih", "Tutar", "Durum", "İptal bilgisi"]}
        cells={(p) => (
          <>
            <td>{date(p.paidAt, true)}</td>
            <td className="amount">{money(p.amount)}</td>
            <td>
              <Status value={p.reversalId ? "İptal" : "Tahsil edildi"} />
            </td>
            <td>
              {p.reversalId ? (
                `${date(p.reversedAt, true)} · ${p.reason}`
              ) : can("reverse") ? (
                <button className="link" onClick={() => open("reverse", p)}>
                  Ödemeyi iptal et
                </button>
              ) : (
                "—"
              )}
            </td>
          </>
        )}
      />
      <History
        title="İzinler"
        items={detail.leaves}
        headers={["Başlangıç", "Bitiş", "Gerekçe", "Durum"]}
        actions={
          stay &&
          can("leaves") && (
            <button className="btn" onClick={() => open("leaves", s)}>
              İzin talebi oluştur
            </button>
          )
        }
        cells={(l) => (
          <>
            <td>{date(l.startAt, true)}</td>
            <td>{date(l.endAt, true)}</td>
            <td>{l.reason}</td>
            <td>
              <Status value={l.status} />
            </td>
          </>
        )}
      />
      <History
        title="Geçici giriş ve çıkışlar"
        items={detail.gates}
        headers={["Tarih ve saat", "Hareket"]}
        actions={
          stay &&
          can("gate") && (
            <button className="btn" onClick={() => open("gate", s)}>
              Hareket ekle
            </button>
          )
        }
        cells={(g) => (
          <>
            <td>{date(g.eventAt, true)}</td>
            <td>
              <Status value={g.direction} />
            </td>
          </>
        )}
      />
      {stay && (
        <section className="panel directory-checkout">
          <h2>Kesin ayrılış</h2>
          <p>
            {s.label} boşaltılır ve konaklama kapanır.{" "}
            {affected.length
              ? `${affected.length} izin kaydı iptal edilir.`
              : "İptal edilecek izin yok."}{" "}
            Bu konaklamadan kalan borç {money(s.stayBalance)}. Ayrılış borcu
            silmez.
          </p>
          {can("check-out") && (
            <button className="btn danger" onClick={() => open("check-out", s)}>
              <DoorOpen size={18} />
              Kesin ayrılış
            </button>
          )}
        </section>
      )}
    </>
  );
}
