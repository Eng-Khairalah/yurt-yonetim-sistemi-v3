import { describe, expect, it } from "vitest";
import { locationSearch, roomLabel } from "../src/location";

describe("M03 • Bina, oda ve yatak kodları", () => {
  it("kısa kodda iki sonucu da gösterir, açık adresi tam eşleştirir", () => {
    const first = ["A", "101", "02"] as const;
    const other = ["A1", "01", "02"] as const;
    for (const term of ["A101", "a101-02", "A١٠١-۰۲"]) {
      expect(locationSearch(term).matches(...first)).toBe(true);
      expect(locationSearch(term).matches(...other)).toBe(true);
    }
    for (const term of ["A / 101", "a/101/02", "A /١٠١/ ۰۲"]) {
      expect(locationSearch(term).matches(...first)).toBe(true);
      expect(locationSearch(term).matches(...other)).toBe(false);
    }
    for (const term of ["A1 / 01", "a1/01/02"]) {
      expect(locationSearch(term).matches(...other)).toBe(true);
      expect(locationSearch(term).matches(...first)).toBe(false);
    }
    expect(locationSearch("F124").matches("F", "124", "01")).toBe(true);
    expect(locationSearch("A/101/2").matches(...first)).toBe(false);
    expect(locationSearch("A/101/02/X").matches(...first)).toBe(false);
  });

  it("bileşen içindeki ayraçları ve ters eğik çizgileri korur", () => {
    const room = roomLabel("A / B", "C\\1");
    expect(room).toBe("A \\/ B / C\\\\1");
    const search = locationSearch(room + " / 0\\/2");
    expect(search.matches("A / B", "C\\1", "0/2")).toBe(true);
    expect(search.matches("A", "B / C\\1", "0/2")).toBe(false);
    expect(locationSearch("İ/ı/02").matches("i", "I", "02")).toBe(true);
  });
});
