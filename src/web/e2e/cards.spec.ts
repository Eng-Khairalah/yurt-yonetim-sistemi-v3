// YYS:browser
import { expect, test, type Page } from "@playwright/test";
import { login } from "./util";

type Bed = {
  state: string;
  studentNumber: string;
  blockCode: string;
  roomNumber: string;
};
type Data = {
  asOf: string;
  charges: { dueDate: string; balance: number; studentNumber: string }[];
  leaves: { status: string; studentNumber: string; endAt: string; expired: boolean }[];
};

const money = new Intl.NumberFormat("tr-TR", {
  style: "currency",
  currency: "TRY",
});

async function readRows(page: Page, count: number) {
  const rows = page.locator("main tbody tr");
  const result: string[][] = [];
  for (let start = 0; start < count; start += 20) {
    if (start > 0)
      await page.getByRole("button", { name: "Sonraki sayfa" }).click();
    const end = Math.min(start + 20, count);
    if (count > 20)
      await expect(page.locator(".directory-pages, .op-pages")).toContainText(
        `${start + 1}–${end} / ${count}`,
      );
    await expect(rows).toHaveCount(end - start);
    const batch = await rows.evaluateAll((records) =>
      records.map((tr) =>
        Array.from(tr.querySelectorAll("td"), (td) =>
          (td.querySelector(".op-person .muted") ?? td).textContent!.trim(),
        ),
      ),
    );
    result.push(...batch);
  }
  if (!count) await expect(rows).toHaveCount(0);
  return result;
}

test("UI06 • Dört göstergeyi süzülmüş listelerin tüm sayfalarıyla karşılaştır", async ({
  page,
}) => {
  await login(page);
  // Beklenen değerler özet uç noktasından bağımsız, tekil kayıtlardan hesaplanır.
  const beds: Bed[] = await (await page.request.get("/api/beds")).json();
  const data: Data = await (await page.request.get("/api/data")).json();
  const resident = beds.filter((b) => b.state === "Dolu");
  const free = beds.filter((b) => b.state === "Boş");
  const byRoom = new Map<string, number>();
  for (const bed of free) {
    const room = [bed.blockCode, bed.roomNumber]
      .map((code) => code.replace(/[\\/]/g, "\\$&"))
      .join(" / ");
    byRoom.set(room, (byRoom.get(room) ?? 0) + 1);
  }
  const overdue = data.charges.filter(
    (r) => r.balance > 0 && r.dueDate.slice(0, 10) < data.asOf.slice(0, 10),
  );
  const total = overdue.reduce((s, r) => s + Math.round(r.balance * 100), 0);
  const pending = data.leaves.filter((r) => r.status === "Bekliyor");

  async function openCard(label: string, value: string | number, path: string) {
    const card = page.locator("a.metric").filter({ hasText: label });
    await expect(card.locator("strong")).toHaveText(String(value));
    await card.click();
    await expect(page).toHaveURL(path);
  }
  const status = page.locator(".directory-meta [role=status]");
  await openCard("Yurtta kalan", resident.length, "/ogrenciler?filter=active");
  await expect(page.getByLabel("Konaklama durumu")).toHaveValue("active");
  await expect(status).toHaveText(resident.length + " öğrenci");
  const students = await readRows(page, resident.length);
  expect(students.map((r) => [r[1], r[2]]).sort()).toEqual(
    resident.map((b) => [b.studentNumber, "Konaklıyor"]).sort(),
  );
  await page.goBack();

  await openCard("Boş yatak", free.length, "/odalar?filter=available");
  await expect(page.getByLabel("Oda durumu")).toHaveValue("available");
  await expect(status).toHaveText(
    `${byRoom.size} oda · ${free.length} boş yatak`,
  );
  const rooms = await readRows(page, byRoom.size);
  expect(rooms.map((r) => [r[0], Number(r[4])]).sort()).toEqual(
    [...byRoom.entries()].sort(),
  );
  await page.goBack();

  const sum = money.format(total / 100);
  await expect(
    page.locator("a.metric").filter({ hasText: "Vadesi geçen tutar" }),
  ).toContainText(overdue.length + " açık tahakkuk");
  await openCard("Vadesi geçen tutar", sum, "/odemeler?filter=overdue");
  await expect(page.getByLabel("Kayıt filtresi")).toHaveValue("overdue");
  await expect(page.locator(".op-count")).toContainText("Kalan " + sum);
  await expect(page.locator(".op-count span")).toHaveText(
    overdue.length + " kayıt",
  );
  const charges = await readRows(page, overdue.length);
  expect(charges.map((r) => [r[0], r[6], r[7]]).sort()).toEqual(
    overdue
      .map((r) => [r.studentNumber, money.format(r.balance), "Gecikmiş"])
      .sort(),
  );
  await page.goBack();

  await openCard("Bekleyen izinler", pending.length, "/izinler?filter=pending");
  await expect(page.getByLabel("Kayıt filtresi")).toHaveValue("pending");
  await expect(page.locator(".op-count span")).toHaveText(
    pending.length + " kayıt",
  );
  const leaves = await readRows(page, pending.length);
  expect(leaves.map((r) => [r[0], r[4]]).sort()).toEqual(
    pending.map((r) => {
      const expired = Date.parse(r.endAt) <= Date.parse(data.asOf);
      expect(r.expired).toBe(expired);
      return [r.studentNumber, expired ? "BekliyorSüresi doldu" : "Bekliyor"];
    }).sort(),
  );
  console.log("UI06", {
    kalan: resident.length,
    boş: free.length,
    gecikmiş: sum,
    bekleyen: pending.length,
  });
});

test("UI03 • Odadan öğrenciye geçiş ve oda listesine geri dönüş", async ({
  page,
}) => {
  await page.setViewportSize({ width: 1366, height: 650 });
  await login(page);
  await page.getByRole("link", { name: "Boş yatak" }).click();
  const filter = page.getByLabel("Oda durumu");
  const sort = page.getByLabel("Sıralama ölçütü");
  const size = page.getByLabel("Sayfa boyutu");
  await filter.selectOption("occupied");
  await sort.selectOption("occupied");
  await size.selectOption("10");
  await page.getByRole("button", { name: "Sonraki sayfa" }).click();
  const pages = page.locator(".directory-pages");
  await expect(pages).toContainText("11–20");
  const room = page.locator("tbody .directory-name").last();
  await room.scrollIntoViewIfNeeded();
  const before = await page.evaluate(() => scrollY);
  expect(before).toBeGreaterThan(0);
  const roomUrl = await room.getAttribute("href");
  const roomLabel = (await room.innerText()) + " odası";
  await room.click();
  const title = page.getByRole("heading", { name: roomLabel });
  await expect(title).toBeVisible();
  const bed = page
    .locator(".directory-beds li")
    .filter({ has: page.locator(".directory-name") })
    .first();
  const label = await bed.locator(".directory-bed-label strong").innerText();
  const student = bed.locator(".directory-name");
  const number = await student.locator("small").innerText();
  await student.click();
  await expect(page.locator("main")).toContainText("Öğrenci no · " + number);
  await expect(page.locator(".directory-overview a")).toHaveText(label);
  await page.getByRole("button", { name: roomLabel }).click();
  await expect(title).toBeVisible();
  await expect(student.locator("small")).toHaveText(number);
  await page.getByRole("main").getByRole("button", { name: "Odalar ve Yataklar" }).click();
  await expect(filter).toHaveValue("occupied");
  await expect(sort).toHaveValue("occupied");
  await expect(size).toHaveValue("10");
  await expect(pages).toContainText("11–20");
  await expect(room).toHaveAttribute("href", roomUrl!);
  await expect.poll(() => page.evaluate(() => scrollY)).toBeCloseTo(before, 0);
});
