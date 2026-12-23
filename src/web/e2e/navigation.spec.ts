// YYS:browser
import { test, expect, type Page } from "@playwright/test";
import { login } from "./util";

const quick = (page: Page) =>
  page.getByRole("button", { name: "Hızlı İşlemler", exact: true });
const search = (page: Page) =>
  page.getByRole("button", { name: "Ara", exact: true });
const menu = (page: Page) =>
  page.getByRole("button", { name: "Menü", exact: true });
const top = (page: Page) => page.locator("header.top");
const profile = (page: Page) =>
  page.getByRole("heading", { name: "Çağrı Öztürk", level: 1 });

async function inspectBar(page: Page) {
  await expect(top(page)).toBeVisible();
  await expect(top(page)).toHaveCSS("position", "sticky");
  await expect
    .poll(() =>
      top(page).evaluate((el) => Math.abs(el.getBoundingClientRect().top)),
    )
    .toBeLessThan(1);
  await expect
    .poll(() =>
      page.evaluate(() => document.documentElement.scrollWidth - innerWidth),
    )
    .toBeLessThanOrEqual(1);
  const problems = await top(page).evaluate((header) => {
    const visible = Array.from(
      header.querySelectorAll<HTMLElement>(".bar a, .bar button"),
    ).filter(
      (el) => el.getClientRects().length && !el.closest("dialog,.dropdown"),
    );
    const errors: string[] = [];
    for (const el of visible) {
      const b = el.getBoundingClientRect();
      const x = b.left + b.width / 2;
      const y = b.top + b.height / 2;
      if (
        b.left < 0 ||
        b.right > innerWidth ||
        !el.contains(document.elementFromPoint(x, y))
      )
        errors.push(el.className);
      if (el.matches("button") && (b.width < 43.9 || b.height < 43.9))
        errors.push("Boyut " + el.className);
      if (
        visible.some((other) => {
          const r = other.getBoundingClientRect();
          return (
            other !== el &&
            Math.min(r.right, b.right) > Math.max(r.left, b.left) + 1 &&
            Math.min(r.bottom, b.bottom) > Math.max(r.top, b.top) + 1
          );
        })
      )
        errors.push("Çakışma " + el.className);
    }
    return errors;
  });
  expect(problems).toEqual([]);
}

async function go(page: Page, label: string) {
  const link = top(page).getByRole("link", { name: label, exact: true });
  if (await menu(page).isVisible()) await menu(page).click();
  await link.click();
  await expect(page.getByRole("dialog")).toHaveCount(0);
}

for (const locale of ["tr-TR", "ar-YE", "en-US"]) {
  test.describe(locale, () => {
    test.use({ locale });
    test("UI02 · dört genişlikte Türkçe arama, tutar, tarih ve kaydırma", async ({
      page,
    }) => {
      test.setTimeout(60000);
      await login(page, "admin");
      await go(page, "Öğrenciler");
      const query = page.getByRole("searchbox", { name: "Öğrenci ara" });
      for (const width of [360, 768, 1366, 1920]) {
        await page.setViewportSize({ width, height: 720 });
        await inspectBar(page);
        await query.fill("ÇAĞRI ÖZTÜRK");
        const student = page.getByRole("link", {
          name: "Çağrı Öztürk",
          exact: true,
        });
        await expect(student).toBeVisible();
        await query.fill(width === 360 ? "١٠٤٣" : "۱۰۴۳");
        await expect(query).toHaveValue("1043");
        await expect(
          page.locator(".directory-meta [role=status]"),
        ).toContainText("1 öğrenci");
        await student.click();
        await expect(profile(page)).toBeVisible();
        await expect(page.locator("main")).toContainText("15.09.2026");
        await expect(page.locator("main")).toContainText(/₺\s*700,00/);
        await expect(page.locator("main")).not.toContainText(/[٠-٩۰-۹]/);
        await page.keyboard.press("End");
        await expect
          .poll(() => page.evaluate(() => window.scrollY))
          .toBeGreaterThan(0);
        await inspectBar(page);
        await page.goBack();
        await expect(query).toHaveValue("1043");
        expect(page.url()).not.toContain("1043");
      }
    });
  });
}

const routes = [
  ["Öğrenciler", "Öğrenciler"],
  ["Odalar", "Odalar ve Yataklar"],
  ["Ödemeler", "Ücretler ve Ödemeler"],
  ["Yerleştirmeler", "Yerleştirmeler"],
  ["İzinler", "İzinler"],
  ["Giriş Çıkış", "Giriş Çıkış"],
  ["Personel ve Görevler", "Personel ve Görevler"],
  ["Raporlar", "Raporlar"],
  ["Genel Bakış", "Genel Bakış"],
];

for (const width of [360, 1366]) {
  test(`UI03 · ${width} px üst menü, tablo ve tarayıcı geçmişi`, async ({
    page,
  }) => {
    test.setTimeout(90000);
    await page.setViewportSize({ width, height: 390 });
    const failures: string[] = [];
    page.on("pageerror", (err) => failures.push(err.message));
    await login(page, "admin");
    for (const [link, title] of routes) {
      await go(page, link);
      await expect(
        page.getByRole("heading", { name: title, level: 1, exact: true }),
      ).toBeVisible();
      await inspectBar(page);
      const table = page.locator(".table-wrap").first();
      await expect(table.locator("tbody tr").first()).toBeVisible();
      await expect(page.locator("main")).toHaveAttribute("aria-busy","false");
      await page.evaluate(async () => {
        await document.fonts.ready;
        await new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve)));
      });
      await table.evaluate((el) => {
        el.scrollLeft = el.scrollWidth;
        el.scrollTop = el.scrollHeight;
      });
      await page.evaluate(() => window.scrollTo(0, document.body.scrollHeight));
      await expect
        .poll(() => page.evaluate(() => window.scrollY))
        .toBeGreaterThan(0);
      await inspectBar(page);
      const offset = await page.evaluate(() => scrollY);
      // Gerçek ekrandaki sabit düğmeye tıkla. Otomasyonun otomatik kaydırmasını devreye alma.
      const box = (await quick(page).boundingBox())!;
      await page.mouse.click(box.x + box.width / 2, box.y + box.height / 2);
      await expect(
        top(page).getByRole("button", { name: "Yeni öğrenci", exact: true }),
      ).toBeVisible();
      await page.keyboard.press("Escape");
      await expect(quick(page)).toBeFocused();
      expect(await page.evaluate(() => scrollY)).toBe(offset);
      if (width === 360) {
        await menu(page).click();
        await expect(
          page
            .getByRole("dialog")
            .getByRole("link", { name: link, exact: true }),
        ).toHaveAttribute("aria-current", "page");
        await page.keyboard.press("Escape");
        await expect(menu(page)).toBeFocused();
      } else {
        await expect(
          top(page).locator('[aria-current="page"]:visible').first(),
        ).toBeVisible();
      }
    }
    await go(page, "Öğrenciler");
    const input = page.getByRole("searchbox", { name: "Öğrenci ara" });
    await input.fill("20");
    await page.getByLabel("Konaklama durumu").selectOption("active");
    await page.getByLabel("Sıralama ölçütü").selectOption("name");
    await page.getByLabel("Sayfa boyutu").selectOption("10");
    await page.getByRole("button", { name: "Sonraki sayfa" }).click();
    await expect(page.locator(".directory-pages")).toContainText("11–20");
    const target = page.locator("tbody .directory-name").last();
    await target.scrollIntoViewIfNeeded();
    const before = await page.evaluate(() => scrollY);
    expect(before).toBeGreaterThan(0);
    const url = await target.getAttribute("href");
    await target.click();
    await expect(
      page.getByRole("heading", { name: "Yatak geçmişi" }),
    ).toBeVisible();
    await page.goBack();
    await expect(input).toHaveValue("20");
    await expect(page.getByLabel("Konaklama durumu")).toHaveValue("active");
    await expect(page.getByLabel("Sıralama ölçütü")).toHaveValue("name");
    await expect(page.locator(".directory-pages")).toContainText("11–20");
    await expect(target).toHaveAttribute("href", url!);
    await expect
      .poll(() => page.evaluate(() => scrollY))
      .toBeCloseTo(before, 0);
    await page.goForward();
    await expect(
      page.getByRole("heading", { name: "Yatak geçmişi" }),
    ).toBeVisible();
    await page.reload();
    await expect(
      page.getByRole("heading", { name: "Yatak geçmişi" }),
    ).toBeVisible();
    await inspectBar(page);
    expect(failures).toEqual([]);
  });
}

test.describe("Yurt yönetimi",()=>{
  const role="admin";
  test(`UI04 · ${role} arama, klavye ve işlem yetkileri`, async ({ page }) => {
    await login(page, role);
    const writes: string[] = [];
    page.on("request", (req) => {
      const path = new URL(req.url()).pathname;
      if (
        req.method() === "POST" &&
        path.startsWith("/api/") &&
        !path.endsWith("/search")
      )
        writes.push(path);
    });
    await search(page).click();
    const field = page.getByRole("combobox", { name: "Genel arama" });
    await expect(field).toBeFocused();
    await field.fill("A101");
    await expect(
      page.getByRole("option", { name: /A \/ 101.*Oda/ }),
    ).toBeVisible();
    await field.fill("zzzxxyyv123456");
    await expect(page.getByText(/Eşleşme yok/)).toBeVisible();
    await page.keyboard.press("Escape");
    await expect(search(page)).toBeFocused();
    await page.keyboard.press("Control+k");
    await expect(field).toBeFocused();
    await field.fill("Şule");
    await field.fill("1045");
    await field.fill("1043");
    const option = page.getByRole("option", { name: /Çağrı Öztürk.*1043/ });
    await expect(option).toBeVisible();
    await expect(page.getByRole("option", { name: /1045/ })).toHaveCount(0);
    await field.press("ArrowDown");
    await field.press("ArrowUp");
    await expect(option).toHaveAttribute("aria-selected", "true");
    await field.press("Enter");
    await expect(profile(page)).toBeVisible();
    await quick(page).click();
    const options = top(page).locator(".quick button");
    const allowed=["Yeni öğrenci","Yeni bina","Yatak ata","Oda değiştir","Ödeme al","İzin talebi oluştur"];
    await expect(options).toHaveText(allowed);
    await options.filter({hasText:"Yeni bina"}).click();
    const building=page.getByRole("dialog",{name:"Yeni bina",exact:true});
    await expect(building.getByLabel("Bina adı")).toHaveValue("");
    await expect(building.getByLabel("Bina kodu")).toHaveValue("");
    await building.getByText("Vazgeç",{exact:true}).click();
    await quick(page).click();
    await top(page)
      .getByRole("button", {
        name: "Oda değiştir",
        exact: true,
      })
      .click();
    const form = page.getByRole("dialog");
    await expect(form).toContainText("Çağrı Öztürk");
    await expect(form).toContainText("1043");
    await page.keyboard.press("Escape");
    await expect(form).toHaveCount(0);
    expect(writes).toEqual([]);
  });
});

test("UI05 · %200 eşdeğer CSS görünümü, azaltılmış hareket ve klavye", async ({
  page,
}) => {
  await page.emulateMedia({ reducedMotion: "reduce" });
  // 1366 × 768 ekranın %200 yakınlaştırmadaki CSS alanı. Tarayıcı ayarı değiştirilmez.
  await page.setViewportSize({ width: 683, height: 384 });
  await login(page, "admin");
  await inspectBar(page);
  await expect(quick(page)).toHaveCSS("transition-duration", "0s");
  expect(
    await page.evaluate(async () => {
      await document.fonts.ready;
      return (
        document.fonts.check(
          '16px "Inter Variable"',
          "İ ı Ş ş Ğ ğ Ç ç Ö ö Ü ü ₺",
        ) && getComputedStyle(document.body).fontFamily.includes("Inter")
      );
    }),
  ).toBe(true);
  await menu(page).focus();
  await page.keyboard.press("Enter");
  const drawer = page.getByRole("dialog", { name: "Menü" });
  await expect(drawer).toHaveCSS("animation-name", "none");
  await expect(page.locator("body")).toHaveCSS("overflow", "hidden");
  const link = drawer.getByRole("link", { name: "Personel ve Görevler" });
  const steps = await drawer.locator("a:visible, button:visible, input:visible").count();
  for (
    let i = 0;
    i <= steps && !(await link.evaluate((el) => el === document.activeElement));
    i++
  ) {
    await page.keyboard.press("Tab");
  }
  await expect(link).toBeFocused();
  await expect(link).toBeInViewport();
  await page.keyboard.press("Enter");
  await expect(
    page.getByRole("heading", { name: "Personel ve Görevler", level: 1 }),
  ).toBeVisible();
  await expect(drawer).toHaveCount(0);
  await inspectBar(page);
  await page.keyboard.press("Control+k");
  await expect(
    page.getByRole("combobox", { name: "Genel arama" }),
  ).toBeFocused();
  await page.keyboard.press("Escape");
  await expect(page.getByRole("dialog")).toHaveCount(0);
});
