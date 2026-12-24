// YYS:regression
import { expect, test, type Page } from "@playwright/test";
import { login } from "./util";

// M11 • Bu sınama yalnızca kullanıcıya gösterilen alanları ve sayfaları okur.
// Sunucudaki veya tarayıcıdaki arama uygulamasına bağlı değildir.
const search = (page: Page) =>
  page.getByRole("searchbox", { name: "Öğrenci adı veya numarası" });
const filter = (page: Page) =>
  page.getByRole("combobox", { name: "Kayıt filtresi" });
const rows = (page: Page) => page.locator("main tbody tr");

async function noMatch(page: Page, term: string) {
  await search(page).fill(term);
  await expect(page.getByText("Filtrelerle eşleşen kayıt yok.")).toBeVisible();
  await expect(rows(page)).toHaveCount(0);
  await expect(page.getByText("0 kayıt", { exact: true })).toBeVisible();
}

test("M11 • Tahakkukta kategori elenir, ad ve numara filtreyle birlikte çalışır", async ({
  page,
}) => {
  await login(page);
  await page.goto("/odemeler");
  await search(page).fill("  ÇAĞRI ÖZTÜRK  ");
  await expect(rows(page)).toHaveCount(1);
  await expect(rows(page)).toContainText("1043");
  await expect(rows(page)).toContainText("Yurt");
  const initial = await rows(page).innerText();
  const amounts = [...initial.matchAll(/₺\s*([\d.]+),(\d{2})/g)]
    .map(([, lira, kurus]) => Number(lira.replaceAll(".", "")) * 100 + Number(kurus));
  expect(amounts).toHaveLength(3);
  const [total, paid, balance] = amounts;
  expect(total).toBe(100000);
  expect(paid).toBeGreaterThan(0);
  expect(balance).toBeGreaterThan(0);
  expect(paid + balance).toBe(total);
  await noMatch(page, "Yurt");
  await noMatch(page, "2026-09-01");

  await search(page).fill("١٠٤٣");
  await expect(rows(page)).toHaveCount(1);
  await expect(rows(page)).toContainText("Çağrı Öztürk");
  await filter(page).selectOption({ label: "Kısmi ödenenler" });
  await expect(rows(page)).toHaveCount(1);
  await expect(rows(page)).toHaveText(initial, {useInnerText:true});
  await filter(page).selectOption({ label: "Ödenenler" });
  await expect(page.getByText("Filtrelerle eşleşen kayıt yok.")).toBeVisible();
  await expect(rows(page)).toHaveCount(0);
  await filter(page).selectOption({ label: "Tüm kayıtlar" });
  await expect(rows(page)).toHaveCount(1);
  await expect(rows(page)).toContainText("1043");
  expect(decodeURIComponent(page.url())).not.toMatch(/1043|١٠٤٣|ÖZTÜRK/);
});

test("M11 • Türkçe adla eşleşen 24 tahakkuk eksiksiz sayfalanır", async ({
  page,
}) => {
  await login(page);
  await page.goto("/odemeler");
  await search(page).fill("gÖKÇE");
  // Geniş kümede 2001 + 20n numaralı 12 öğrenciye iki dönem borç yazılmıştır.
  const numbers = Array.from({ length: 12 }, (_, i) => String(2001 + i * 20));
  const expected = numbers.flatMap((n) => [n, n]).sort();
  const seen: string[] = [];
  for (const count of [20, 4]) {
    await expect(page.getByText("24 kayıt", { exact: true })).toBeVisible();
    await expect(rows(page)).toHaveCount(count);
    for (const cell of await rows(page).locator("td:first-child").allInnerTexts()) {
      expect(cell).toContain("Gökçe");
      seen.push(cell.match(/\d{4}$/)?.[0] ?? "");
    }
    if (count === 20)
      await page.getByRole("button", { name: "Sonraki sayfa" }).click();
  }
  expect(seen.sort()).toEqual(expected);
  await filter(page).selectOption({ label: "Borcu olanlar" });
  await expect(page.getByText("8 kayıt", { exact: true })).toBeVisible();
  await expect(rows(page)).toHaveCount(8);
  await expect(page.getByRole("button", { name: "Sonraki sayfa" })).toHaveCount(0);
  await search(page).fill("İPEK ŞAHİN");
  await expect(rows(page)).toHaveCount(1);
  await expect(rows(page)).toContainText("1042");
});

test("M11 • Makbuz, izin ve geçiş listelerinde açıklama sütunları arama dışıdır", async ({
  page,
}) => {
  await login(page);
  await page.goto("/odemeler");
  await page.locator("main").getByText("Ödemeler", { exact: true }).click();
  await search(page).fill("1043");
  // Öğrenci ödeme senaryosu ek makbuz oluşturabilir.
  await expect(rows(page).nth(1)).toContainText("1043");
  for (const row of await rows(page).all()) await expect(row).toContainText("1043");
  await expect(rows(page).filter({hasText:"Mükerrer makbuz"})).toHaveCount(1);
  await filter(page).selectOption({ label: "İptal edilenler" });
  await expect(rows(page)).toHaveCount(1);
  await expect(rows(page)).toContainText("Mükerrer makbuz");
  await noMatch(page, "Mükerrer");
  await search(page).fill("çağrı öztürk");
  await expect(rows(page)).toHaveCount(1);
  await expect(rows(page)).toContainText("1043");

  await page.goto("/izinler");
  await search(page).fill("1043");
  await expect(rows(page).getByRole("cell",{name:"Gezi",exact:true})).toHaveCount(1);
  await noMatch(page, "Gezi");
  await page.goto("/giris-cikis");
  await search(page).fill("İPEK ŞAHİN");
  await expect(rows(page).filter({ hasText: "1042" }).first()).toContainText(
    "Çıkış",
  );
  await noMatch(page, "Çıkış");
});
