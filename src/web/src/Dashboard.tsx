import { Link } from "react-router-dom";
import {
  ArrowRight,
  ArrowUpRight,
  BedDouble,
  CalendarDays,
  ClipboardList,
  DoorOpen,
  Wallet,
  Users,
  Building2,
} from "lucide-react";
import { useApp, Avatar, date, money, Empty, Status } from "./shared";
export function Dashboard() {
  const { summary: s, data, beds } = useApp();
  const capacity = s.capacity,
    occupied = s.occupied;
  const cards = [
    {
      label: "Yurtta kalan",
      value: occupied,
      hint: s.students + " kayıtlı öğrenci",
      icon: Users,
      url: "/ogrenciler?filter=active",
      tone: "teal",
    },
    {
      label: "Boş yatak",
      value: s.available,
      hint: capacity + " kullanılabilir yatak",
      icon: BedDouble,
      url: "/odalar?filter=available",
      tone: "indigo",
    },
    {
      label: "Vadesi geçen tutar",
      value: money(s.overdue),
      hint: s.overdueCount + " açık tahakkuk",
      icon: Wallet,
      url: "/odemeler?filter=overdue",
      tone: "coral",
    },
    {
      label: "Bekleyen izinler",
      value: s.pendingLeaves,
      hint: s.activeLeaves + " öğrenci şu an izinli",
      icon: ClipboardList,
      url: "/izinler?filter=pending",
      tone: "gold",
    },
  ];
  const focus = data.leaves.filter((l) => l.status === "Bekliyor").slice(0, 4);
  return (
    <div className="stack overview">
      <div className="title">
        <div>
          <h1>Genel Bakış</h1>
          <p className="muted">Yurdun güncel durumu ve son işlemler</p>
        </div>
        <span className="today">
          <CalendarDays />
          {new Date(s.asOf).toLocaleDateString("tr-TR-u-nu-latn", {
            day: "numeric",
            month: "long",
            year: "numeric",
            weekday: "long",
          })}
        </span>
      </div>
      <div className="metrics">
        {cards.map(({ label, value, hint, icon: Icon, url, tone }) => (
          <Link key={url} to={url} className="panel metric">
            <div>
              <span className={"metric-icon " + tone}>
                <Icon />
              </span>
              {label}
              <ArrowUpRight />
            </div>
            <strong>{value}</strong>
            <small>{hint}</small>
          </Link>
        ))}
      </div>
      <div className="overview-split">
        <section className="panel">
          <div className="panel-head">
            <h2>Yatak doluluğu</h2>
            <Link to="/odalar" className="link">
              Odalar <ArrowRight />
            </Link>
          </div>
          <div className="distribution">
            <div>
              <div
                className="donut"
                style={{
                  background:
                    "conic-gradient(var(--brand) " +
                    (capacity ? (occupied * 100) / capacity : 0) +
                    "%, #e6eeef 0)",
                }}
              >
                <div>
                  <strong>
                    %{capacity ? Math.round((occupied * 100) / capacity) : 0}
                  </strong>
                  <small>Doluluk</small>
                </div>
              </div>
              <div className="legend">
                <span>Dolu {occupied}</span>
                <span>Boş {s.available}</span>
              </div>
            </div>
            <div className="bars">
              {data.blocks.map((b) => {
                const inBlock = beds.filter(
                    (v) => v.blockId === b.id && v.enabled,
                  ),
                  used = inBlock.filter((v) => v.state === "Dolu").length;
                return (
                  <div className="bar-row" key={b.id}>
                    <span title={b.name}>{b.code} Blok</span>
                    <div>
                      <i
                        style={{
                          width:
                            (inBlock.length
                              ? (used * 100) / inBlock.length
                              : 0) + "%",
                        }}
                      />
                    </div>
                    <small>
                      {used} / {inBlock.length}
                    </small>
                  </div>
                );
              })}
              {!data.blocks.length && <Empty text="Henüz bina yok." />}
            </div>
          </div>
          <div className="capacity-note">
            <Building2 /> {beds.length} yataktan {beds.length - capacity} tanesi
            bakımda.
          </div>
        </section>
        <section className="panel">
          <div className="panel-head">
            <h2>İzin talepleri</h2>
            <Link to="/izinler?filter=pending" className="link">
              Tümü <ArrowRight />
            </Link>
          </div>
          {focus.map((l) => (
            <Link
              className="request"
              key={l.id}
              to={"/ogrenciler/" + l.studentId}
            >
              <Avatar name={l.studentName} />
              <span>
                <b>{l.studentName}</b>
                <small>
                  {date(l.startAt)} – {date(l.endAt)}
                </small>
              </span>
              <Status value={l.status} />
            </Link>
          ))}
          {!focus.length && <Empty text="Bekleyen izin talebi yok." />}
        </section>
      </div>
      <section className="panel">
        <div className="panel-head">
          <h2>Son giriş ve çıkışlar</h2>
          <Link className="link" to="/giris-cikis">
            Hareketler <ArrowRight />
          </Link>
        </div>
        {data.gates.length ? (
          <div className="table-wrap">
            <table>
              <thead>
                <tr>
                  <th>Öğrenci</th>
                  <th>Öğrenci no</th>
                  <th>Hareket</th>
                  <th>Tarih ve saat</th>
                  <th>İşlem</th>
                </tr>
              </thead>
              <tbody>
                {data.gates.slice(0, 8).map((g) => (
                  <tr key={g.id}>
                    <td>
                      <Link
                        className="person"
                        to={"/ogrenciler/" + g.studentId}
                      >
                        <Avatar name={g.studentName} />
                        {g.studentName}
                      </Link>
                    </td>
                    <td>{g.studentNumber}</td>
                    <td>
                      <Status value={g.direction} />
                    </td>
                    <td>{date(g.eventAt, true)}</td>
                    <td>
                      <Link className="link" to={"/ogrenciler/" + g.studentId}>
                        Profili aç <DoorOpen />
                      </Link>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        ) : (
          <Empty text="Henüz hareket kaydı yok." />
        )}
      </section>
    </div>
  );
}
