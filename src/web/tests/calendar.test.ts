import { expect, it } from "vitest";
import {
  date,
  parseCalendar,
  calendarText,
  validDay,
  longDay,
} from "../src/calendar";
it("Hafta pazartesi başlar", () => {
  expect(longDay("2024-01-01")).toBe("1 Ocak 2024 Pazartesi");
  expect(longDay("2024-03-03")).toBe("3 Mart 2024 Pazar");
});
it("Yüzyıl, artık gün ve hatalı günleri ayırt eder", () => {
  expect(validDay("1900-02-29")).toBe(false);
  expect(validDay("2000-02-29")).toBe(true);
  for (const d of ["2026-04-31", "2027-02-29", "2027-00-01", "0000-01-01"])
    expect(date(d)).toBe("—");
});
it("Türkçe ve ISO girişlerini, Arap ve Fars rakamlarını işler", () => {
  expect(parseCalendar("٢۹.۰٢.٢٠٢٤ ۲۳:۰۱", "time")).toBe("2024-02-29T23:01");
  expect(parseCalendar("2026-10-12T24:00", "time")).toBe("");
  expect(parseCalendar("31.04.2026", "day")).toBe("");
  expect(parseCalendar("09.2026", "month")).toBe("2026-09");
  expect(parseCalendar("2026-13", "month")).toBe("");
  expect(calendarText("2026-09")).toBe("09.2026");
});
it("Duvar saatini kaydırmaz, gerçek anları İstanbul saatine çevirir", () => {
  expect(date("2026-03-08T02:30:00", true)).toBe("08.03.2026 02:30");
  expect(date("2026-12-31T21:15:00Z", true)).toBe("01.01.2027 00:15");
  expect(date("2026-12-31T23:15:00+03:00", true)).toBe("31.12.2026 23:15");
});
