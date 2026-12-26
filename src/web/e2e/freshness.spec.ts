// YYS:regression
import { expect, test as base, type Page } from "@playwright/test";
import { login } from "./util";

// Her sınamada iki ayrı tarayıcı bağlamı ve iki bağımsız oturum açılır.
// Yalnız geniş test kümesinde çalışır. Bekletilen yanıtlar gerçek sunucudan gelir.
const test = base.extend<{ writer: Page }>({
  writer: async ({ browser, page, baseURL }, use) => {
    const other = await browser.newContext({ baseURL, locale: "tr-TR" });
    try {
      const writer = await other.newPage();
      await Promise.all([login(page), login(writer)]);
      await use(writer);
    } finally {
      await other.close();
    }
  },
});

type Bed = {
  bedId: number;
  roomId: number;
  blockCode: string;
  roomNumber: string;
  bedCode: string;
  label: string;
  studentId: number | null;
  studentNumber: string | null;
  state: string;
};

const lira = new Intl.NumberFormat("tr-TR-u-ca-gregory-nu-latn", {
  style: "currency",
  currency: "TRY",
});
const metric = (page: Page, title: string) =>
  page.locator("a.metric").filter({ hasText: title }).locator("strong");
const lookup = (page: Page) =>
  page.getByRole("searchbox", { name: "Öğrenci adı veya numarası" });

async function read<T>(page: Page, path: string): Promise<T> {
  const response = await page.request.get("/api/" + path);
  expect(response.status(), path).toBe(200);
  return response.json();
}

async function resident(page: Page, number: string) {
  const bed = (await read<Bed[]>(page, "beds")).find(
    (item) => item.studentNumber === number,
  );
  expect(bed?.studentId).toBeGreaterThan(0);
  return bed!;
}

async function send(page: Page, path: string) {
  const form = page.getByRole("dialog");
  const reply = page.waitForResponse(
    (r) =>
      new URL(r.url()).pathname === "/api/" + path &&
      r.request().method() === "POST",
  );
  await form.locator("button[type=submit]").click();
  const result = await reply;
  expect(result.status(), path).toBe(200);
  expect((await result.json()).id).toBeGreaterThan(0);
}

// Arka plandaki bağlamı Playwright'ın otomatik odak davranışına bırakma.
async function returnToTab(
  page: Page,
  event: "focus" | "visibilitychange" = "focus",
) {
  await page.evaluate((name) => {
    if (name === "focus") window.dispatchEvent(new Event(name));
    else document.dispatchEvent(new Event(name));
  }, event);
}

test("H04 • Devirde oda özeti, yatak kartı ve profil aynı kişiyi gösterir", async ({
  page,
  writer,
}) => {
  const from = await resident(writer, "2168");
  const to = (await read<Bed[]>(writer, "beds")).find(
    (bed) =>
      bed.blockCode === "E" && bed.roomNumber === "119" && bed.bedCode === "02",
  )!;
  expect(to.state).toBe("Boş");
  await page.goto("/odalar/" + to.roomId);
  const card = page.locator(".directory-beds li").filter({ hasText: to.label });
  await expect(card).toContainText("Boş");
  await expect(page.locator("main")).toContainText("0 dolu · 4 boş");
  await writer.goto("/ogrenciler/" + from.studentId);
  await writer
    .getByRole("button", { name: "Oda değiştir", exact: true })
    .click();
  const form = writer.getByRole("dialog");
  await form.getByLabel("Yatak ara").fill(to.label);
  await form
    .getByRole("button", { name: to.label + " · Boş", exact: true })
    .click();
  await send(writer, "transfer");
  await expect(writer.locator(".directory-overview a")).toHaveText(to.label);

  await returnToTab(page);
  await expect(card).toContainText("Dolu");
  await expect(card).toContainText("2168");
  await expect(page.locator("main")).toContainText("1 dolu · 3 boş");
  await expect(page.locator(".directory-beds .directory-name")).toHaveCount(1);
  const updated = await read<Bed[]>(page, "beds");
  expect(updated.find((b) => b.bedId === from.bedId)).toMatchObject({
    state: "Boş",
    studentId: null,
  });
  expect(updated.find((b) => b.bedId === to.bedId)).toMatchObject({
    state: "Dolu",
    studentId: from.studentId,
  });
  await card.getByRole("link").click();
  await expect(page.locator(".directory-overview a")).toHaveText(to.label);
  await page.goBack();
  await expect(card).toContainText("2168");
});

test("H04 • Geç gelen ödeme öncesi yanıt yeni toplamı geri alamaz", async ({
  page,
  writer,
}) => {
  const student = await resident(writer, "2171");
  await writer.goto("/ogrenciler/" + student.studentId);
  await writer
    .getByRole("region", { name: "Ücretler", exact: true })
    .getByRole("button", { name: "Ödeme al", exact: true })
    .click();
  await writer.getByRole("dialog").getByLabel("Tutar (₺)").fill("37,50");
  const before = await read<{ overdue: number }>(page, "dashboard");
  const total = metric(page, "Vadesi geçen tutar");
  await expect(total).toHaveText(lira.format(before.overdue));
  let firstHeld = false;
  let release!: () => void;
  const gate = new Promise<void>((resolve) => {
    release = resolve;
  });
  await page.route(
    "**/api/dashboard",
    async (route) => {
      const original = await route.fetch();
      expect((await original.json()).overdue).toBe(before.overdue);
      firstHeld = true;
      await gate;
      await route.fulfill({ response: original });
    },
    { times: 1 },
  );

  const expected = before.overdue - 37.5;
  try {
    await returnToTab(page);
    await expect.poll(() => firstHeld).toBe(true);
    await send(writer, "payments");
    await expect(writer.locator(".directory-overview")).toContainText(
      lira.format(962.5),
    );
    const committed = await read<{ overdue: number }>(writer, "dashboard");
    expect(committed.overdue).toBe(expected);
    await returnToTab(page, "visibilitychange");
    await expect(total).toHaveText(lira.format(expected));
  } finally {
    release();
    await page.unrouteAll({ behavior: "wait" });
  }
  // İlk istek iptal edilmiş veya geç ulaşmış olabilir. Yeni ekran her iki durumda da sabit kalır.
  await page.evaluate(
    () =>
      new Promise<void>((done) =>
        requestAnimationFrame(() => requestAnimationFrame(() => done())),
      ),
  );
  await expect(total).toHaveText(lira.format(expected));
  await total.click();
  await lookup(page).fill("2171");
  const row = page.locator("tbody tr").filter({ hasText: "2171" });
  await expect(row).toHaveCount(1);
  await expect(row).toContainText(lira.format(962.5));
});

test("H04 • Bekleyen izin kararı odak dönüşünde yenilenir ve arama korunur", async ({
  page,
  writer,
}) => {
  const student = await resident(writer, "2183");
  const before = await read<{ pendingLeaves: number }>(page, "dashboard");
  for (const session of [page, writer]) {
    await session.goto("/izinler");
    await lookup(session).fill("2183");
    await expect(session.locator("tbody tr")).toHaveCount(1);
    await expect(session.locator("tbody tr")).toContainText("Bekliyor");
  }
  await writer.getByRole("button", { name: "Reddet", exact: true }).click();
  await writer.getByLabel("Ret gerekçesi").fill("Tarih uygun değil");
  await send(writer, "decide");
  await expect(writer.locator("tbody tr")).toContainText("Reddedildi");
  await returnToTab(page);
  await expect(lookup(page)).toHaveValue("2183");
  await expect(page.locator("tbody tr")).toContainText("Reddedildi");
  await expect(page.getByRole("button", { name: "Onayla" })).toHaveCount(0);
  const history = await read<{ leaves: { status: string }[] }>(
    page,
    "students/" + student.studentId,
  );
  expect(history.leaves).toEqual([
    expect.objectContaining({ status: "Reddedildi" }),
  ]);
  await page
    .getByRole("link", { name: "Genel Bakış", exact: true })
    .first()
    .click();
  await expect(metric(page, "Bekleyen izinler")).toHaveText(
    String(before.pendingLeaves - 1),
  );
});

test("H04 • Çevrimdışı taslak korunur ve dönüşte aynı öğrenci için güncel yatak alınır", async ({
  page,
  writer,
}) => {
  const student = await resident(writer, "2190");
  const target = (await read<Bed[]>(writer, "beds")).find(
    (bed) =>
      bed.blockCode === "F" && bed.roomNumber === "119" && bed.bedCode === "01",
  )!;
  expect(target.state).toBe("Boş");
  const profile = "/ogrenciler/" + student.studentId;
  await page.goto(profile);
  await page.getByRole("button", { name: "İzin talebi oluştur" }).click();
  const dialog = page.getByRole("dialog");
  const day = new Intl.DateTimeFormat("sv-SE", {
    timeZone: "Europe/Istanbul",
  }).format(Date.now() + 7 * 86400000);
  const start = dialog.getByLabel("Başlangıç",{exact:true});
  const end = dialog.getByLabel("Bitiş",{exact:true});
  const reason = dialog.getByLabel("İzin gerekçesi");
  const submit = dialog.getByRole("button", { name: "Taslak Olarak Kaydet" });
  const sendForApproval = dialog.getByRole("button", { name: "Onaya Gönder" });
  await start.fill(day + "T09:00");
  await end.fill(day + "T17:30");
  await reason.fill("Kütüphane çalışması");
  await expect(submit).toBeEnabled();
  await expect(sendForApproval).toBeEnabled();
  await expect(dialog.locator(".wf-person")).toContainText(student.label);
  await page.context().setOffline(true);
  try {
    await returnToTab(page);
    await expect(page.locator("body")).toContainText(
      /güncel olmayabilir|çevrimdışı|bağlantı kesildi/i,
    );
    await expect(submit).toBeDisabled();
    await expect(sendForApproval).toBeDisabled();
    await writer.goto(profile);
    await writer
      .getByRole("button", { name: "Oda değiştir", exact: true })
      .click();
    const transfer = writer.getByRole("dialog");
    await transfer.getByLabel("Yatak ara").fill(target.label);
    await transfer
      .getByRole("button", { name: target.label + " · Boş" })
      .click();
    await send(writer, "transfer");
    await expect(writer.locator(".directory-overview a")).toHaveText(
      target.label,
    );
  } finally {
    await page.context().setOffline(false);
  }

  await returnToTab(page);
  await expect(dialog.locator(".wf-person")).toContainText(target.label);
  await expect(dialog.locator(".wf-person")).toContainText("2190");
  const local=day.split("-").reverse().join(".");
  await expect(start).toHaveValue(local + " 09:00");
  await expect(end).toHaveValue(local + " 17:30");
  await expect(reason).toHaveValue("Kütüphane çalışması");
  await expect(submit).toBeEnabled();
  await expect(sendForApproval).toBeEnabled();
  await expect(page.locator("body")).not.toContainText(
    /güncel olmayabilir|çevrimdışı|bağlantı kesildi/i,
  );
});

test("H04 • Aynı anda gelen odak ve görünürlük olayları tek yenileme başlatır", async ({
  page,
}) => {
  await login(page);
  await expect(page.locator("main")).toHaveAttribute("aria-busy", "false");
  let requests = 0;
  page.on("request", (req) => {
    if (new URL(req.url()).pathname === "/api/dashboard") requests++;
  });
  const refreshed = page.waitForResponse("**/api/dashboard");
  await page.evaluate(() => {
    window.dispatchEvent(new Event("focus"));
    document.dispatchEvent(new Event("visibilitychange"));
    window.dispatchEvent(new Event("focus"));
  });
  expect((await refreshed).status()).toBe(200);
  await expect(page.locator("main")).toHaveAttribute("aria-busy", "false");
  expect(requests).toBe(1);
});

test("H04 • Açık ödeme formunda bakiye değişince tutar yeniden girilir", async ({
  page,
  writer,
}) => {
  const student = await resident(writer, "2201");
  async function payment(session: Page, amount: string) {
    await session.goto("/ogrenciler/" + student.studentId);
    await session
      .getByRole("region", { name: "Ücretler", exact: true })
      .getByRole("button", { name: "Ödeme al", exact: true })
      .click();
    const form = session.getByRole("dialog");
    await form.getByLabel("Tutar (₺)").fill(amount);
    await expect(form.locator("button[type=submit]")).toBeEnabled();
    return form;
  }
  const dialog = await payment(page, "30");
  await payment(writer, "200");
  await send(writer, "payments");
  await expect(writer.locator(".directory-overview")).toContainText(
    lira.format(800),
  );
  await returnToTab(page);
  await expect(dialog).toContainText(lira.format(800));
  await expect(dialog.getByLabel("Tutar (₺)")).toHaveValue("30");
  await expect(dialog.locator("button[type=submit]")).toBeDisabled();
  await dialog.getByRole("button", { name: "Tutarı temizle" }).click();
  await expect(dialog.getByLabel("Tutar (₺)")).toHaveValue("");
  await dialog.getByLabel("Tutar (₺)").fill("25");
  await expect(dialog.locator("button[type=submit]")).toBeEnabled();
  const current = await read<{ student: { balance: number } }>(
    page,
    "students/" + student.studentId,
  );
  expect(current.student.balance).toBe(800);
});
