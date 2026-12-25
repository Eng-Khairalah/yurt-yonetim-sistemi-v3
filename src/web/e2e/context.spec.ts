// YYS:regression
import { expect, test, type Locator, type Page } from "@playwright/test";
import { login } from "./util";

type Profile = {
  asOf: string;
  student: {
    id: number;
    number: string;
    stayId: number | null;
    placementId: number | null;
    label: string | null;
    balance: number;
  };
  charges: { chargeId: number; balance: number }[];
};

const dialog = (page: Page) => page.getByRole("dialog");
const submit = (form: Locator) => form.locator('button[type="submit"]:not([value="submitLeave"])');
async function expectSubmissionBlocked(form: Locator) {
  await expect(submit(form), 'Form kaydı kapalı').toBeDisabled();
  await expect(form.locator('button[type="submit"]:enabled')).toHaveCount(0);
}
const search = (form: Locator) =>
  form.getByPlaceholder("Ad, numara veya yatak");

async function open(page: Page, action: string) {
  await login(page);
  if (action === "Ücret ekle") {
    await page.goto("/odemeler");
    await page.getByRole("button", { name: action, exact: true }).click();
  } else {
    await page.getByRole("button", { name: "Hızlı İşlemler" }).click();
    await page.locator(".quick").getByText(action, { exact: true }).click();
  }
  return dialog(page);
}

// Gerçek arama yanıtını yeni sonucun arkasına bırak. İstemci eskisini iptal de edebilir.
async function delaySearch(page: Page, old: string, next: string) {
  const form = dialog(page);
  let ready = false;
  let release!: () => void;
  const held = new Promise<void>((resolve) => (release = resolve));
  await page.route("**/api/students/search", async (route) => {
    if (route.request().postDataJSON().q !== old) return route.continue();
    const response = await route.fetch();
    expect(response.status()).toBe(200);
    ready = true;
    await held;
    await route.fulfill({ response });
  });
  try {
    await search(form).fill(old);
    await expect.poll(() => ready).toBe(true);
    await search(form).fill(next);
    await expect(form.locator(".wf-results small")).toHaveText([next]);
  } finally {
    release();
    await page.unrouteAll({ behavior: "wait" });
  }
}

async function choose(
  page: Page,
  number: string,
  previous?: string,
): Promise<Profile> {
  const form = dialog(page);
  await expectSubmissionBlocked(form);
  if (previous) await delaySearch(page, previous, number);
  else await search(form).fill(number);
  await expect(form.locator(".wf-results small")).toHaveText([number]);
  const url = /\/api\/students\/\d+$/;
  const response = page.waitForResponse(url);
  if (previous) {
    let waiting = false;
    let release!: () => void;
    const held = new Promise<void>((resolve) => (release = resolve));
    await page.route(
      url,
      async (route) => {
        waiting = true;
        await held;
        await route.continue();
      },
      { times: 1 },
    );
    try {
      await search(form).press("Enter");
      await expect.poll(() => waiting).toBe(true);
      await expectSubmissionBlocked(form);
      await expect(form.locator(".wf-person")).toHaveCount(0);
    } finally {
      release();
    }
  } else await search(form).press("Enter");

  const profile: Profile = await (await response).json();
  expect(profile.student.number).toBe(number);
  await expect(form.locator(".wf-person small")).toContainText(number);
  await expect(form.getByRole("alert")).toHaveCount(0);
  return profile;
}

async function change(page: Page, discard: boolean) {
  let prompted = false;
  page.once("dialog", async (prompt) => {
    prompted = prompt.type() === "confirm";
    if (discard) await prompt.accept();
    else await prompt.dismiss();
  });
  await dialog(page)
    .getByRole("button", { name: "Değiştir", exact: true })
    .click();
  expect(prompted, "Değişen alanlar için onay istenmeli").toBe(true);
  if (discard) await expect(search(dialog(page))).toHaveValue("");
}

// Aynı öğrenciye geri dönüldüğünde de eski alanlar veya seçili yatak canlanamaz.
async function switchStudents(
  page: Page,
  from: string,
  to: string,
  checkEmpty: (profile: Profile) => Promise<void>,
  edit: () => Promise<void>,
) {
  const form = dialog(page);
  const original = await choose(page, from);
  await edit();
  const values = () =>
    form
      .locator("input,textarea,select,button[aria-pressed=true]")
      .evaluateAll((items) =>
        items.map((item) =>
          item instanceof HTMLButtonElement
            ? item.getAttribute("aria-label")
            : item instanceof HTMLInputElement && item.type === "checkbox"
              ? item.checked
              : (item as HTMLInputElement).value,
        ),
      );
  const snapshot = await values();
  await change(page, false);
  await expect(form.locator(".wf-person small")).toContainText(from);
  expect(await values()).toEqual(snapshot);
  await change(page, true);
  for (const number of [to, from]) {
    const current = await choose(
      page,
      number,
      number === to ? from : undefined,
    );
    await expectSubmissionBlocked(form);
    await checkEmpty(current);
    await edit();
    await change(page, true);
  }
  const target = await choose(page, to);
  await expectSubmissionBlocked(form);
  await checkEmpty(target);
  expect(target.student.id).not.toBe(original.student.id);
  return { original, target };
}

async function save(
  page: Page,
  path: string,
  pair: { original: Profile; target: Profile },
  expected: Record<string, unknown>,
  visible: string,
) {
  const { original, target } = pair;
  const button = submit(dialog(page));
  await expect(button).toBeEnabled();
  const reply = page.waitForResponse(
    (r) =>
      new URL(r.url()).pathname === "/api/" + path &&
      r.request().method() === "POST",
  );
  await button.click();
  const response = await reply;
  expect(response.request().postDataJSON()).toMatchObject(expected);
  expect(response.status()).toBe(200);
  const { id } = await response.json();
  expect(id).toBeGreaterThan(0);
  await expect(dialog(page)).toHaveCount(0);
  await page.goto("/ogrenciler/" + target.student.id);
  await expect(page.locator("main")).toContainText(visible);
  await page.reload();
  await expect(page.locator("main")).toContainText(
    "Öğrenci no · " + target.student.number,
  );
  await expect(page.locator("main")).toContainText(visible);
  const first = await page.request.get("/api/students/" + original.student.id);
  expect(first.ok()).toBe(true);
  expect(await first.json()).toEqual({ ...original, asOf: expect.any(String) });
  const second = await page.request.get("/api/students/" + target.student.id);
  expect(second.ok()).toBe(true);
  const saved = await second.json();
  const history =
    path === "transfer" ? "placements" : path === "check-in" ? "stays" : path;
  expect(saved[history]).toContainEqual(
    expect.objectContaining({ id, studentId: target.student.id }),
  );
  return saved as Profile;
}

test("H01 • İzin gerekçesi ve tarihleri yalnız seçilen öğrenciye aittir", async ({
  page,
}) => {
  const form = await open(page, "İzin talebi oluştur");
  await expect(form.getByRole("button", { name: "Onaya Gönder" })).toBeDisabled();
  const start = form.getByLabel("Başlangıç",{exact:true});
  const end = form.getByLabel("Bitiş",{exact:true});
  const reason = form.getByLabel("İzin gerekçesi");
  const day = new Intl.DateTimeFormat("sv-SE", {
    timeZone: "Europe/Istanbul",
  }).format(Date.now() + 5 * 86400000);
  const pair = await switchStudents(
    page,
    "1042",
    "1043",
    async () => {
      for (const field of [start, end, reason])
        await expect(field).toHaveValue("");
    },
    async () => {
      await start.fill(day + "T08:15");
      await end.fill(day + "T17:30");
      await reason.fill("Önceki öğrencinin gerekçesi");
    },
  );
  await start.fill(day + "T09:15");
  await end.fill(day + "T18:30");
  await expectSubmissionBlocked(form);
  const fresh = "Yeni öğrencinin bilim gezisi";
  await reason.fill(fresh);
  await save(
    page,
    "leaves",
    pair,
    { stayId: pair.target.student.stayId, reason: fresh },
    fresh,
  );
});

test("BUG-19 • İleri ay tahakkuku ve yinelenen kayıt koruması", async ({ page }) => {
  const form = await open(page, "Ücret ekle");
  const profile = await choose(page, "2011");
  const month = String(Number(profile.asOf.slice(0, 4)) + 1) + "-06";
  await form.getByLabel("Dönem", { exact: true }).fill(month);
  const due = form.getByLabel("Son ödeme tarihi", { exact: true });
  await due.fill(month.slice(0, 4) + "-05-31");
  await form.getByLabel("Tutar (₺)").fill("456,75");
  await expectSubmissionBlocked(form);
  await due.fill(month + "-15");
  const response = page.waitForResponse(/\/api\/charges$/);
  await submit(form).click();
  const saved = await response;
  expect(saved.status()).toBe(200);
  const { id } = await saved.json();
  const data = saved.request().postDataJSON();
  expect(data.period).toBe(month + "-01");
  const csrf = (await (await page.request.get("/api/csrf")).json()).token;
  const duplicate = await page.request.post("/api/charges", {
    data, headers: { "X-CSRF-TOKEN": csrf },
  });
  expect(duplicate.status()).toBe(409);
  await page.reload();
  const refreshed = await page.request.get("/api/students/" + profile.student.id);
  const charges = (await refreshed.json()).charges;
  const matches = charges.filter((c: { period: string }) => c.period.slice(0, 10) === data.period);
  expect(matches).toHaveLength(1);
  expect(matches[0]).toMatchObject({
    chargeId: id, balance: 456.75, overdue: false,
  });
});

test("H01 • Ücret türü, dönem, son ödeme tarihi ve tutar yeniden seçilir", async ({
  page,
}) => {
  const form = await open(page, "Ücret ekle");
  const fee = form.getByLabel("Ücret türü");
  const period = form.getByLabel("Dönem", { exact: true });
  const due = form.getByLabel("Son ödeme tarihi",{exact:true});
  const amount = form.getByLabel("Tutar (₺)");
  const pair = await switchStudents(
    page,
    "2005",
    "2006",
    async ({ asOf }) => {
      await expect(fee.locator("option:checked")).toHaveText("Depozito");
      await expect(period).toHaveValue(asOf.slice(5,7)+"."+asOf.slice(0,4));
      await expect(due).toHaveValue("");
      await expect(amount).toHaveValue("");
    },
    async () => {
      await fee.selectOption({ label: "Yurt" });
      await period.fill("2026-09");
      await due.fill("2026-09-16");
      await amount.fill("950");
    },
  );
  const month = pair.target.asOf.slice(0, 7);
  await amount.fill("54,75");
  await expectSubmissionBlocked(form);
  await due.fill(month + "-24");
  await save(
    page,
    "charges",
    pair,
    {
      feeTypeId: Number(await fee.inputValue()),
      stayId: pair.target.student.stayId,
      period: month + "-01",
      dueDate: month + "-24",
      amount: "54.75",
    },
    "54,75",
  );
});

test("H01 • Yeni öğrencinin tahakkuku ile tek tahsilat yapılır", async ({
  page,
}) => {
  const form = await open(page, "Ödeme al");
  const charge = form.getByLabel("Tahakkuk", { exact: true });
  const amount = form.getByLabel("Tutar (₺)");
  const pair = await switchStudents(
    page,
    "2002",
    "2003",
    async (profile) => {
      const open = profile.charges.filter((c) => c.balance > 0);
      expect(open).toHaveLength(1);
      await expect(charge).toHaveValue(String(open[0].chargeId));
      await expect(charge.locator("option")).toHaveCount(2);
      await expect(amount).toHaveValue("");
      await expect(form.locator(".wf-balance")).toHaveCount(0);
    },
    async () => {
      await charge.selectOption({ index: 1 });
      await amount.fill("250,75");
    },
  );
  await amount.fill("18,25");
  const record = await save(
    page,
    "payments",
    pair,
    {
      chargeId: Number(await charge.inputValue()),
      amount: "18.25",
    },
    "18,25",
  );
  expect(record.student.balance).toBe(pair.target.student.balance - 18.25);
});

for (const [action, endpoint, from, to, room] of [
  ["Oda değiştir", "transfer", "2011", "2012", "C / 119"],
  ["Yatak ata", "check-in", "2241", "2242", "D / 119"],
] as const) {
  test(
    "H01 • " + action + " sırasında eski yatak tercihi ve araması temizlenir",
    async ({ page }) => {
      const form = await open(page, action);
      const field = form.getByLabel("Yatak ara");
      async function select(code: string) {
        await field.fill(room);
        await form
          .getByRole("button", { name: room + " / " + code + " · Boş" })
          .click();
      }
      const pair = await switchStudents(
        page,
        from,
        to,
        async () => {
          await expect(field).toHaveValue("");
          await expect(form.locator("button[aria-pressed=true]")).toHaveCount(
            0,
          );
          await expect(form.locator(".wf-comparison strong").last()).toHaveText(
            "Seçin",
          );
        },
        () => select("01"),
      );
      await select("02");
      const expected =
        endpoint === "check-in"
          ? { studentId: pair.target.student.id }
          : { placementId: pair.target.student.placementId };
      const saved = await save(page, endpoint, pair, expected, room + " / 02");
      expect(saved.student.label).toBe(room + " / 02");
    },
  );
}

test("H01 • Borç onayı öğrenci değişince korunmaz", async ({ page }) => {
  await login(page);
  await page.keyboard.press("Control+k");
  await page.getByRole("combobox", { name: "Genel arama" }).fill("2008");
  await page.getByRole("option", { name: /2008/ }).click();
  await page
    .getByRole("button", { name: "Barınmayı Sonlandır", exact: true })
    .click();
  const form = dialog(page);
  const confirmation = form.getByRole("checkbox", {
    name: /borcun korunacağını/,
  });
  await confirmation.check();
  await change(page, false);
  await expect(confirmation).toBeChecked();
  await change(page, true);
  await choose(page, "2009");
  await expect(confirmation).not.toBeChecked();
  await expectSubmissionBlocked(form);
});
