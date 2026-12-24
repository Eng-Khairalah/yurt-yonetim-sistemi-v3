export type CalendarKind = "day" | "month" | "time";
export const weekdays = [
  "Pazartesi",
  "Salı",
  "Çarşamba",
  "Perşembe",
  "Cuma",
  "Cumartesi",
  "Pazar",
];
// Gregoryen takvimde 1 Ocak 1 Pazartesi günüdür.
export function weekday(year: number, month: number, day: number) {
  const y = year - 1;
  let days =
    y * 365 +
    Math.floor(y / 4) -
    Math.floor(y / 100) +
    Math.floor(y / 400) +
    day -
    1;
  for (let m = 1; m < month; m++) days += monthLength(year, m);
  return days % 7;
}
export function longDay(value: string) {
  const iso = value.slice(0, 10);
  if (!validDay(iso)) return "—";
  const [y, m, d] = iso.split("-").map(Number);
  return [d, months[m - 1], y, weekdays[weekday(y, m, d)]].join(" ");
}
export const months = [
  "Ocak",
  "Şubat",
  "Mart",
  "Nisan",
  "Mayıs",
  "Haziran",
  "Temmuz",
  "Ağustos",
  "Eylül",
  "Ekim",
  "Kasım",
  "Aralık",
];
export const pad = (n: number) => String(n).padStart(2, "0");
export const latin = (value: string) =>
  value.replace(/[٠-٩۰-۹]/g, (d) => String(d.charCodeAt(0) & 15));
export function monthLength(year: number, month: number) {
  const leap = year % 4 === 0 && (year % 100 !== 0 || year % 400 === 0);
  return (
    [0, 31, leap ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][month] ?? 0
  );
}
export function validDay(iso: string) {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(iso)) return false;
  const [year, month, day] = iso.split("-").map(Number);
  return year > 0 && day > 0 && day <= monthLength(year, month);
}
export function parseCalendar(raw: string, kind: CalendarKind) {
  const value = latin(raw.trim());
  if (kind === "month") {
    const month = value.replace(/^(\d{2})[./](\d{4})$/, "$2-$1");
    return validDay(month + "-01") ? month : "";
  }
  const iso = value
    .replace(/^(\d{2})[./](\d{2})[./](\d{4})/, "$3-$2-$1")
    .replace(" ", "T");
  if (kind === "day") return validDay(iso) ? iso : "";
  return validDay(iso.slice(0, 10)) &&
    /^T([01]\d|2[0-3]):[0-5]\d(:[0-5]\d(\.\d{1,3})?)?$/.test(iso.slice(10))
    ? iso
    : "";
}
export function calendarText(iso: string) {
  if (!iso) return "";
  const [day, time] = iso.split("T");
  return (
    day.split("-").reverse().join(".") + (time ? " " + time.slice(0, 5) : "")
  );
}
const instant = new Intl.DateTimeFormat("tr-TR-u-ca-gregory-nu-latn", {
  timeZone: "Europe/Istanbul",
  year: "numeric",
  month: "2-digit",
  day: "2-digit",
  hour: "2-digit",
  minute: "2-digit",
  hourCycle: "h23",
});
export function date(value?: string | null, time = false) {
  if (!value || !validDay(value.slice(0, 10))) return "—";
  if (/(Z|[+-]\d{2}:\d{2})$/.test(value)) {
    const stamp = Date.parse(value);
    if (!Number.isFinite(stamp)) return "—";
    const parts = Object.fromEntries(
      instant.formatToParts(stamp).map((p) => [p.type, p.value]),
    );
    return (
      parts.day +
      "." +
      parts.month +
      "." +
      parts.year +
      (time ? " " + parts.hour + ":" + parts.minute : "")
    );
  }
  if (
    value.length > 10 &&
    !/^T([01]\d|2[0-3]):[0-5]\d(:[0-5]\d(\.\d{1,7})?)?$/.test(value.slice(10))
  )
    return "—";
  return calendarText(value.slice(0, time ? 16 : 10));
}

export function paymentDate(value:string){
  return date(value,true).replace(/ 00:00$/,"");
}
