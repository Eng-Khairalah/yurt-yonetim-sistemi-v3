import { RemoveRecord } from "./RemoveRecord";
import { CapacityEditor } from "./CapacityEditor";
import { AddMenu } from "./AddMenu";
import { Link } from "react-router-dom";
import {
  CircleCheck,
  CircleUserRound,
  Wrench,
  Pencil,
} from "lucide-react";
import { Avatar, Title, Empty, Status, useApp } from "./shared";
import type { RoomDetailRecord } from "./records";
export function RoomInfo({ room }: { room: RoomDetailRecord }) {
  const { open, can, data, refresh } = useApp();
  const block = data.blocks.find((b) => b.id === room.blockId);
  // Başlık sayıları ve kartlar aynı oda yanıtından hesaplanır.
  const slots = room.slots;
  const maintenance = slots.filter((b) => b.state === "Bakımda").length;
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
        {room.enabled && can("beds") && <CapacityEditor room={room} beds={slots} refresh={refresh} />}
        {can("rooms") && <RemoveRecord kind="Room" record={room} label={room.label} />}
        <AddMenu room={room} />
      </Title>
      <section className="panel">
        <div className="panel-head">
          <h2>Yataklar</h2>
          <span className="muted">
            {!room.enabled && "Oda kullanıma kapalı · "}
            Kapasite {occupied + available + maintenance} · {occupied} dolu · {available} boş · {maintenance} bakımda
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
                      <Avatar name={b.studentName ?? "Öğrenci"} />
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
