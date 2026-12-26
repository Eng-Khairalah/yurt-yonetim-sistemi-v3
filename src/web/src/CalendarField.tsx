import { useId, useState, useRef, useLayoutEffect } from "react";
import { CalendarDays, ChevronLeft, ChevronRight } from "lucide-react";
import {
  calendarText,
  latin,
  monthLength,
  months,
  pad,
  parseCalendar,
  weekday,
  weekdays,
  type CalendarKind,
} from "./calendar";
import "./calendar.css";

type Props = {
  label: string;
  kind: CalendarKind;
  name?: string;
  value?: string;
  initial?: string;
  min?: string;
  max?: string;
  onChange?: (iso: string) => void;
  error?: string;
  optional?: boolean;
};
const localDay = new Intl.DateTimeFormat("tr-TR-u-ca-gregory-nu-latn", {
  timeZone: "Europe/Istanbul",
  year: "numeric",
  month: "2-digit",
  day: "2-digit",
});
const yearText = (year: number) => String(year).padStart(4, "0");
const isoDay = (year: number, month: number, day: number) =>
  yearText(year) + "-" + pad(month) + "-" + pad(day);
export function CalendarField({
  optional = false,
  label,
  kind,
  name,
  value,
  initial = "",
  min,
  max,
  onChange,
  error,
}: Props) {
  const uid = useId();
  const input = useRef<HTMLInputElement>(null);
  const [draft, setDraft] = useState({
    iso: value ?? initial,
    text: calendarText(value ?? initial),
  });
  const [open, show] = useState(false);
  const [touched, touch] = useState(false);
  const iso = value ?? draft.iso;
  const raw = iso === draft.iso ? draft.text : calendarText(iso);
  const hint =
    kind === "month"
      ? "AA.YYYY"
      : kind === "day"
        ? "GG.AA.YYYY"
        : "GG.AA.YYYY SS:DD";
  const problem =
    error ||
    (optional && !raw ? "" : !iso
      ? "Geçerli bir tarih girin. Örnek biçim " + hint
      : min && iso < min
        ? "En erken " + calendarText(min)
        : max && iso > max
          ? "En geç " + calendarText(max)
          : "");
  useLayoutEffect(() => {
    input.current?.setCustomValidity(problem);
  }, [problem]);
  function commit(text: string) {
    const parsed = parseCalendar(text, kind);
    setDraft({
      iso: parsed,
      text: parsed ? calendarText(parsed) : latin(text),
    });
    onChange?.(parsed);
  }
  return (
    <div className="field calendar-field" dir="ltr">
      <label htmlFor={uid}>{label}</label>
      <div className="calendar-line">
        <input
          ref={input}
          id={uid}
          type="text"
          autoComplete="off"
          required={!optional}
          value={raw}
          placeholder={hint}
          max={max}
          min={min}
          maxLength={24}
          aria-invalid={!!problem && (touched || !!error)}
          aria-describedby={
            error
              ? "report-day-error"
              : touched && problem
                ? uid + "-error"
                : undefined
          }
          onChange={(e) => commit(e.target.value)}
          onBlur={() => touch(true)}
          onInvalid={() => touch(true)}
          onKeyDown={(e) => {
            if (e.altKey && e.key === "ArrowDown") {
              e.preventDefault();
              show(true);
            }
          }}
        />
        {name && <input type="hidden" name={name} value={iso} />}
        <button
          type="button"
          className="btn"
          aria-label={"Takvimi aç · " + label.toLocaleLowerCase("tr-TR")}
          aria-haspopup="dialog"
          // Hata metni düğmeyi tıklama tamamlanmadan kaydırmasın.
          onMouseDown={(event) => {
            if (problem && document.activeElement === input.current) event.preventDefault();
          }}
          onClick={(event) => {
            event.currentTarget.focus();
            show(true);
          }}
        >
          <CalendarDays size={18} />
        </button>
      </div>
      {problem && touched && !error && (
        <small className="error" id={uid + "-error"}>
          {problem}
        </small>
      )}
      {open && (
        <Picker
          label={label}
          kind={kind}
          min={min}
          max={max}
          initial={iso}
          dismiss={() => show(false)}
          choose={(v) => {
            commit(v);
            show(false);
            touch(true);
          }}
        />
      )}
    </div>
  );
}
function Picker({
  label,
  kind,
  initial,
  min,
  max,
  dismiss,
  choose,
}: Props & { dismiss: () => void; choose: (value: string) => void }) {
  const dialog = useRef<HTMLDialogElement>(null);
  const grid = useRef<HTMLDivElement>(null);
  const monthly = kind === "month";
  const limit = (s: string) => (monthly ? s.slice(0, 7) : s.slice(0, 10));
  const clamp = (s: string) =>
    max && limit(s) > limit(max)
      ? limit(max)
      : min && limit(s) < limit(min)
        ? limit(min)
        : limit(s);
  const [cursor, move] = useState(() =>
    clamp(initial || parseCalendar(localDay.format(new Date()), "day")),
  );
  const [year, month, day = 1] = cursor.split("-").map(Number);
  const [clock, changeClock] = useState(initial?.slice(11, 16) || "09:00");
  const validClock = /^([01]\d|2[0-3]):[0-5]\d$/.test(clock);
  const [yearInput, editYear] = useState(yearText(year));
  const columns = monthly ? 3 : 7;
  const count = monthly ? 12 : monthLength(year, month);
  function go(y: number, m: number, d: number) {
    if (y < 1 || y > 9999) return;
    const next = clamp(isoDay(y, m, Math.min(d, monthLength(y, m))));
    move(next);
    editYear(next.slice(0, 4));
  }
  function turn(n: number) {
    const idx = month - 1 + n * (monthly ? 12 : 1);
    go(year + Math.floor(idx / 12), ((idx + 12) % 12) + 1, day);
  }
  function step(n: number) {
    if (monthly)
      return go(
        year + Math.floor((month - 1 + n) / 12),
        ((month + 11 + n) % 12) + 1,
        1,
      );
    const target = day + n;
    if (target > count)
      return go(
        month === 12 ? year + 1 : year,
        month === 12 ? 1 : month + 1,
        target - count,
      );
    if (target < 1) {
      const m = month === 1 ? 12 : month - 1,
        y = month === 1 ? year - 1 : year;
      return go(y, m, monthLength(y, m) + target);
    }
    go(year, month, target);
  }
  useLayoutEffect(() => {
    const d = dialog.current!;
    d.showModal();
    grid.current?.querySelector<HTMLButtonElement>("[tabindex='0']")?.focus();
    return () => d.close();
  }, []);
  useLayoutEffect(() => {
    if (grid.current?.contains(document.activeElement))
      grid.current.querySelector<HTMLButtonElement>("[tabindex='0']")?.focus();
  }, [cursor]);
  return (
    <dialog
      className="calendar-picker"
      ref={dialog}
      aria-label={label + " takvimi"}
      onCancel={(e) => {
        e.preventDefault();
        e.stopPropagation();
        dismiss();
      }}
      onKeyDown={(e) => {
        if (e.key === "Escape") {
          e.stopPropagation();
          e.preventDefault();
          dismiss();
        } else if (e.key === "Enter" && e.target instanceof HTMLInputElement)
          e.preventDefault();
      }}
    >
      <h2>{label}</h2>
      <div className="calendar-head">
        <button
          className="btn"
          type="button"
          aria-label={monthly ? "Önceki yıl" : "Önceki ay"}
          onClick={() => turn(-1)}
        >
          <ChevronLeft size={16} />
        </button>
        {!monthly && (
          <select
            value={month}
            aria-label="Takvim ayı"
            onChange={(e) => go(year, +e.target.value, day)}
          >
            {months.map((m, i) => (
              <option key={m} value={i + 1}>
                {m}
              </option>
            ))}
          </select>
        )}
        <input
          aria-label="Takvim yılı"
          inputMode="numeric"
          maxLength={4}
          value={yearInput}
          onBlur={() => editYear(yearText(year))}
          onChange={(e) => {
            const y = latin(e.target.value);
            if (/^\d{0,4}$/.test(y)) editYear(y);
            if (/^\d{4}$/.test(y) && +y > 0) go(+y, month, day);
          }}
        />
        <button
          className="btn"
          type="button"
          aria-label={monthly ? "Sonraki yıl" : "Sonraki ay"}
          onClick={() => turn(1)}
        >
          <ChevronRight size={16} />
        </button>
      </div>
      <div
        className={"calendar-cells" + (monthly ? " months" : "")}
        ref={grid}
        onKeyDown={(e) => {
          const n: Record<string, number> = {
            ArrowLeft: -1,
            ArrowRight: 1,
            ArrowUp: -columns,
            ArrowDown: columns,
          };
          if (n[e.key]) {
            e.preventDefault();
            step(n[e.key]);
          }
        }}
      >
        {!monthly &&
          weekdays.map((d, i) => (
            <abbr key={d} title={d}>
              {["Pzt", "Sal", "Çar", "Per", "Cum", "Cmt", "Paz"][i]}
            </abbr>
          ))}
        {Array.from({ length: count }, (_, i) => {
          const target = limit(
            isoDay(year, monthly ? i + 1 : month, monthly ? 1 : i + 1),
          );
          return (
            <button
              key={i}
              type="button"
              tabIndex={target === cursor ? 0 : -1}
              disabled={target !== clamp(target)}
              aria-pressed={target === cursor}
              aria-label={
                monthly ? months[i] + " " + year : calendarText(target)
              }
              style={
                !monthly && !i
                  ? { gridColumnStart: weekday(year, month, 1) + 1 }
                  : undefined
              }
              onClick={() => {
                move(target);
                if (kind !== "time") choose(target);
              }}
            >
              {monthly ? months[i] : i + 1}
            </button>
          );
        })}
      </div>
      {kind === "time" && (
        <label>
          Saat (24 saat)
          <input
            aria-label="Saat (24 saat)"
            value={clock}
            maxLength={5}
            placeholder="SS:DD"
            onChange={(e) => changeClock(latin(e.target.value))}
          />
          {!validClock && (
            <small>00:00 ile 23:59 arasında bir saat girin.</small>
          )}
        </label>
      )}
      <div className="toolbar">
        <button type="button" className="btn" onClick={dismiss}>
          Vazgeç
        </button>
        <button
          type="button"
          className="btn primary"
          disabled={kind === "time" && !validClock}
          onClick={() => choose(cursor + (kind === "time" ? "T" + clock : ""))}
        >
          Seç
        </button>
      </div>
    </dialog>
  );
}
