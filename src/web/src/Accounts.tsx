import { useEffect, useState, type FormEvent } from "react";
import { Link, useSearchParams } from "react-router-dom";
import { api, Failure, Loading, Modal, Title, useApp } from "./shared";
import "./accounts.css";

type Person = { id: number; name: string; number: string };
type Account = {
  id: number;
  name: string;
  username: string;
  role: string;
  blockId: number | null;
  enabled: boolean;
  version: string;
  canDecideLeave: boolean;
  canDecideMove: boolean;
};
type Action =
  "Yeni" | "Atama" | "Yetki" | "Parola" | "Askıya al" | "Etkinleştir";
type Edit = { action: Action; row?: Account; blockId?: number };
const roleLabel = (role: string) =>
  role === "Yönetici" ? "Yurt Müdürü" : role;

function Directory<T extends Person | Account>({
  kind,
  blockId,
  render,
}: {
  kind: string;
  blockId?: number;
  render: (item: T) => React.ReactNode;
}) {
  const { revision, refresh } = useApp();
  const [q, search] = useState("");
  const [page, go] = useState(1);
  const key = JSON.stringify([kind, q, page, revision, blockId]);
  const [result, set] = useState<{
    key: string;
    items?: T[];
    more?: boolean;
    error?: string;
  }>();
  useEffect(() => {
    const c = new AbortController();
    const timer = setTimeout(() => {
      api<{ items: T[]; more: boolean }>(
        "/accounts/search",
        { kind, q, page, blockId },
        c.signal,
      )
        .then((r) => {
          if (!c.signal.aborted) set({ ...r, key });
        })
        .catch((e) => {
          if (!c.signal.aborted) set({ key, error: e.message });
        });
    }, 150);
    return () => {
      clearTimeout(timer);
      c.abort();
    };
  }, [key, kind, page, q, blockId]);
  const current = result?.key === key ? result : undefined;
  return (
    <div className="account-directory">
      <label className="field">
        {kind === "hesap" ? "Kullanıcı ara" : "Kişi ara"}
        <input
          type="search"
          maxLength={100}
          value={q}
          onChange={(e) => {
            search(e.target.value);
            go(1);
          }}
        />
      </label>
      {!current ? (
        <Loading />
      ) : current.error ? (
        <Failure error={current.error} retry={refresh} />
      ) : (
        <>
          {!current.items?.length && <p role="status">
            {kind==="hesap" ? "Eşleşen kayıt yok." :
              q.trim() ? "Bu aramayla eşleşen hesapsız kişi yok. Aramayı temizleyin veya farklı bir ad deneyin." :
              kind==="personel" ? "Hesabı olmayan personel yok. Önce Personel ve Görevler sayfasından personel ekleyin." :
              "Hesabı olmayan öğrenci yok. Önce Öğrenciler sayfasından öğrenci ekleyin."}
          </p>}
          {kind==="hesap" && !!current.items?.length && <div className="account-head">
            <strong>Ad soyad · Kullanıcı adı</strong>
            <strong>Rol · Bina · Durum</strong>
            <strong>İşlemler</strong>
          </div>}
          {current.items?.map((item) => (
            <div className={kind==="hesap"?"account-row account-listing":"account-row"} key={item.id}>
              {render(item)}
            </div>
          ))}
          {(page > 1 || current.more) && (
            <div className="toolbar">
              <button
                type="button"
                className="btn"
                disabled={page === 1}
                onClick={() => go(page - 1)}
              >
                Önceki
              </button>
              <span>Sayfa {page}</span>
              <button
                type="button"
                className="btn"
                disabled={!current.more}
                onClick={() => go(page + 1)}
              >
                Sonraki
              </button>
            </div>
          )}
        </>
      )}
    </div>
  );
}

function Editor({ edit, close }: { edit: Edit; close: () => void }) {
  const { action, row } = edit;
  const { data, refresh, toast } = useApp();
  const [role, setRole] = useState(
    row?.role === "Yönetici"
      ? "Yönetici"
      : row || edit.blockId
        ? "Bina Müdürü"
        : "Öğrenci",
  );
  const [person, select] = useState<Person>();
  const [busy, wait] = useState(false);
  const [error, fail] = useState("");
  const [secret, show] = useState("");
  const student = role === "Öğrenci";
  const title =
    action === "Yeni"
      ? "Kullanıcı oluştur"
      : action === "Parola"
        ? "Parolayı sıfırla"
        : action;
  async function submit(e: FormEvent<HTMLFormElement>) {
    e.preventDefault();
    if (busy || secret) return;
    const fields = new FormData(e.currentTarget);
    const body = {
      action,
      id: row?.id,
      version: row?.version,
      ...(!row
        ? {
            username: fields.get("username"),
            [student ? "studentId" : "staffId"]: person?.id,
          }
        : {}),
      ...(action === "Yeni" || action === "Atama"
        ? {
            role,
            blockId:
              role === "Bina Müdürü" ? Number(fields.get("block")) : null,
          }
        : {}),
      ...(action === "Yetki"
        ? {
            canDecideLeave: fields.has("leave"),
            canDecideMove: fields.has("move"),
          }
        : {}),
    };
    wait(true);
    fail("");
    try {
      const result = await api<{ initial: string | null }>(
        "/accounts/manage",
        body,
      );
      refresh();
      if (result.initial) show(result.initial);
      else {
        toast("Hesap güncellendi.");
        close();
      }
    } catch (e) {
      fail((e as Error).message);
    } finally {
      wait(false);
    }
  }
  return (
    <Modal
      title={title}
      close={() => {
        if (!busy && !secret) close();
      }}
    >
      {secret ? (
        <div className="account-editor">
          <p>
            Bu parola yalnızca şimdi gösterilir. Hesap sahibine güvenli bir
            yolla iletin.
          </p>
          <code>{secret}</code>
          <button className="btn primary" onClick={close}>
            Parolayı aldım
          </button>
        </div>
      ) : (
        <form className="account-editor" onSubmit={submit}>
          {row && (
            <strong>
              {row.name} · {row.username}
            </strong>
          )}
          {!row && (
            <label className="field">
              Kullanıcı adı
              <input
                name="username"
                autoComplete="off"
                required
                maxLength={50}
              />
            </label>
          )}
          {(action === "Yeni" || action === "Atama") && (
            <>
              <label className="field">
                Rol
                <select
                  value={role}
                  onChange={(e) => {
                    setRole(e.target.value);
                    select(undefined);
                  }}
                >
                  {!row && <option>Öğrenci</option>}
                  <option>Bina Müdürü</option>
                  <option value="Yönetici">Yurt Müdürü</option>
                </select>
              </label>
              {role === "Bina Müdürü" && (
                <label className="field">
                  Bina
                  <select
                    name="block"
                    required
                    defaultValue={row?.blockId ?? edit.blockId ?? ""}
                  >
                    <option value="">Bina seçin</option>
                    {data.blocks.map((b) => (
                      <option key={b.id} value={b.id}>
                        {b.code} · {b.name}
                      </option>
                    ))}
                  </select>
                </label>
              )}
              {row && (
                <p>
                  Atama değişirse mevcut oturum ve önceki karar yetkileri sona
                  erer.
                </p>
              )}
              {!row &&
                (person ? (
                  <button
                    type="button"
                    className="btn"
                    onClick={() => select(undefined)}
                  >
                    {person.number} · {person.name} — Değiştir
                  </button>
                ) : (
                  <Directory<Person>
                    key={role}
                    kind={student ? "ogrenci" : "personel"}
                    render={(p) => (
                      <button
                        type="button"
                        className="link"
                        onClick={() => select(p)}
                      >
                        {p.number} · {p.name}
                      </button>
                    )}
                  />
                ))}
            </>
          )}
          {action === "Yetki" && (
            <>
              <label>
                <input
                  type="checkbox"
                  name="leave"
                  defaultChecked={row?.canDecideLeave}
                />{" "}
                İzin kararı
              </label>
              <label>
                <input
                  type="checkbox"
                  name="move"
                  defaultChecked={row?.canDecideMove}
                />{" "}
                Bina içi yatak değişikliği kararı
              </label>
            </>
          )}
          {(action === "Parola" || action === "Askıya al") && (
            <p>Mevcut oturumlar geçersiz olacak. İşlemi onaylıyor musunuz?</p>
          )}
          {error && <p role="alert">{error}</p>}
          {!row && !person && <p id="person-needed">Onaylamak için listeden bir {student?"öğrenci":"personel"} seçin.</p>}
          <div className="toolbar">
            <button
              type="button"
              className="btn"
              disabled={busy}
              onClick={close}
            >
              Vazgeç
            </button>
            <button
              className="btn primary"
              disabled={busy || (!row && !person)}
              aria-describedby={!row && !person?"person-needed":undefined}
            >
              {busy ? "Kaydediliyor…" : "Onayla"}
            </button>
          </div>
        </form>
      )}
    </Modal>
  );
}

type Right = { capability: string; granted: boolean };
function BlockRights({ row, close }: { row: Account; close: () => void }) {
  const { refresh, toast } = useApp();
  const [rights, set] = useState<Right[]>();
  const [error, fail] = useState("");
  const [busy, wait] = useState(false);
  useEffect(() => {
    const c = new AbortController();
    api<Right[]>("/accounts/" + row.id + "/rights", undefined, c.signal)
      .then(data => { if (!c.signal.aborted) set(data); })
      .catch(e => { if (!c.signal.aborted) fail(e.message); });
    return () => c.abort();
  }, [row.id]);
  async function change(right: Right) {
    if (busy) return;
    wait(true);
    try {
      await api("/accounts/rights", { accountId: row.id, version: row.version,
        capability: right.capability, granted: !right.granted });
      toast("Bina erişimi güncellendi.");
      refresh();
      close();
    } catch (e) { fail((e as Error).message); refresh(); }
    finally { wait(false); }
  }
  return <Modal title="Bina erişimi" close={() => { if (!busy) close(); }}>
    <p>{row.name} · {row.username}</p>
    <p>Her değişiklik açık oturumları sonlandırır. Bina değiştiğinde izinler taşınmaz.</p>
    {error ? <p role="alert">{error}</p> : !rights ? <Loading /> :
      rights.map(r => <div className="account-row" key={r.capability}>
        <span>{r.capability === "Mali" ? "Ücret ve ödeme görüntüleme" : r.capability}</span>
        <button className="btn" disabled={busy} onClick={() => change(r)}>
          {r.granted ? "Geri al" : "İzin ver"}
        </button>
      </div>)}
  </Modal>;
}

export function Accounts() {
  const { user, data } = useApp();
  const [edit, open] = useState<Edit>();
  const [rights, manageRights] = useState<Account>();
  const [params] = useSearchParams();
  const selected = data.blocks.find((b) => b.id === Number(params.get("bina")));
  return (
    <div className="stack">
      <Title
        title="Kullanıcılar"
        subtitle={
          selected
            ? selected.name + " · Bina müdürleri"
            : "Kişi bağları, bina atamaları ve erişim yetkileri"
        }
      >
        <button
          className="btn primary"
          onClick={() => open({ action: "Yeni", blockId: selected?.id })}
        >
          Kullanıcı oluştur
        </button>
      </Title>
      {selected && (
        <div className="toolbar">
          <Link className="btn" to="/binalar">
            Binalara dön
          </Link>
          <Link className="btn" to="/kullanicilar">
            Tüm kullanıcılar ve atamalar
          </Link>
        </div>
      )}
      <section className="panel account-panel">
        <Directory<Account>
          kind="hesap"
          key={selected?.id ?? 0}
          blockId={selected?.id}
          render={(row) => {
            const block = data.blocks.find((b) => b.id === row.blockId);
            const retired = ["Operasyon", "Muhasebe"].includes(row.role);
            const button = (action: Action, label: string = action) => (
              <button className="btn" onClick={() => open({ action, row })}>
                {label}
              </button>
            );
            return (
              <>
                <div>
                  <strong>
                    {row.name} · {row.username}
                  </strong>
                </div>
                <div>
                    {roleLabel(row.role)} {block?.name} ·{" "}
                    {row.enabled ? "Etkin" : "Askıda"}
                </div>
                {row.id === user.id ? (
                  <span>Hesabınız</span>
                ) : (
                  <div className="toolbar">
                    {row.role !== "Öğrenci" && button("Atama")}
                    {row.role === "Bina Müdürü" && button("Yetki")}
                    {row.role === "Bina Müdürü" && <button className="btn"
                      onClick={() => manageRights(row)}>Bina erişimi</button>}
                    {!retired &&
                      button(row.enabled ? "Askıya al" : "Etkinleştir")}
                    {!retired && button("Parola", "Parolayı sıfırla")}
                  </div>
                )}
              </>
            );
          }}
        />
      </section>
      {edit && <Editor edit={edit} close={() => open(undefined)} />}
      {rights && <BlockRights row={rights} close={() => manageRights(undefined)} />}
    </div>
  );
}
