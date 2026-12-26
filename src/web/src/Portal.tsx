import { ThemeSelector } from "./ThemeSelector";
import { useEffect, useState } from "react";
import { Link, Navigate, useLocation } from "react-router-dom";
import { Building2, LogOut, RefreshCw, Menu } from "lucide-react";
import { api, money, Loading, Failure, Modal, date, type User } from "./shared";
import { HomeLink, Navigation, destinations } from "./Navigation";
import { ManagedLeave } from "./ManagedLeave";
import { PortalLeaves } from "./PortalLeaves";
import { Notifications } from "./Notifications";
import { Admissions, StudentLink } from "./Admissions";
import { Moves } from "./Moves";
import { Tickets } from "./Tickets";
import { Internet } from "./Internet";
import { Programs } from "./Programs";
import { OwnPassword } from "./OwnPassword";
import { useWorkspaceRefresh } from "./freshness";
import "./portal.css";
import { BuildingRooms } from "./BuildingRooms";
import { BlockOperations } from "./BlockOperations";
import { BlockShifts } from "./BlockShifts";
import { StudentLedger } from "./StudentLedger";
import { LocalDeparture } from "./Departure";

type LocalData = {
  summary: { capacity: number; maintenance: number; occupied: number; available: number; rooms:number; staff:number; admissions:number; leaves:number; moves:number; tickets:number; internet:number };
  recent?:{startAt:string;label:string}[];
  items: {
    number: string;
    name: string;
    label: string;
    placementId: number;
    pendingDeparture: boolean;
    phone:string|null; startAt:string; history:string|null;
  }[];
  total: number;
};
type PersonalData = {
  summary: {
    number: string;
    label: string | null;
    startAt: string | null;
    pending: number;
    balance: number;
  };
  charges: {
    name: string;
    period: string;
    dueDate: string;
    amount: number;
    balance: number;
  }[];
  leaves: { startAt: string; endAt: string; status: string }[];
};

function TransferDialog({resident,close,done}:{
  resident:LocalData["items"][number]; close:()=>void; done:()=>void;
}) {
  const [targets,set]=useState<{bedId:number;label:string}[]>();
  const [error,fail]=useState("");
  const [busy,wait]=useState(false);
  const [bedId,choose]=useState(0);
  const {placementId}=resident;
  useEffect(()=>{
    const c=new AbortController();
    api<{bedId:number;label:string}[]>("/building/transfer/"+placementId,undefined,c.signal)
      .then(rows=>{if(!c.signal.aborted)set(rows);})
      .catch(e=>{if(!c.signal.aborted)fail(e.message);});
    return ()=>c.abort();
  },[placementId]);
  async function save(){
    if(busy || !bedId) return;
    wait(true);
    try { await api("/building/transfer",{placementId,bedId}); done(); }
    catch(e){ fail((e as Error).message); wait(false); }
  }
  return <Modal title="Bina içinde yatak değiştir" close={()=>{if(!busy) close();}}>
    <p>{resident.name} · {resident.number} · {resident.label}</p>
    {error && <p role="alert">{error}</p>}
    {!targets ? !error && <Loading/> : !targets.length ? <p>Binada boş yatak yok.</p> :
      <label className="field">Yeni yatak
        <select value={bedId} onChange={e=>choose(Number(e.target.value))} disabled={busy}>
          <option value={0}>Boş yatak seçin</option>
          {targets.map(t=><option key={t.bedId} value={t.bedId}>{t.label}</option>)}
        </select>
      </label>}
    <div className="toolbar">
      <button className="btn" disabled={busy} onClick={close}>Vazgeç</button>
      <button className="btn primary" disabled={busy || !bedId} onClick={save}>Taşımayı onayla</button>
    </div>
  </Modal>;
}

export function Portal({ user, logout }: { user: User; logout: () => void }) {
  const { pathname } = useLocation();
  const { refresh, online, read, revision } = useWorkspaceRefresh(user);
  const [query, search] = useState("");
  const [page, go] = useState(1);
  const [departure, start] = useState<number>();
  const [transfer, move] = useState<LocalData["items"][number]>();
  const [notice, tell] = useState("");
  const [result, set] = useState<{
    key: string;
    local?: LocalData;
    personal?: PersonalData;
    error?: string;
  }>();
  const local = user.home === "/bina";
  const [rights, setRights] = useState<string[]>();
  useEffect(() => {
    if (!local) return;
    const c = new AbortController();
    api<{capability:string;granted:boolean}[]>("/building/rights", undefined, c.signal)
      .then(items => { if (!c.signal.aborted) setRights(items.filter(i => i.granted).map(i => i.capability)); })
      .catch(() => { if (!c.signal.aborted) setRights([]); });
    return () => c.abort();
  }, [local, user.id, revision]);
  const pages = destinations(
    user.role,
    user.canDecideLeave,
    user.canDecideMove,
    rights,
  );
  const route = pages.find((p) => p.to === pathname);
  const home = pathname === user.home;
  const [menu, show] = useState(false);
  const [compact, shrink] = useState(
    () => localStorage.getItem("yys.compact") === "1",
  );
  useEffect(() => {
    show(false);
    tell("");
    start(undefined);
    search(""); go(1);
    move(undefined);
  }, [pathname]);
  const directory = pathname === "/bina/ogrenciler";
  const placements = pathname === "/bina/yerlestirmeler";
  const summary =
    home || directory || placements ||
    pathname === "/ogrenci/konaklama" ||
    pathname === "/ogrenci/basvuru" ||
    pathname === "/ogrenci/izinler";
  const key = JSON.stringify([revision, pathname, query, page]);
  useEffect(() => {
    if (!summary || !online) return;
    const c = new AbortController();
    const timer = setTimeout(
      async () => {
        try {
          if (local) {
            await read("/session", c.signal);
            const data = await api<LocalData>(
              "/building/residents",
              { q: query, page,overview:home,history:placements,directory },
              c.signal,
            );
            if (!c.signal.aborted) set({ key, local: data });
          } else {
            const data = await read<PersonalData>("/student/home", c.signal);
            if (!c.signal.aborted) set({ key, personal: data });
          }
        } catch (e) {
          if (!c.signal.aborted) set({ key, error: (e as Error).message });
        }
      },
      query ? 180 : 0,
    );
    return () => {
      clearTimeout(timer);
      c.abort();
    };
  }, [key, local, online, page, pathname, query, read, summary,home,placements,directory]);
  if (!route && local && !rights) return <Loading />;
  if (!route) return <Navigate to={user.home} replace />;
  const current = result?.key === key ? result : undefined;
  const building = current?.local;
  const student = current?.personal;
  return (
    <div className={compact ? "portal slim" : "portal"}>
      <aside className="rail-shell">
        <Navigation
          role={user.role}
          leave={user.canDecideLeave}
          move={user.canDecideMove}
          rights={rights}
          compact={compact}
          resize={() => {
            localStorage.setItem("yys.compact", compact ? "0" : "1");
            shrink(!compact);
          }}
          map={() => show(true)}
        />
      </aside>
      {menu && (
        <Modal title="Menü" close={() => show(false)}>
          <div className="drawer">
            <Navigation
              role={user.role}
              leave={user.canDecideLeave}
              move={user.canDecideMove}
              rights={rights}
            />
          </div>
        </Modal>
      )}
      <header>
        <button
          className="icon-btn portal-menu"
          aria-label="Menü"
          onClick={() => show(true)}
        >
          <Menu />
        </button>
        <HomeLink home={user.home}><Building2 aria-hidden /><strong>YYS</strong></HomeLink>
        <span>
          {user.name} · {user.roleLabel}
        </span>
        <button className="btn" onClick={refresh} aria-label="Yenile">
          <RefreshCw size={18} />
        </button>
        <Notifications home={user.home} read={read} />

        <ThemeSelector />
        <button className="btn" onClick={logout}>
          <LogOut size={18} />
          Çıkış
        </button>
      </header>
      {departure && (
        <LocalDeparture
          placementId={departure}
          close={() => start(undefined)}
          done={(message) => {
            tell(message);
            start(undefined);
            refresh();
          }}
        />
      )}
      {transfer && user.canDecideMove && <TransferDialog resident={transfer}
        close={()=>move(undefined)} done={()=>{move(undefined);tell("Yatak değiştirildi.");refresh();}} />}
      <main className="stack">
        {notice && <p role="status">{notice}</p>}
        <div>
          <p className="muted">{local ? user.blockName : "Öğrenci portalı"}</p>
          <h1>{route.label}</h1>
          {route.needsMove && <p className="muted">{route.help}</p>}
        </div>
        {local && online && route.capability === "Personel" && <BlockShifts key={pathname} directory={pathname==="/bina/personel"} revision={revision} refresh={refresh} />}
        {local && online && route.capability === "İnternet" && <Internet local revision={revision} refresh={refresh} />}
        {local && online && route.capability === "Başvuru" && <Tickets local revision={revision} refresh={refresh} />}
        {local && online && ["Mali","Geçiş","Rapor"].includes(route.capability ?? "") && route.capability && (
          <BlockOperations key={pathname} capability={route.capability} revision={revision} refresh={refresh} />
        )}
        {local && (directory || placements) && (
          <label className="field">
            Bina sakinlerinde ara
            <input
              type="search"
              maxLength={100}
              placeholder="Ad, öğrenci numarası veya yatak"
              value={query}
              onChange={(e) => {
                search(e.target.value);
                go(1);
              }}
            />
          </label>
        )}
        {!online ? (
          <Failure
            error="Çevrimdışısınız. Bağlantınızı kontrol edin."
            retry={refresh}
          />
        ) : !summary ? null : current?.error ? (
          <Failure error={current.error} retry={refresh} />
        ) : !current ? (
          <Loading />
        ) : building ? home ? <Overview data={building} pages={pages}/> : (
          <>
            <section className="panel">
              <h2>{placements ? "Etkin yerleşimler" : "Bina sakinleri"} · {building.total}</h2>
              <div className="resident-columns" aria-hidden><strong>Öğrenci</strong><strong>Öğrenci No</strong><strong>Oda / Yatak</strong><strong>İşlemler</strong></div>
              {building.items.map((r) => (
                <div className="portal-line resident-row" key={r.placementId}>
                  <StudentLink name={r.name} placementId={r.placementId} />
                  <span data-label="Öğrenci No">{r.number}</span>
                  <div><span data-label="Oda / Yatak">{r.label}</span>
                    <p>{directory ? "Konaklıyor" : r.pendingDeparture ? "Ayrılış bekliyor" : "Etkin"} · {date(r.startAt,true)}</p>
                    {directory && r.phone && <span>Tel. {r.phone}</span>}
                    {placements && r.history && <details><summary>Yerleşim geçmişi</summary>{r.history}</details>}
                  </div>
                  <div className="toolbar">
                  {directory && <ManagedLeave name={r.name} placementId={r.placementId} done={message=>{tell(message);refresh();}} />}
                  {!directory && user.canDecideMove && !r.pendingDeparture && <button className="btn" onClick={()=>move(r)}>Yatak değiştir</button>}
                  {placements && user.canDecideMove && !r.pendingDeparture && <Link className="btn" to={"/bina/tasima?source="+r.placementId}>Taşıma iste</Link>}
                  {directory ? null : r.pendingDeparture ? (
                    <span>İncelemede</span>
                  ) : (
                    <button
                      className="btn"
                      onClick={() => {
                        tell("");
                        start(r.placementId);
                      }}
                    >
                      Kaydı sonlandır
                    </button>
                  )}
                  </div>
                </div>
              ))}
              {!building.items.length && <p>Bu görünümde öğrenci yok.</p>}
              {building.total > 20 && (
                <nav aria-label="Sakinler">
                  <button
                    className="btn"
                    disabled={page === 1}
                    onClick={() => go(page - 1)}
                  >
                    Önceki
                  </button>{" "}
                  {page} / {Math.ceil(building.total / 20)}{" "}
                  <button
                    className="btn"
                    disabled={page * 20 >= building.total}
                    onClick={() => go(page + 1)}
                  >
                    Sonraki
                  </button>
                </nav>
              )}
            </section>
          </>
        ) : (
          student &&
          (pathname === "/ogrenci/konaklama" ? (
            <Stats
              values={[
                ["Yerleşim", student.summary.label ?? "Aktif konaklama yok"],
                [
                  "Başlangıç",
                  student.summary.startAt
                    ? date(student.summary.startAt, true)
                    : "—",
                ],
                ["Öğrenci numarası", student.summary.number],
              ]}
            />
          ) : (
            home && (
              <>
                <Stats
                  values={[
                    [
                      "Konaklamam",
                      student.summary.label ?? "Aktif konaklama yok",
                    ],
                    ["Kalan borç", money(student.summary.balance)],
                    ["Bekleyen izin", student.summary.pending],
                  ]}
                />
              </>
            )
          ))
        )}
        {pathname === user.home + "/izinler" &&
          online &&
          (!local || user.canDecideLeave) && (
            <PortalLeaves
              local={local}
              active={online && !!student?.summary.label}
              revision={revision}
              refresh={refresh}
            />
          )}
        {pathname === user.home + "/hesabim" && online && (
          <OwnPassword user={user} />
        )}
        {pathname === "/ogrenci/ucretler" && online && (
          <StudentLedger student={user.name} revision={revision} refresh={refresh} />
        )}
        {!local &&
          online &&
          [user.home, "/ogrenci/programlar", "/ogrenci/basvurularim"].includes(
            pathname,
          ) && (
            <Programs
              key={pathname}
              home={home}
              mine={pathname === "/ogrenci/basvurularim"}
              revision={revision}
              refresh={refresh}
            />
          )}
        {pathname === "/ogrenci/internet" && online && (
          <Internet student revision={revision} refresh={refresh} />
        )}
        {pathname === "/ogrenci/basvuru" && online && (
          <Tickets
            student
            active={!!student?.summary.label}
            revision={revision}
            refresh={refresh}
          />
        )}
        {pathname === user.home + "/tasima" && online && (
          <Moves student={!local} refresh={refresh} revision={revision} />
        )}
        {pathname === "/bina/kabul" && online && (
          <Admissions revision={revision} refresh={refresh} />
        )}
        {pathname === "/bina/odalar" && online && (
          <BuildingRooms revision={revision} refresh={refresh} />
        )}
      </main>
    </div>
  );
}

function Overview({data,pages}:{data:LocalData;pages:{to:string}[]}) {
  const s=data.summary;
  const tiles:[string,number,string][]=[
    ["Fiziksel kapasite",s.capacity,"odalar"],["Dolu yatak",s.occupied,"yerlestirmeler"],
    ["Boş yatak",s.available,"odalar"],["Bakımda",s.maintenance,"odalar"],
    ["Odalar",s.rooms,"odalar"],["Öğrenciler",s.occupied,"ogrenciler"],
    ["Görevli personel",s.staff,"personel"],["Bekleyen kabuller",s.admissions,"kabul"],
    ["Bekleyen izinler",s.leaves,"izinler"],["Taşıma talepleri",s.moves,"tasima"],
    ["Açık şikâyet ve öneriler",s.tickets,"basvuru"],["İnternet talepleri",s.internet,"internet"]
  ];
  return <>
    <div className="panel stack">
      <strong>Doluluk · {s.capacity ? (s.occupied/s.capacity).toLocaleString("tr-TR",{style:"percent",maximumFractionDigits:1}) : "—"}</strong>
      <progress aria-label="Doluluk" max={s.capacity||1} value={s.occupied} style={{width:"100%"}}/>
    </div>
    <dl>{tiles.filter(t=>pages.some(p=>p.to==="/bina/"+t[2])).map(([title,n,path])=>
      <div className="panel" key={title}><dt><Link className="link" to={"/bina/"+path}>{title}</Link></dt><dd>{n}</dd></div>)}</dl>
    <section className="panel stack"><h2>Son yerleşimler</h2>
      {data.recent?.map(r=><Link key={r.label} to="/bina/yerlestirmeler">{r.label} · {date(r.startAt,true)}</Link>)}
      {!data.recent?.length && <p>Etkin yerleşim yok.</p>}
    </section>
  </>;
}

function Stats({ values }: { values: [string, string | number][] }) {
  return (
    <dl>
      {values.map(([label, value]) => (
        <div className="panel" key={label}>
          <dt>{label}</dt>
          <dd>{value}</dd>
        </div>
      ))}
    </dl>
  );
}
