import { CalendarField } from "./CalendarField";
import { useEffect, useState, useRef } from "react";
import { useSearchParams, Link } from "react-router-dom";
import {
  api,
  date,
  digits,
  Empty,
  Failure,
  Loading,
  Modal,
  Status,
  useApp,
} from "./shared";
import "./programs.css";
import { Camera, BookOpen, Leaf, Crown, CalendarDays } from "lucide-react";

type Activity = {
  id: number;
  name: string;
  organizer: string;
  description: string;
  location: string;
  startsAt: string;
  opensAt: string;
  closesAt: string;
  capacity: number;
  available: number;
  status: string;
  windowState: string;
  version: string;
  altText: string | null;
  hasPoster: boolean;
  applications:number; approved:number; rejected:number; pending:number;
};
type Entry = {
  id: number;
  programId: number;
  version: string;
  studentName: string;
  studentId:number; studentNumber:string; matches:number;
  status: string;
  reason: string | null;
  appliedAt: string;
  changedAt: string | null;
};
type Data = {
  items: (Activity & { total: number })[];
  applications: Entry[];
  audience: { programId: number; blockId: number; blockName: string }[];
};
type Block = { id: number; name: string };
const path = "/programs";
const imageUrl = (p: Activity) =>
  "/api/programs/" + p.id + "/poster?v=" + encodeURIComponent(p.version);
export function ProgramDesk() {
  const { revision, refresh, data } = useApp();
  return (
    <div className="stack">
      <h1>Programlar</h1>

      <Programs revision={revision} refresh={refresh} blocks={data.blocks} />
    </div>
  );
}
function Poster({ src, alt }: { src?: string; alt: string }) {
  const [failed, set] = useState("");
  const Icon = /fotoğraf/i.test(alt)
    ? Camera
    : /mutfak/i.test(alt)
      ? Leaf
      : /öykü/i.test(alt)
        ? BookOpen
        : /satranç/i.test(alt)
          ? Crown
          : CalendarDays;
  return src && src !== failed ? (
    <img className="event-image" src={src} alt={alt} onError={() => set(src)} />
  ) : (
    <div className="event-art" role="img" aria-label={alt}>
      <Icon aria-hidden size={52} strokeWidth={1.6} />
      YYS · Etkinlik
    </div>
  );
}

export function Programs({
  revision,
  refresh,
  blocks,
  mine = false,
  home = false,
}: {
  revision: number;
  refresh: () => void;
  blocks?: Block[];
  mine?: boolean;
  home?: boolean;
}) {
  const [params, changeParams] = useSearchParams();
  const id = home ? null : params.get("id");
  const focus=blocks && id ? params.get("application") : null;
  const [criteria,update]=useState({key:"",applicant:"",decision:"",part:1});
  const scope=id+"/"+focus;
  const criteriaNow=criteria.key===scope?criteria:{key:scope,applicant:"",decision:"",part:1};
  const {applicant,decision:status,part}=criteriaNow;
  const [q, search] = useState("");
  const [filter, choose] = useState("");
  const [page, go] = useState(1);
  const [edit, open] = useState<Activity | "new">();
  const [busy, wait] = useState(false);
  const [error, fail] = useState("");
  const [notice, tell] = useState("");
  const [decision, ask] = useState<{
    item: Activity;
    action: string;
    entry?: Entry;
  }>();
  const [result, set] = useState<{
    key: string;
    data?: Data;
    error?: string;
  }>();
  const url =
    path +
    "?" +
    new URLSearchParams({
      page: String(id?1:page),
      mine: String(mine),
      q:id?"":q,
      filter:id?"":filter,
      ...(blocks && id ? {applicant,decision:status,part:String(part),...(focus?{focus}:{})}:{}),
      ...(id ? { id } : {}),
    });
  const key = revision + url;
  useEffect(() => {
    const c = new AbortController();
    const timer = setTimeout(
      () =>
        api<Data>(url, undefined, c.signal)
          .then((data) => {
            if (c.signal.aborted) return;
            if (page > 1 && !data.items.length) go(page - 1);
            else set({ key, data });
          })
          .catch((e) => {
            if (!c.signal.aborted) set({ key, error: e.message });
          }),
      q || applicant ? 200 : 0,
    );
    return () => {
      clearTimeout(timer);
      c.abort();
    };
  }, [url, key, q, page,applicant]);
  const current = result?.key === key ? result : undefined;
  const data = current?.data;
  function begin(item: Activity, action: string, entry?: Entry) {
    fail("");
    tell("");
    ask({ item, action, entry });
  }
  async function act(reason: string) {
    if (!decision || busy) return;
    const { item, action, entry } = decision;
    wait(true);
    fail("");
    try {
      if (entry || action === "Başvur")
        await api(path + "/apply", {
          action,
          programId: item.id,
          ...(entry ? { id: entry.id, version: entry.version, reason } : {}),
        });
      else await api(path, { id: item.id, version: item.version, action });
      tell(item.name + " · İşlem kaydedildi.");
      ask(undefined);
      refresh();
    } catch (e) {
      fail((e as Error).message);
      refresh();
    } finally {
      wait(false);
    }
  }
  return (
    <section className="stack">
      {home ? (
        <h2>Yaklaşan programlar</h2>
      ) : (
        <div className="toolbar">
          {blocks && (
            <button className="btn primary" onClick={() => open("new")}>
              Yeni program
            </button>
          )}
          {id ? (
            <button className="btn" onClick={() => changeParams({})}>
              Tümünü göster
            </button>
          ) : (
            <>
              <label className="field">
                Program ara
                <input
                  type="search"
                  value={q}
                  maxLength={100}
                  onChange={(e) => {
                    search(e.target.value);
                    go(1);
                  }}
                />
              </label>
              <label className="field">
                Kayıt durumu
                <select
                  value={filter}
                  onChange={(e) => {
                    choose(e.target.value);
                    go(1);
                  }}
                >
                  <option value="">Tümü</option>
                  {[
                    "Açık",
                    "Dolu",
                    "Yakında",
                    "Kapalı",
                    ...(blocks ? ["Taslak", "İptal", "Arşiv"] : []),
                  ].map((k) => (
                    <option key={k}>{k}</option>
                  ))}
                </select>
              </label>
            </>
          )}
        </div>
      )}
      {notice && <p role="status">{notice}</p>}
      {current?.error ? (
        <Failure error={current.error} retry={refresh} />
      ) : !data ? (
        <Loading />
      ) : (
        <>
          {(!home
            ? !data.items.length
            : !data.items.some(
                (i) => new Date(i.startsAt + "+03:00").getTime() > Date.now(),
              )) && <Empty text="Uygun program bulunamadı." />}
          <div className="event-grid">
            {(home
              ? data.items
                  .filter(
                    (i) =>
                      new Date(i.startsAt + "+03:00").getTime() > Date.now(),
                  )
                  .slice(0, 3)
              : data.items
            ).map((item) => {
              const entries = data.applications.filter(
                (a) => a.programId === item.id,
              );
              const audience = data.audience.filter(a=>a.programId===item.id).map(a=>a.blockName);
              const canApply = !blocks && !mine && !entries.length && item.windowState === "Açık";
              const closed=item.windowState==="Kapalı";
              const started=Date.parse(item.startsAt+"+03:00")<=Date.now();
              const active = ["Dolu", "Açık"].includes(item.windowState);
              if(!id) return (
                <article key={item.id} className="panel ticket event-summary">
                  <Poster src={item.hasPoster ? imageUrl(item) : undefined} alt={item.altText ?? item.name}/>
                  <div className="toolbar">
                    <Status value={item.windowState}/>
                    {entries[0] && <Status value={entries[0].status}/>}
                  </div>
                  <h2>{item.name}</h2>
                  <p>{date(item.startsAt,true)} · {item.location}</p>
                  {blocks && <p>{item.applications} başvuru · {closed?"Kayıt sona erdi":audience.join(", ")||"Tüm Yurt"}</p>}
                  <div className="event-actions">
                    {blocks ? <>
                      {item.status==="Taslak" && <button className="btn primary" onClick={()=>begin(item,"Yayınla")}>Yayınla</button>}
                      <Link className="btn" to={"?id="+item.id}>Programı aç</Link>
                    </> : <>
                      <button disabled={!canApply} className="btn primary" onClick={()=>begin(item,"Başvur")}>
                        {entries.length?"Başvuru yapıldı":"Başvur"}
                      </button>
                      <Link className="btn" to={(home?"/ogrenci/programlar":"")+"?id="+item.id}>Ayrıntılar</Link>
                    </>}
                  </div>
                </article>
              );
              return (
                <article className="panel stack ticket" key={item.id}>
                  <Poster
                    src={item.hasPoster ? imageUrl(item) : undefined}
                    alt={item.altText ?? item.name}
                  />
                  <div>
                    <Status value={item.windowState} />
                    <h2>{item.name}</h2>
                    <p>
                      {item.organizer} · {item.location}
                    </p>
                  </div>
                  <p><strong>Hedef Kitle</strong> · {audience.length ? audience.join(", ") : "Tüm Yurt"}</p>
                  <p>{item.description}</p>
                  {!blocks && <p>{entries.length ? "Başvuru durumu · "+entries[0].status : canApply?"Başvuruya uygun":"Kayıt durumu · "+item.windowState}</p>}
                  <p>
                    Etkinlik · {date(item.startsAt, true)}
                    <br />
                    Kayıt · {date(item.opensAt, true)} –{" "}
                    {date(item.closesAt, true)}
                  </p>
                  <strong>
                    {active ? item.available+" / "+item.capacity+" yer kaldı" :
                      (closed?"Kayıt sona erdi · ":"")+"Kapasite "+item.capacity}
                  </strong>
                  <>
                      {blocks ? (
                        <div className="toolbar">
                          {!closed && ["Taslak", "Yayında"].includes(item.status) && (
                            <button className="btn" onClick={() => open(item)}>
                              Düzenle
                            </button>
                          )}
                          {item.status === "Taslak" && (
                            <button
                              className="btn primary"
                              onClick={() => begin(item, "Yayınla")}
                            >
                              Yayınla
                            </button>
                          )}
                          {!closed && item.status === "Yayında" && (
                            <button
                              className="btn"
                              onClick={() => begin(item, "İptal")}
                            >
                              Programı iptal et
                            </button>
                          )}
                          {(item.status==="Taslak" || item.status==="İptal" || (item.status==="Yayında" && started)) && (
                            <button
                              className="btn"
                              onClick={() => begin(item, "Arşiv")}
                            >
                              Arşivle
                            </button>
                          )}
                        </div>
                      ) : (
                        canApply && (
                          <button
                            className="btn primary"
                            onClick={() => begin(item, "Başvur")}
                          >
                            Başvur
                          </button>
                        )
                      )}
                      {blocks && <>
                        <h3>Başvurular · {item.applications}</h3>
                        <p>Bekleyen {item.pending} · Onaylanan {item.approved} · Reddedilen {item.rejected} · Kalan {item.available}</p>
                        <form className="toolbar" key={scope} onSubmit={e=>{
                          e.preventDefault();
                          update({...criteriaNow,applicant:String(new FormData(e.currentTarget).get("q")).trim(),part:1});
                        }}>
                          <label className="field">Başvuran ara<input type="search" name="q" maxLength={100} defaultValue={applicant}/></label>
                          <button className="btn">Ara</button>
                          <label className="field">Başvuru durumu<select value={status} onChange={e=>update({...criteriaNow,decision:e.target.value,part:1})}>
                            <option value="">Tümü</option><option value="Bekliyor">Onay Bekleyenler</option>
                            <option value="Onaylandı">Onaylananlar</option><option value="Reddedildi">Reddedilenler</option>
                            <option>Geri çekildi</option><option>İptal</option>
                          </select></label>
                        </form>
                        {!entries.length && <p>Bu sayfada başvuru yok.</p>}
                      </>}
                      {entries.map((a) => (
                        <div key={a.id} className={"stack event-entry"+(focus===String(a.id)?" focused-entry":"")}>
                          {blocks && <Link className="link" to={"/ogrenciler/"+a.studentId}>{a.studentNumber} · Öğrenci ayrıntıları</Link>}
                          <p>
                            {a.studentName} · {a.status} ·{" "}
                            {date(a.appliedAt, true)}
                          </p>
                          {a.changedAt && (
                            <p>
                              {date(a.changedAt, true)} · {a.reason}
                            </p>
                          )}
                          {active &&
                            (blocks
                              ? a.status === "Bekliyor" && (
                                  <div className="toolbar">
                                    <button
                                      disabled={!item.available}
                                      className="btn"
                                      onClick={() =>
                                        begin(item, "Onaylandı", a)
                                      }
                                    >
                                      Onayla
                                    </button>
                                    <button
                                      className="btn"
                                      onClick={() =>
                                        begin(item, "Reddedildi", a)
                                      }
                                    >
                                      Reddet
                                    </button>
                                  </div>
                                )
                              : ["Bekliyor", "Onaylandı"].includes(
                                  a.status,
                                ) && (
                                  <button
                                    className="btn"
                                    onClick={() =>
                                      begin(item, "Geri çekildi", a)
                                    }
                                  >
                                    Başvuruyu geri çek
                                  </button>
                                ))}
                        </div>
                      ))}
                      {blocks && (part>1 || entries[0]?.matches>20) && <div className="toolbar">
                        <button className="btn" disabled={part===1} onClick={()=>update({...criteriaNow,part:part-1})}>Önceki</button>
                        Sayfa {part}
                        <button className="btn" disabled={part*20>=(entries[0]?.matches??0)} onClick={()=>update({...criteriaNow,part:part+1})}>Sonraki</button>
                      </div>}
                    </>
                </article>
              );
            })}
          </div>
          {!home && data.items[0]?.total > 12 && (
            <div className="toolbar">
              <button
                className="btn"
                disabled={page === 1}
                onClick={() => go(page - 1)}
              >
                Önceki
              </button>
              {page}
              <button
                className="btn"
                disabled={page * 12 >= data.items[0].total}
                onClick={() => go(page + 1)}
              >
                Sonraki
              </button>
            </div>
          )}
        </>
      )}
      {decision && (
        <Modal
          title="Program işlemi"
          close={() => {
            if (!busy) ask(undefined);
          }}
        >
          <form
            className="stack"
            onSubmit={(e) => {
              e.preventDefault();
              act(String(new FormData(e.currentTarget).get("reason") ?? ""));
            }}
          >
            <strong>
              {decision.item.name} · {decision.action}
            </strong>
            {decision.action === "Geri çekildi" && (
              <p>
                Onaylı yer serbest kalır. Aynı programa yeniden başvuramazsınız.
              </p>
            )}
            {decision.entry && (
              <label className="field">
                Gerekçe
                <textarea name="reason" required maxLength={400} />
              </label>
            )}
            {error && <p role="alert">{error}</p>}
            <div className="modal-foot">
              <button
                className="btn"
                type="button"
                disabled={busy}
                onClick={() => ask(undefined)}
              >
                Vazgeç
              </button>
              <button className="btn primary" disabled={busy}>
                İşlemi doğrula
              </button>
            </div>
          </form>
        </Modal>
      )}
      {blocks && edit && (
        <Editor
          item={edit === "new" ? undefined : edit}
          blocks={blocks}
          audience={data?.audience ?? []}
          close={() => open(undefined)}
          done={() => {
            open(undefined);
            tell("Program kaydedildi.");
            refresh();
          }}
        />
      )}
    </section>
  );
}
function Editor({
  item,
  blocks,
  audience,
  close,
  done,
}: {
  item?: Activity;
  blocks: Block[];
  audience: Data["audience"];
  close: () => void;
  done: () => void;
}) {
  const [name, setName] = useState(item?.name ?? "");
  const input = useRef<HTMLInputElement>(null);
  const [filename, setFilename] = useState("");
  const [selected, select] = useState(()=>audience.filter(a=>a.programId===item?.id).map(a=>a.blockId));
  const [all, whole] = useState(selected.length===0);
  const [poster, setPoster] = useState<string>();
  const [remove, drop] = useState(false);
  const [alt, describe] = useState(item?.altText ?? "");
  const [error, fail] = useState("");
  const [busy, wait] = useState(false);
  const [loading, load] = useState(false);
  async function upload(file?: File) {
    if (!file) return;
    fail("");
    load(true);
    try {
      if (file.size > 524288 || file.type !== "image/png")
        throw Error("En fazla 512 KiB PNG seçin.");
      const image = await createImageBitmap(file).catch(()=>{throw Error("PNG dosyası okunamadı.");});
      const ok = image.width <= 1600 && image.height <= 1600;
      image.close();
      if (!ok) throw Error("Görsel en fazla 1600 × 1600 piksel olabilir.");
      const reader = new FileReader();
      const url = await new Promise<string>((resolve, reject) => {
        reader.onload = () => resolve(String(reader.result));
        reader.onerror = () => reject(Error("Dosya okunamadı."));
        reader.readAsDataURL(file);
      });
      setPoster(url);
      setFilename(file.name);
      drop(false);
    } catch (e) {
      fail((e as Error).message);
    } finally {
      load(false);
    }
  }
  return (
    <Modal
      title={item ? "Programı düzenle" : "Yeni program"}
      close={() => {
        if (!busy) close();
      }}
      wide
    >
      <form
        className="stack"
        onSubmit={async (e) => {
          e.preventDefault();
          if (busy || loading) return;
          if (!all && !selected.length) return fail("Bir bina seçin veya Tüm Yurt seçeneğini işaretleyin.");
          const f = new FormData(e.currentTarget);
          const fields = Object.fromEntries(f);
          const { opensAt, closesAt, startsAt } = fields;
          if (opensAt >= closesAt || closesAt > startsAt) {
            fail(
              "Kayıt başlangıcı bitişten önce, bitiş etkinlik saatinden geç olmamalı.",
            );
            return;
          }
          wait(true);
          fail("");
          try {
            await api(path, {
              ...fields,
              action: "Kaydet",
              id: item?.id,
              version: item?.version,
              capacity: Number(fields.capacity),
              blocks: all ? [] : selected,
              png: poster?.split(",")[1],
              altText: poster ? alt : undefined,
              removePoster: remove,
            });
            done();
          } catch (e) {
            fail((e as Error).message);
          } finally {
            wait(false);
          }
        }}
      >
        <div className="form-grid">
          <label className="field">
            Program adı
            <input
              name="name"
              required
              maxLength={100}
              value={name}
              onChange={(e) => setName(e.target.value)}
            />
          </label>
          <label className="field">
            Düzenleyen
            <input
              name="organizer"
              required
              maxLength={100}
              defaultValue={item?.organizer}
            />
          </label>
          <label className="field span">
            Açıklama
            <textarea
              name="description"
              required
              maxLength={600}
              defaultValue={item?.description}
            />
          </label>
          <label className="field">
            Yer
            <input
              name="location"
              required
              maxLength={120}
              defaultValue={item?.location}
            />
          </label>
          <label className="field">
            Kontenjan
            <input
              name="capacity"
              required
              inputMode="numeric"
              pattern="[0-9]{1,5}"
              defaultValue={item?.capacity}
              onInput={(e) =>
                (e.currentTarget.value = digits(e.currentTarget.value))
              }
            />
          </label>
          {(
            [
              ["opensAt", "Kayıt başlangıcı"],
              ["closesAt", "Kayıt bitişi"],
              ["startsAt", "Etkinlik zamanı"],
            ] as const
          ).map(([key, label]) => (
            <CalendarField
              key={key}
              label={label}
              name={key}
              kind="time"
              initial={item?.[key].slice(0, 16)}
            />
          ))}
          <fieldset className="span">
            <legend>Hedef Kitle</legend>
            <div className="toolbar">
              <label><input type="checkbox" checked={all} onChange={e=>{whole(e.target.checked);select([]);}}/> Tüm Yurt</label>
              <button type="button" className="btn" onClick={()=>{whole(false);select(blocks.map(b=>b.id));}}>Mevcut binaları seç</button>
              <button type="button" className="btn" onClick={()=>{whole(false);select([]);}}>Seçimi temizle</button>
            </div>
            <div className="toolbar">
              {blocks.map(b=><label key={b.id}><input type="checkbox" checked={selected.includes(b.id)}
                onChange={e=>{whole(false);select(e.target.checked?[...selected,b.id]:selected.filter(id=>id!==b.id));}}/> {b.name}</label>)}
            </div>
            <small>{all ? "Tüm binalar ve gelecekte eklenecek binalar" : selected.length+" bina seçildi"}</small>
          </fieldset>
          <div className="field span">
            <strong>Afiş · PNG, 512 KiB, 1600 × 1600</strong>
            <input ref={input} type="file" hidden style={{display:"none"}} accept="image/png"
              onChange={e=>{void upload(e.target.files?.[0]);e.target.value="";}} />
            <button type="button" className="btn" disabled={loading || busy} onClick={()=>input.current?.click()}>
              {poster || (item?.hasPoster && !remove) ? "Dosyayı Değiştir" : "Dosya Seç"}
            </button>
            <span role="status" style={{overflowWrap:"anywhere"}}>{loading ? "Okunuyor…" : filename || (item?.hasPoster && !remove ? "Kayıtlı afiş" : "Henüz Dosya Seçilmedi")}</span>
          </div>
          {poster && (
            <label className="field span">
              Görsel açıklaması
              <input
                required
                maxLength={160}
                value={alt}
                onChange={(e) => describe(e.target.value)}
              />
            </label>
          )}
        </div>
        <strong>Önizleme · {name}</strong>
        <Poster
          src={
            poster ?? (item?.hasPoster && !remove ? imageUrl(item) : undefined)
          }
          alt={alt || name}
        />
        {(poster || (item?.hasPoster && !remove)) && (
          <button
            type="button"
            className="btn"
            onClick={() => {
              if (loading || busy) return;
              drop(true);
              setFilename("");
              setPoster(undefined);
            }}
          >
            Dosyayı Kaldır
          </button>
        )}
        {error && <p role="alert">{error}</p>}
        <div className="modal-foot">
          <button type="button" className="btn" disabled={busy} onClick={close}>
            Vazgeç
          </button>
          <button className="btn primary" disabled={busy || loading}>
            Kaydet
          </button>
        </div>
      </form>
    </Modal>
  );
}
