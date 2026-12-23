import { useId, useRef } from "react";
import { ChevronDown, Plus } from "lucide-react";
import { useApp } from "./shared";
import type { RoomDetailRecord } from "./records";
import "./add-menu.css";

export function AddMenu({
  blockId,
  room,
}: {
  blockId?: number;
  room?: RoomDetailRecord;
}) {
  const { can, open, data } = useApp();
  const id = useId();
  const menu = useRef<HTMLDivElement>(null);
  const trigger = useRef<HTMLButtonElement>(null);
  const available =
    room?.enabled && can("check-in")
      ? room.slots.filter((b) => b.enabled && b.state === "Boş" && !b.studentId)
      : [];
  const addRoom = can("rooms") && data.blocks.length > 0;
  const addBlock = !room && can("blocks");
  const addBed = room && can("beds");
  if (!addBlock && !addRoom && !addBed && !available.length) return null;
  function choose(...args: Parameters<typeof open>) {
    menu.current?.hidePopover();
    trigger.current?.focus({ preventScroll: true });
    open(...args);
  }
  return (
    <>
      <button
        type="button"
        className="btn primary"
        ref={trigger}
        popoverTarget={id}
        onClick={(e) => {
          const rect = e.currentTarget.getBoundingClientRect();
          const style = menu.current!.style;
          style.left = Math.max(8, rect.right - 300) + "px";
          const below = innerHeight - rect.bottom - 14;
          const above = rect.top - 14;
          const up = below < 220 && above > below;
          style.top = up ? "auto" : rect.bottom + 6 + "px";
          style.bottom = up ? innerHeight - rect.top + 6 + "px" : "auto";
          style.maxHeight = Math.max(44, up ? above : below) + "px";
        }}
      >
        <Plus size={17} aria-hidden /> Ekle{" "}
        <ChevronDown size={16} aria-hidden />
      </button>
      <div
        className="add-options"
        id={id}
        popover="auto"
        ref={menu}
        role="group"
        aria-label="Ekleme seçenekleri"
      >
        {addBlock && (
          <button type="button" onClick={() => choose("blocks")}>
            Yeni bina
          </button>
        )}
        {addRoom && (
          <button
            type="button"
            onClick={() =>
              choose("rooms", { blockId: room?.blockId ?? blockId })
            }
          >
            Yeni oda
          </button>
        )}
        {room && addBed && (
          <button
            type="button"
            onClick={() =>
              choose("beds", { roomId: room.id, label: room.label })
            }
          >
            Yatak ekle
          </button>
        )}
        {available.map((b) => (
          <button
            key={b.id}
            type="button"
            onClick={() => choose("check-in", { preferredBedId: b.id })}
          >
            {b.label} · Yatak ata
          </button>
        ))}
      </div>
    </>
  );
}
