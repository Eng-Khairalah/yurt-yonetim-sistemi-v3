// YYS:browser
import {
  expect,
  test,
  type Locator,
  type Page,
  type Request,
} from "@playwright/test";
import { login,testAccount } from "./util";

type Charge = {
  chargeId: number;
  studentNumber: string;
  balance: number;
  paid: number;
};
type Receipt = {
  id: number;
  chargeId: number;
  amount: number;
  reversalId: number | null;
};
type Payment = {
  chargeId: number;
  requestKey: string;
  amount: string | number;
};
const current = "/api/payment-intents/current";
const button = (where: Page | Locator, name: string) =>
  where.getByRole("button", { name, exact: true });
const region = (where: Locator) =>
  where.getByRole("region", { name: "Bekleyen ödeme" });
const pretty = (value: number) => value.toFixed(2).replace(".", ",");
const isPayment = (request: Request) =>
  request.method() === "POST" &&
  new URL(request.url()).pathname === "/api/payments";

async function ledger(page: Page, number: string) {
  const response = await page.request.get("/api/data");
  expect(response.ok()).toBe(true);
  const data: { charges: Charge[]; payments: Receipt[] } =
    await response.json();
  const charge = data.charges.find(
    (item) =>
      item.studentNumber === number &&
      (number === "1044" || item.paid === 500 || item.paid === 750),
  );
  expect(charge, "Sınama tahakkuku bulunmalı").toBeDefined();
  const chargeId = charge!.chargeId;
  const prior = new Set(data.payments.map((item) => item.id));
  return {
    charge: charge!,
    async verify(amount: number, ids: number[]) {
      const result = await page.request.get("/api/data");
      expect(result.ok()).toBe(true);
      const { charges, payments }: typeof data = await result.json();
      expect(charges).toContainEqual(
        expect.objectContaining({
          chargeId,
          studentNumber: number,
          paid: charge!.paid + amount * ids.length,
          balance: charge!.balance - amount * ids.length,
        }),
      );
      expect(
        payments
          .filter((p) => p.chargeId === chargeId && !prior.has(p.id))
          .sort((a, b) => a.id - b.id),
      ).toEqual(
        ids.map((id) =>
          expect.objectContaining({ id, amount, reversalId: null }),
        ),
      );
    },
  };
}

async function open(page: Page) {
  await button(page, "Hızlı İşlemler").click();
  await page.locator(".quick").getByText("Ödeme al", { exact: true }).click();
  const form = page.getByRole("dialog");
  await expect(form).toBeVisible();
  return form;
}

async function fill(page: Page, charge: Charge, amount: number) {
  const form = await open(page);
  const search = form.getByPlaceholder("Ad, numara veya yatak");
  await search.fill(charge.studentNumber);
  await expect(form.locator(".wf-results small")).toHaveText([
    charge.studentNumber,
  ]);
  if (charge.studentNumber === "1044")
    await expect(form.locator(".wf-results button")).toContainText(
      "Öykü Yılmaz",
    );
  await search.press("Enter");
  await expect(form.getByLabel("Tahakkuk", { exact: true })).toHaveValue(
    String(charge.chargeId),
  );
  await expect(form).toContainText("₺" + pretty(charge.balance));
  await form.getByLabel("Tutar (₺)").fill(pretty(amount));
  await expect(form.locator(".wf-balance")).toContainText(
    "₺" + pretty(charge.balance - amount),
  );
  return form;
}

// İki farklı kesinti noktası. SQL sonucu üretildikten sonra yalnızca tarayıcıya
// giden yanıtı düşür veya hazırlıktan sonra tahsilat isteğini sunucuya hiç iletme.
async function interrupt(page: Page, form: Locator, afterCommit: boolean) {
  let receipt = 0;
  let interrupted = false;
  let checking = false;
  let release!: () => void;
  const held = new Promise<void>((resolve) => (release = resolve));
  await page.route("**" + current, async (route) => {
    if (interrupted) {
      checking = true;
      await held;
    }
    await route.continue();
  });
  await page.route(
    "**/api/payments",
    async (route) => {
      if (afterCommit) {
        const response = await route.fetch();
        expect(response.status()).toBe(200);
        receipt = (await response.json()).id;
        expect(receipt).toBeGreaterThan(0);
      }
      interrupted = true;
      await route.abort("failed");
    },
    { times: 1 },
  );
  const prepare = page.waitForResponse("**/api/payment-intents");
  const failed = page.waitForEvent("requestfailed", isPayment);
  try {
    await button(form, "Ödeme al").click();
    const prepared = await prepare;
    expect(prepared.status()).toBe(200);
    const req = await failed;
    expect(req.failure()).not.toBeNull();
    const payment: Payment = req.postDataJSON();
    expect(payment.requestKey).toMatch(/^[0-9a-f-]{36}$/i);
    expect(prepared.request().postDataJSON()).toEqual(payment);
    expect(await prepared.json()).toMatchObject({
      chargeId: payment.chargeId,
      requestKey: payment.requestKey,
      amount: Number(payment.amount),
      paymentId: null,
    });
    await expect.poll(() => checking).toBe(true);
    await expect(form).toContainText("Ödeme sonucu kontrol ediliyor");
    await expect(
      form.locator(
        'input[name="amount"]:enabled:not([readonly]),select:enabled',
      ),
    ).toHaveCount(0);
    return { payment, receipt };
  } finally {
    release();
    await page.unrouteAll({ behavior: "wait" });
  }
}

async function checkReceipt(where: Locator, id: number, amount: number) {
  const item = region(where);
  await expect(item).toContainText(pretty(amount));
  await expect(item).toContainText(
    new RegExp("makbuz[^0-9]*" + id + "(?![0-9])", "i"),
  );
  await expect(button(item, "Makbuzu gördüm")).toBeEnabled();
  await expect(button(item, "Aynı ödemeyi tekrar dene")).toHaveCount(0);
  await expect(button(item, "İsteği iptal et")).toHaveCount(0);
}

async function acknowledge(page: Page, form: Locator, key: string) {
  const ack = page.waitForResponse(
    "**/api/payment-intents/" + key + "/acknowledge",
  );
  await button(region(form), "Makbuzu gördüm").click();
  expect((await ack).status()).toBe(200);
  await expect(form).toHaveCount(0);
  expect((await page.request.get(current)).status()).toBe(204);
}

async function duplicate(page: Page, payment: Payment, id: number) {
  const csrf = await (await page.request.get("/api/csrf")).json();
  const response = await page.request.post("/api/payments", {
    data: payment,
    headers: { "X-CSRF-TOKEN": csrf.token },
  });
  expect(response.status()).toBe(200);
  expect(await response.json()).toEqual({ id });
}

function observe(page: Page) {
  const attempts: Request[] = [];
  page.on("request", (req) => {
    if (isPayment(req)) attempts.push(req);
  });
  page.on("dialog", async (prompt) => {
    expect(prompt.type()).toBe("confirm");
    await prompt.accept();
  });
  return attempts;
}

test("UI01 FIN01 H03 • Kaydedilen makbuz, yanıt kaybı, kapatma ve yenileme", async ({
  page,
  browser,
}) => {
  await login(page);
  const attempts = observe(page);
  const ledger1044 = await ledger(page, "1044");
  expect(ledger1044.charge.balance).toBe(400);
  const form = await fill(page, ledger1044.charge, 12.75);
  const { payment, receipt } = await interrupt(page, form, true);
  expect(payment.chargeId).toBe(ledger1044.charge.chargeId);
  expect(payment.amount).toBe("12.75");
  await checkReceipt(form, receipt, 12.75);
  await ledger1044.verify(12.75, [receipt]);
  await button(form, "Vazgeç").click();
  await expect(form).toHaveCount(0);
  const main = page.getByRole("main");
  await checkReceipt(main, receipt, 12.75);
  await open(page);
  await checkReceipt(form, receipt, 12.75);
  await expect(form.getByPlaceholder("Ad, numara veya yatak")).toHaveCount(0);
  await button(form, "Vazgeç").click();
  await expect(form).toHaveCount(0);
  await page.reload();
  await checkReceipt(main, receipt, 12.75);
  expect(attempts).toHaveLength(1);

  // Tarayıcı yalnız oturum çerezini kaybeder. Aynı sekmede gerçek 401 ve yeniden giriş.
  await page.context().clearCookies({name:"yys.session"});
  const unauthorized=page.waitForResponse(r=>r.status()===401&&new URL(r.url()).pathname.startsWith("/api/"));
  await page.evaluate(()=>window.dispatchEvent(new Event("focus")));
  await unauthorized;
  await expect(page.locator("[name=username]")).toBeVisible();
  await expect(region(main)).toHaveCount(0);
  const account=testAccount("admin");
  await page.locator("[name=username]").fill(account.username);
  await page.locator("[name=password]").fill(account.password);
  await button(page,"Giriş yap").click();
  await checkReceipt(main, receipt, 12.75);
  await ledger1044.verify(12.75,[receipt]);
  expect(attempts).toHaveLength(1);

  const other = await browser.newPage({ baseURL: process.env.YYS_TEST_URL });
  try {
    // İkinci yetkili hesap da aynı işlemi yapabilir, ancak ilk hesabın makbuzunu devralamaz.
    const headers={"X-CSRF-TOKEN":(await (await page.request.get("/api/csrf")).json()).token};
    const code=String(Date.now()).slice(-10);
    const staff=await page.request.post("/api/staff",{headers,data:{code,name:"Tahsilat sınaması"}});
    expect(staff.status()).toBe(200);
    const username="ikinci-"+code;
    const created=await page.request.post("/api/accounts/manage",{headers,data:{
      action:"Yeni",staffId:(await staff.json()).id,username,role:"Yönetici"
    }});
    expect(created.status()).toBe(200);
    await other.goto("/");
    await other.locator("[name=username]").fill(username);
    await other.locator("[name=password]").fill((await created.json()).initial);
    await other.getByRole("button",{name:"Giriş yap"}).click();
    await expect(other.locator(".metrics")).toBeVisible();
    expect((await other.request.get(current)).status()).toBe(204);
    await expect(region(other.getByRole("main"))).toHaveCount(0);
    const denied = await other.request.get(
      "/api/payment-intents/" + payment.requestKey,
    );
    expect(denied.status()).toBe(403);
    expect(await denied.json()).not.toHaveProperty("paymentId");
  } finally {
    await other.close();
  }

  await open(page);
  await checkReceipt(form, receipt, 12.75);
  await acknowledge(page, form, payment.requestKey);
  await duplicate(page, payment, receipt);
  await page.reload();
  await expect(page.locator(".metrics")).toBeVisible();
  await expect(region(main)).toHaveCount(0);
  await ledger1044.verify(12.75, [receipt]);
  expect(attempts).toHaveLength(1);
  console.log(
    "H03 • 1044, 400,00 TL → 387,25 TL. Yeniden yüklemede otomatik tahsilat yok.",
  );
});

test("H03 • Kayıt öncesi kesinti, aynı anahtarla tekrar ve ikinci eşit taksit", async ({
  page,
}) => {
  await login(page);
  const attempts = observe(page);
  const ledger2221 = await ledger(page, "2221");
  expect(ledger2221.charge.balance).toBe(500);
  const form = await fill(page, ledger2221.charge, 250);
  const { payment } = await interrupt(page, form, false);
  const pending = region(form);
  await expect(pending).toContainText("250,00");
  await expect(button(pending, "İsteği iptal et")).toBeEnabled();
  await expect(button(pending, "Aynı ödemeyi tekrar dene")).toBeEnabled();
  await expect(button(pending, "Makbuzu gördüm")).toHaveCount(0);
  const currentIntent = await (await page.request.get(current)).json();
  expect(currentIntent).toMatchObject({
    requestKey: payment.requestKey,
    amount: 250,
    paymentId: null,
  });
  await ledger2221.verify(250, []);
  await button(form, "Vazgeç").click();
  await expect(form).toHaveCount(0);
  await page.reload();
  await expect(
    button(region(page.getByRole("main")), "Aynı ödemeyi tekrar dene"),
  ).toBeEnabled();
  expect(attempts).toHaveLength(1);
  await open(page);
  const retry = page.waitForResponse("**/api/payments");
  await button(pending, "Aynı ödemeyi tekrar dene").click();
  const retried = await retry;
  expect(retried.status()).toBe(200);
  const id = (await retried.json()).id;
  expect(attempts).toHaveLength(2);
  for (const req of attempts) {
    const body: Payment = req.postDataJSON();
    expect(body.requestKey).toBe(payment.requestKey);
    expect(body.chargeId).toBe(ledger2221.charge.chargeId);
    expect(Number(body.amount)).toBe(250);
  }
  await checkReceipt(form, id, 250);
  await acknowledge(page, form, payment.requestKey);
  await ledger2221.verify(250, [id]);

  await fill(page, { ...ledger2221.charge, balance: 250 }, 250);
  const second = page.waitForResponse("**/api/payments");
  const ack = page.waitForResponse("**/api/payment-intents/*/acknowledge");
  await button(form, "Ödeme al").click();
  const response = await second;
  expect(response.status()).toBe(200);
  const next = response.request().postDataJSON() as Payment;
  expect(next.requestKey).not.toBe(payment.requestKey);
  expect(next.chargeId).toBe(payment.chargeId);
  expect(Number(next.amount)).toBe(250);
  const secondId = (await response.json()).id;
  expect(secondId).not.toBe(id);
  expect((await ack).status()).toBe(200);
  await expect(form).toHaveCount(0);
  expect((await page.request.get(current)).status()).toBe(204);
  await duplicate(page, next, secondId);
  await duplicate(page, payment, id);
  await page.reload();
  await expect(page.locator(".metrics")).toBeVisible();
  await ledger2221.verify(250, [id, secondId]);
  expect(attempts).toHaveLength(3);
  console.log(
    "H03 • 2221, 500,00 TL → 250,00 TL → 0,00 TL. İki açık onay, iki farklı makbuz.",
  );
});
