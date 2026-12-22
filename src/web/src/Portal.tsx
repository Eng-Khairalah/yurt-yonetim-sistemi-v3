import { useEffect, useState } from "react";
import { Navigate, useLocation } from "react-router-dom";
import { Building2, LogOut, RefreshCw } from "lucide-react";
import { api, date, money, Loading, Failure, type User } from "./shared";
import { useWorkspaceRefresh } from "./freshness";
import "./portal.css";
import { LocalDeparture } from "./Departure";

type LocalData = {
  summary: { capacity: number; occupied: number; available: number };
  items: {
    number: string;
    name: string;
    label: string;
    placementId: number;
    pendingDeparture: boolean;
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

export function Portal({ user, logout }: { user: User; logout: () => void }) {
  const { pathname } = useLocation();
  const { refresh, online, read, revision } = useWorkspaceRefresh(user);
  const [query, search] = useState("");
  const [page, go] = useState(1);
  const [departure, start] = useState<number>();
  const [notice, tell] = useState("");
  const [result, set] = useState<{
    key: string;
    local?: LocalData;
    personal?: PersonalData;
    error?: string;
  }>();
  const local = user.home === "/bina";
  const key = JSON.stringify([revision, pathname, query, page]);
  useEffect(() => {
    if (pathname !== user.home || !online) return;
    const c = new AbortController();
    const timer = setTimeout(
      async () => {
        try {
          if (local) {
            await read("/session", c.signal);
            const data = await api<LocalData>(
              "/building/residents",
              { q: query, page },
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
  }, [key, local, online, page, pathname, query, read, user.home]);
  if (pathname !== user.home) return <Navigate to={user.home} replace />;
  const current = result?.key === key ? result : undefined;
  const building = current?.local;
  const student = current?.personal;
  return (
    <div className="portal">
      <header>
        <Building2 aria-hidden />
        <strong>YYS</strong>
        <span>
          {user.name} · {user.roleLabel}
        </span>
        <button className="btn" onClick={refresh} aria-label="Yenile">
          <RefreshCw size={18} />
        </button>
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
      <main className="stack">
        {notice && <p role="status">{notice}</p>}
        <div>
          <p className="muted">{local ? user.blockName : "Öğrenci portalı"}</p>
          <h1>{local ? "Binam" : "Ana Sayfa"}</h1>
        </div>
        {local && (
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
        ) : current?.error ? (
          <Failure error={current.error} retry={refresh} />
        ) : !current ? (
          <Loading />
        ) : building ? (
          <>
            <Stats
              values={[
                ["Kapasite", building.summary.capacity],
                ["Dolu yatak", building.summary.occupied],
                ["Boş yatak", building.summary.available],
              ]}
            />
            <section className="panel">
              <h2>Bina sakinleri · {building.total}</h2>
              {building.items.map((r) => (
                <div className="portal-line" key={r.number}>
                  <strong>{r.name}</strong>
                  <span>{r.number}</span>
                  <span>{r.label}</span>
                  {r.pendingDeparture ? (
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
          student && (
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
              <section className="panel">
                <h2>İzinlerim</h2>
                {student.leaves.map((l, i) => (
                  <div className="portal-line" key={i}>
                    <span>
                      {date(l.startAt, true)} – {date(l.endAt, true)}
                    </span>
                    <strong>{l.status}</strong>
                  </div>
                ))}
                {!student.leaves.length && <p>Henüz izin talebiniz yok.</p>}
              </section>
              <section className="panel">
                <h2>Ücretlerim</h2>
                {student.charges.map((r, i) => (
                  <div className="portal-line" key={i}>
                    <strong>{r.name}</strong>
                    <span>Vade {date(r.dueDate)}</span>
                    <span>Kalan {money(r.balance)}</span>
                  </div>
                ))}
                {!student.charges.length && <p>Henüz tahakkuk yok.</p>}
              </section>
            </>
          )
        )}
      </main>
    </div>
  );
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
