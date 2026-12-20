// @vitest-environment jsdom
import { afterEach, describe, expect, it, vi } from "vitest";
import { cleanup, fireEvent, render, screen } from "@testing-library/react";
import {
  allowed, Avatar, date, digits, Empty, Failure, initials, Loading, money,
  Status, Title, type Action,
} from "../src/shared";

afterEach(cleanup);

describe("UI02 · Türkçe gösterim", () => {
  it("Arap ve Doğu Arap rakamlarını Latin rakamlarına çevirir", () => {
    expect(digits("٠١٢٣٤٥٦٧٨٩")).toBe("0123456789");
    expect(digits("۰۱۲۳۴۵۶۷۸۹")).toBe("0123456789");
    expect(digits("A١٠١-۰۲")).toBe("A101-02");
    expect(digits("٣٠٠٫۲۵")).toBe("300,25");
    expect(digits("3.75")).toBe("3.75");
  });

  it("sıfırı ve kuruşları kaybetmeden Türk lirası biçimini kullanır", () => {
    expect(money(0)).toContain("0,00");
    expect(money(1234.5)).toContain("1.234,50");
    expect(money(1234.5)).toContain("₺");
    expect(money(1234.5)).not.toMatch(/[٠-٩۰-۹]/);
  });

  it("gün, ay ve yılı yerel saate göre gösterir, eksik tarihi ayırt eder", () => {
    expect(date("2026-10-15")).toBe("15.10.2026");
    expect(date("2026-10-15T14:05:00", true)).toContain("14:05");
    expect(date(null)).toBe("—");
    expect(date("geçersiz")).toBe("—");
  });

  it("Türkçe baş harfleri ve bileşik adları görüntüler", () => {
    expect(initials("  ışık  şen ")).toBe("IŞ");
    render(<Avatar name="ipek çağla yılmaz" />);
    expect(screen.getByText("İÇ").getAttribute("aria-hidden")).toBe("true");
  });
});

describe("UI01 ve UI05 · Ortak bileşenler", () => {
  it("başlığı, açıklamayı ve tek tıklamayla çalışan işlemi sunar", () => {
    const open = vi.fn();
    render(
      <Title title="Öğrenciler" subtitle="İ ı Ş ş Ğ ğ Ç ç Ö ö Ü ü ₺">
        <button onClick={open}>Yeni öğrenci</button>
      </Title>,
    );
    expect(screen.getByRole("heading", { level: 1 }).textContent).toBe("Öğrenciler");
    expect(screen.getByText("İ ı Ş ş Ğ ğ Ç ç Ö ö Ü ü ₺")).toBeTruthy();
    expect(open).not.toHaveBeenCalled();
    fireEvent.click(screen.getByRole("button", { name: "Yeni öğrenci" }));
    expect(open).toHaveBeenCalledTimes(1);
  });

  it("yükleme, boş liste ve hata durumlarını ayırır", () => {
    const retry = vi.fn();
    const view = render(<Loading />);
    expect(screen.getByRole("status").textContent).toContain("Yükleniyor");
    view.rerender(<Empty text="Eşleşme yok." />);
    expect(screen.queryByRole("status")).toBeNull();
    expect(screen.getByText("Eşleşme yok.")).toBeTruthy();
    view.rerender(<Failure error="Bağlantı kesildi." retry={retry} />);
    expect(screen.queryByText("Eşleşme yok.")).toBeNull();
    expect(screen.getByRole("alert").textContent).toContain("Bağlantı kesildi.");
    fireEvent.click(screen.getByRole("button", { name: "Tekrar dene" }));
    expect(retry).toHaveBeenCalledTimes(1);
  });

  it("yatak durumlarını farklı renklerle ve yazıyla gösterir", () => {
    render(<><Status value="Boş" /><Status value="Dolu" /><Status value="Bakımda" /></>);
    const styles = ["Boş", "Dolu", "Bakımda"].map(label => screen.getByText(label).className);
    expect(new Set(styles).size).toBe(3);
  });
});

describe("UI04 · İşlemlerde rol sınırları", () => {
  const roles: Record<Action, string> = {
    students: "Operasyon", blocks: "Operasyon", rooms: "Operasyon", beds: "Operasyon",
    "check-in": "Operasyon", transfer: "Operasyon", "check-out": "Operasyon",
    leaves: "Operasyon", decide: "Operasyon", "delete-draft": "Operasyon", gate: "Operasyon",
    charges: "Muhasebe", payments: "Muhasebe", reverse: "Muhasebe",
    staff: "Yönetici", duties: "Yönetici", assignments: "Yönetici",
  };
  it.each(Object.keys(roles) as Action[])("%s işlemini yalnızca yetkili rollere açar", action => {
    for (const role of ["Yönetici", "Operasyon", "Muhasebe", "Tanımsız"]) {
      expect(allowed(role, action)).toBe(role === "Yönetici" || role === roles[action]);
    }
  });
});
