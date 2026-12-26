import { initializeTheme } from "./theme";
import { ThemeSelector } from "./ThemeSelector";
import {installTooltips} from "./tooltips";
import {installValidation} from "./formValidation";
import type { BedChoice, Student, Room, SearchPage } from "./records";
import type { TaskContext } from "./workflowTypes";
import { PaymentRecovery } from "./PaymentRecovery";
import { Notifications } from "./Notifications";
import {
  useState,
  useEffect,
  useCallback,
  useRef,
  type FormEvent,
} from "react";
import { createRoot } from "react-dom/client";
import {
  createBrowserRouter,
  RouterProvider,
  Outlet,
  Link,
  ScrollRestoration,
  useLocation,
  useNavigate,
  Navigate,
} from "react-router-dom";
import {
  Building2,
  Search,
  Menu,
  ChevronDown,
  ArrowRight,
  Plus,
  LogOut,
  CheckCircle2,
  KeyRound,
  Eye,
  EyeOff,
  RefreshCw,
} from "lucide-react";
import "@fontsource-variable/inter";

import "./styles.css";
initializeTheme();
installValidation();
installTooltips();
import {
  api,
  digits,
  ApiFailure,
  allowed,
  AppContext,
  Avatar,
  Modal,
  Loading,
  Failure,
  useApp,
  type User,
  type Common,
  type DashboardSummary,
  type Action,
} from "./shared";
import { useWorkspaceRefresh } from "./freshness";
import { lazy, Suspense } from "react";
const Portal = lazy(async () => ({ default: (await import("./Portal")).Portal }));
import { AccountSettings } from "./OwnPassword";
import { Buildings } from "./Buildings";
import { Dashboard } from "./Dashboard";
import { Workflow } from "./Workflow";
import { Students, Rooms, Profile, RoomDetail } from "./Directory";
import {
  Payments,
  Placements,
  Leaves,
  Gate,
  Staff,
  Reports,
} from "./Operations";

import { Navigation, destinations, currentPage } from "./Navigation";
const pages = destinations("Yönetici");
const quick = pages.flatMap((page) => page.actions ?? []);
function Brand() {
  return (
    <span className="brand">
      <span>
        <Building2 size={23} />
      </span>
      YYS
    </span>
  );
}

function LoginPage({ done }: { done: (user: User) => void }) {
  const [error, setError] = useState(""),
    [pending, setPending] = useState(false),
    [visible, show] = useState(false);
  async function submit(e: FormEvent<HTMLFormElement>) {
    e.preventDefault();
    if (pending) return;
    setPending(true);
    setError("");
    try {
      done(
        await api<User>(
          "/login",
          Object.fromEntries(new FormData(e.currentTarget)),
        ),
      );
    } catch (e) {
      setError((e as Error).message);
    } finally {
      setPending(false);
    }
  }
  return (
    <main className="signin">
      <section>
        <div className="welcome">
          <Brand />
          <div>
            <span className="eyebrow">Yurt Yönetim Sistemi</span>
            <h1>
              Yurt işlemleri
              <br />
              tek ekranda.
            </h1>
            <p>
              Öğrenci kayıtlarını, oda durumunu ve ödemeleri buradan takip edin.
            </p>
          </div>
          <div className="building-art" aria-hidden>
            {[4, 6, 5, 3].map((n, k) => (
              <div key={k}>
                {Array.from({ length: n * 4 }, (_, i) => (
                  <i key={i} />
                ))}
              </div>
            ))}
          </div>
        </div>
        <form onSubmit={submit}>
          <div className="mobile-brand">
            <Brand />
          </div>

          <ThemeSelector />
          <h2>Oturum açın</h2>
          <p className="muted">Personel hesabınızla devam edin.</p>
          <label className="field">
            Kullanıcı adı
            <input
              name="username"
              autoComplete="username"
              required
              maxLength={50}
            />
          </label>
          <label className="field">
            Parola
            <span className="pwd">
              <input
                name="password"
                type={visible ? "text" : "password"}
                autoComplete="current-password"
                required
                maxLength={256}
              />
              <button
                type="button"
                className="icon-btn"
                aria-label={visible ? "Parolayı gizle" : "Parolayı göster"}
                onClick={() => show(!visible)}
              >
                {visible ? <EyeOff /> : <Eye />}
              </button>
            </span>
          </label>
          {error && (
            <p role="alert" className="error">
              {error}
            </p>
          )}
          <button className="btn primary" disabled={pending}>
            {pending ? "Kontrol ediliyor…" : "Giriş yap"}
            <ArrowRight />
          </button>
          <small>
            <KeyRound size={16} /> Erişim için yurt yöneticinize başvurun.
          </small>
        </form>
      </section>
    </main>
  );
}
type PaletteItem = { label: string; group: string } & (
  { kind: Action; to?: never } | { to: string; kind?: never }
);
function Palette({
  close,
  pick,
}: {
  close: () => void;
  pick: (kind: Action) => void;
}) {
  const { can, revision } = useApp(),
    navigate = useNavigate();
  const [term, query] = useState(""),
    [remote, results] = useState<PaletteItem[]>([]),
    [busy, waiting] = useState(false),
    [error, fail] = useState(""),
    [attempt, retry] = useState(0),
    [at, select] = useState(0);
  const text = term.trim().toLocaleLowerCase("tr-TR");
  useEffect(() => {
    if (!text) return;
    const c = new AbortController();
    const id = setTimeout(async () => {
      try {
        const filter = { q: text, pageSize: 6 };
        const [people, rooms] = await Promise.all([
          api<SearchPage<Student>>("/students/search", filter, c.signal),
          api<SearchPage<Room>>("/rooms/search", filter, c.signal),
        ]);
        if (!c.signal.aborted)
          {
            const students=people.items.map(s=>({
              label:s.name+" · "+s.number,to:"/ogrenciler/"+s.id,group:"Öğrenci"
            }));
            const locations=rooms.items.map(r=>({label:r.label,to:"/odalar/"+r.id,group:"Oda"}));
            const exactRoom=rooms.items.findIndex(r=>[r.number,r.label].some(v=>v.toLocaleLowerCase("tr-TR")===text));
            const exactStudent=people.items.some(s=>s.number.toLocaleLowerCase("tr-TR")===text);
            if(exactRoom>=0 && !exactStudent){
              const [first]=locations.splice(exactRoom,1);
              results([first,...students,...locations]);
            }else results([...students,...locations]);
          }
      } catch (e) {
        if (!c.signal.aborted) fail((e as Error).message);
      } finally {
        if (!c.signal.aborted) waiting(false);
      }
    }, 220);
    return () => {
      clearTimeout(id);
      c.abort();
    };
  }, [text, attempt, revision]);
  const choices: PaletteItem[] = [
    ...remote,
    ...[
      ...pages.map(({ to, label }) => ({ label, to, group: "Sayfa" })),
      ...quick
        .filter(([k]) => can(k))
        .map(([kind, label]) => ({ label, kind, group: "İşlem" })),
    ].filter((item) => item.label.toLocaleLowerCase("tr-TR").includes(text)),
  ];
  const run = (item: PaletteItem) => {
    close();
    if (item.kind) pick(item.kind);
    else navigate(item.to);
  };
  useEffect(() => {
    document
      .getElementById("option-" + at)
      ?.scrollIntoView({ block: "nearest" });
  }, [at]);
  return (
    <Modal title="Ara" close={close}>
      <input
        role="combobox"
        aria-autocomplete="list"
        aria-expanded="true"
        aria-controls="results"
        aria-activedescendant={choices[at] ? "option-" + at : undefined}
        aria-label="Genel arama"
        placeholder="Öğrenci, oda, sayfa veya işlem ara…"
        value={term}
        onChange={(e) => {
          const q = digits(e.target.value);
          query(q);
          if (q.trim().toLocaleLowerCase("tr-TR") !== text) {
            results([]);
            select(0);
            waiting(!!q.trim());
            fail("");
          }
        }}
        onKeyDown={(e) => {
          if (!choices.length) return;
          if (e.key === "Enter" && choices[at]) {
            e.preventDefault();
            run(choices[at]);
          }
          if (["ArrowDown", "ArrowUp"].includes(e.key)) {
            e.preventDefault();
            select(
              (at + (e.key === "ArrowDown" ? 1 : -1) + choices.length) %
                choices.length,
            );
          }
        }}
      />
      {busy ? (
        <Loading />
      ) : error ? (
        <Failure
          error={error}
          retry={() => {
            retry(attempt + 1);
            fail("");
            waiting(true);
          }}
        />
      ) : !choices.length ? (
        <p className="empty">
          Eşleşme yok. Öğrenci numarası veya oda kodu deneyin.
        </p>
      ) : null}
      <div id="results" role="listbox" aria-label="Sonuçlar">
        {choices.map((item, i) => (
          <button
            key={i}
            type="button"
            role="option"
            aria-selected={at === i}
            id={"option-" + i}
            onClick={() => run(item)}
          >
            {item.label}
            <small>{item.group}</small>
          </button>
        ))}
      </div>
    </Modal>
  );
}
function Header({ logout }: { logout: () => void }) {
  const { user, can, open, student, sync } = useApp();
  const [menu, set] = useState(""),
    location = useLocation();
  const active = currentPage(location.pathname);
  const [compact, shrink] = useState(
    () => localStorage.getItem("yys.compact") === "1",
  );
  const header = useRef<HTMLElement>(null),
    trigger = useRef<HTMLElement | null>(null);
  const toggle = (v: string) => {
    trigger.current = document.activeElement as HTMLElement;
    set(menu === v ? "" : v);
  };
  const pick = (kind: Action) => {
    if (menu === "quick") trigger.current?.focus({ preventScroll: true });
    set("");
    open(
      kind,
      ["check-in", "transfer", "payments", "leaves"].includes(kind)
        ? student
        : undefined,
    );
  };
  useEffect(() => set(""), [location.key]);
  useEffect(() => {
    const key = (e: KeyboardEvent) => {
      if (
        (e.ctrlKey || e.metaKey) &&
        e.key.toLowerCase() === "k" &&
        !document.querySelector("dialog[open]")
      ) {
        e.preventDefault();
        set("search");
      }
      if (
        menu &&
        e.key === "Escape" &&
        !e.defaultPrevented &&
        !document.querySelector("dialog[open]")
      ) {
        set("");
        trigger.current?.focus({ preventScroll: true });
      }
    };
    const outside = (e: PointerEvent) => {
      if (!header.current?.contains(e.target as Node)) set("");
    };
    const obs = new ResizeObserver(() =>
      document.documentElement.style.setProperty(
        "--bar",
        header.current?.offsetHeight + "px",
      ),
    );
    obs.observe(header.current!);
    window.addEventListener("keydown", key);
    document.addEventListener("pointerdown", outside);
    return () => {
      obs.disconnect();
      window.removeEventListener("keydown", key);
      document.removeEventListener("pointerdown", outside);
    };
  }, [menu]);
  return (
    <header ref={header} className={compact ? "top compact" : "top"}>
      <aside className="rail-shell">
        <Navigation
          role={user.role}
          compact={compact}
          resize={() => {
            localStorage.setItem("yys.compact", compact ? "0" : "1");
            shrink(!compact);
          }}
          map={() => toggle("map")}
        />
      </aside>
      <div className="bar">
        <button
          className="mobile-btn icon-btn"
          aria-label="Menü"
          onClick={() => toggle("drawer")}
        >
          <Menu />
        </button>
        <Link to="/" className="home" aria-label="YYS ana sayfa">
          <Brand />
        </Link>
        <span className="crumb">{active?.label}</span>
        <div className="tools">

          <Notifications
            home={user.home}
            read={sync.read}
            beforeOpen={() => set("")}
          />
          <button
            className="searchbtn"
            aria-label="Ara"
            onClick={() => toggle("search")}
          >
            <Search />
            <span>Ara</span>
            <kbd>Ctrl K</kbd>
          </button>
          <div className="anchor">
            <button
              className="btn primary shortcuts"
              aria-label="Hızlı İşlemler"
              aria-expanded={menu === "quick"}
              onClick={() => toggle("quick")}
            >
              <Plus />
              <span>Hızlı İşlemler</span>
              <ChevronDown />
            </button>
            {menu === "quick" && (
              <div className="dropdown right quick">
                {student && (
                  <small>
                    {student.name} · {student.number}
                  </small>
                )}
                {quick
                  .filter(([kind]) => can(kind))
                  .map(([kind, label, Icon]) => (
                    <button key={kind} onClick={() => pick(kind)}>
                      <Icon />
                      {label}
                    </button>
                  ))}
              </div>
            )}
          </div>
          <ThemeSelector />
          <div className="anchor account">
            <button
              className="account-btn"
              aria-label="Hesap"
              aria-expanded={menu === "account"}
              onClick={() => toggle("account")}
            >
              <Avatar name={user.name} />
              <ChevronDown />
            </button>
            {menu === "account" && (
              <div className="dropdown right">
                <b>{user.name}</b>
                <small>{user.roleLabel ?? user.role}</small>
                <Link className="btn" to="/hesabim">
                  Hesabım
                </Link>
                <button onClick={logout}>
                  <LogOut />
                  Çıkış yap
                </button>
              </div>
            )}
          </div>
        </div>
        {menu === "search" && <Palette close={() => set("")} pick={pick} />}
        {menu === "map" && (
          <Modal title="Menü haritası" close={() => set("")}>
            <Navigation role={user.role} />
          </Modal>
        )}
        {menu === "drawer" && (
          <Modal title="Menü" close={() => set("")}>
            <div className="drawer">
              <Navigation role={user.role} />
              <small>
                {user.name} · {user.roleLabel ?? user.role}
              </small>
              <button className="btn" onClick={logout}>
                <LogOut />
                Çıkış yap
              </button>
            </div>
          </Modal>
        )}
      </div>
    </header>
  );
}
function Workspace({ user, logout }: { user: User; logout: () => void }) {
  const { revision, refresh, online, read } = useWorkspaceRefresh(user);
  const [model, update] = useState<{
      summary: DashboardSummary;
      options: string;
      beds: BedChoice[];
      data: Common;
    }>(),
    [issue, fail] = useState(""),
    [student, setStudent] = useState<Student>(),
    [task, form] = useState<{ kind: Action; row?: TaskContext }>(),
    [message, toast] = useState(""),
    [busy, setBusy] = useState(true);
  const stale = !online
    ? "Çevrimdışısınız. Bilgiler güncel olmayabilir."
    : issue;
  const closeTask = useCallback(() => form(undefined), []);
  const kind = task?.kind;
  const id = task?.row?.id;
  const options =
    kind && ["check-in", "transfer", "assignments", "charges"].includes(kind)
      ? "/options/" + kind
      : kind &&
          id &&
          ["staff", "duties", "decide", "delete-draft", "reverse"].includes(
            kind,
          )
        ? "/options/" + kind + "?id=" + id
        : "";
  useEffect(() => {
    const c = new AbortController();
    setBusy(true);
    fail("");
    Promise.all([
      read<DashboardSummary>("/dashboard", c.signal),
      options
        ? read<Partial<Common> & { beds?: BedChoice[] }>(options, c.signal)
        : undefined,
    ])
      .then(([summary, values]) => {
        if (!c.signal.aborted)
          update({
            summary,
            beds: values?.beds ?? [],
            options,
            data: {
              asOf: summary.asOf,
              blocks: summary.blocks,
              feeTypes: values?.feeTypes ?? [],
              staff: values?.staff ?? [],
              duties: values?.duties ?? [],
              payments: values?.payments ?? [],
              leaves: values?.leaves ?? [],
            },
          });
      })
      .catch((e) => {
        if (!c.signal.aborted) fail(e.message);
      })
      .finally(() => {
        if (!c.signal.aborted) setBusy(false);
      });
    return () => c.abort();
  }, [read, options]);
  useEffect(() => {
    if (message) {
      const id = setTimeout(() => toast(""), 4000);
      return () => clearTimeout(id);
    }
  }, [message]);
  if (!model)
    return issue ? <Failure error={issue} retry={refresh} /> : <Loading />;
  return (
    <AppContext.Provider
      value={{
        ...model,
        user,
        revision,
        refresh,
        sync: { read, busy, stale },
        student,
        setStudent,
        toast,
        can: (k) => allowed(user.role, k),
        open: (kind, row) => {
          if (allowed(user.role, kind)) form({ kind, row });
        },
      }}
    >
      <Header logout={logout} />
      <main className="workspace" aria-busy={busy}>
        {busy && (
          <div className="sync">
            <RefreshCw className="spin" />
            Güncelleniyor…
          </div>
        )}
        {stale && (
          <Failure
            error={online ? "Veriler güncel olmayabilir. " + stale : stale}
            retry={refresh}
          />
        )}
        {allowed(user.role, "payments") && task?.kind !== "payments" && (
          <PaymentRecovery key={user.id} />
        )}
        <Outlet />
      </main>
      {task && model.options === options && (
        <Workflow
          key={[
            user.id,
            task.kind,
            task.row?.studentId,
            task.row?.stayId,
            task.row?.id,
            task.row?.chargeId,
            task.row?.preferredBedId,
          ].join("/")}
          {...task}
          close={closeTask}
        />
      )}
      {message && (
        <div className="toast" role="status">
          <CheckCircle2 />
          {message}
        </div>
      )}
      <ScrollRestoration />
    </AppContext.Provider>
  );
}
function App() {
  const [user, set] = useState<User | null>(),
    [issue, fail] = useState(""),
    [attempt, again] = useState(0);
  useEffect(() => {
    const ended = () => set(null);
    window.addEventListener("sessionend", ended);
    fail("");
    api<{ user: User | null }>("/identity")
      .then(({ user }) => set(user))
      .catch((e) => {
        if (e instanceof ApiFailure && e.status === 401) set(null);
        else fail(e.message);
      });
    return () => window.removeEventListener("sessionend", ended);
  }, [attempt]);
  if (issue) return <Failure error={issue} retry={() => again(attempt + 1)} />;
  if (user === undefined) return <Loading />;
  if (!user) return <LoginPage done={set} />;
  const Home = user.home && user.home !== "/" ? Portal : Workspace;
  return (
    <Suspense fallback={<Loading />}>
    <Home
      key={user.id}
      user={user}
      logout={async () => {
        try {
          await api("/logout", {});
          window.location.assign("/");
        } catch (e) {
          fail((e as Error).message);
        }
      }}
    />
    </Suspense>
  );
}
const router = createBrowserRouter([
  {
    path: "/",
    element: <App />,
    errorElement: (
      <Failure error="Ekran açılamadı." retry={() => location.reload()} />
    ),
    children: [
      { index: true, element: <Dashboard /> },
      {
        path: "inceleme",
        lazy: async () => ({
          Component: (await import("./ReviewQueue")).ReviewQueue,
        }),
      },
      { path: "ogrenciler", element: <Students /> },
      { path: "ogrenciler/:id", element: <Profile /> },
      { path: "binalar", element: <Buildings /> },
      { path: "odalar", element: <Rooms /> },
      { path: "odalar/:id", element: <RoomDetail /> },
      { path: "odemeler", element: <Payments /> },
      { path: "yerlestirmeler", element: <Placements /> },
      { path: "izinler", element: <Leaves /> },
      { path: "giris-cikis", element: <Gate /> },
      { path: "personel", element: <Staff /> },
      { path: "raporlar", element: <Reports /> },
      {
        path: "kullanicilar",
        lazy: async () => ({
          Component: (await import("./Accounts")).Accounts,
        }),
      },
      {
        path: "ayarlar",
        lazy: async () => ({ Component: (await import("./Policy")).PolicySettings }),
      },
      { path: "hesabim", element: <AccountSettings /> },
      { path: "tasima", lazy: async () => ({ Component: (await import("./Moves")).MoveDesk }) },
      { path: "basvuru", lazy: async () => ({ Component: (await import("./Tickets")).TicketDesk }) },
      { path: "internet", lazy: async () => ({ Component: (await import("./Internet")).InternetDesk }) },
      { path: "programlar", lazy: async () => ({ Component: (await import("./Programs")).ProgramDesk }) },
      { path: "*", element: <Navigate to="/" replace /> },
    ],
  },
]);
createRoot(document.getElementById("root")!).render(
  <RouterProvider router={router} />,
);
