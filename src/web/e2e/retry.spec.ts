import { expect, test, type Request } from "@playwright/test";
import { login } from "./util";

test("UI01 FIN01 • Tahsilat sırasında bağlantı kesilince aynı anahtarla tekrar dene", async ({
  page,
  context,
}) => {
  await login(page, "admin");
  type Charge = {
    chargeId: number;
    studentNumber: string;
    balance: number;
    paid: number;
  };
  type Receipt = { id: number; chargeId: number; amount: number };
  const initial = await (await page.request.get("/api/data")).json();
  const charge: Charge = initial.charges.find(
    (c: Charge) => c.studentNumber === "1044" && c.balance >= 12.75,
  );
  expect(charge).toBeDefined();
  const pretty = (value: number) => value.toFixed(2).replace(".", ",");
  await page.getByRole("button", { name: "Hızlı İşlemler" }).click();
  await page.locator(".quick").getByText("Ödeme al", { exact: true }).click();
  const form = page.getByRole("dialog");
  const search = form.getByPlaceholder("Ad, numara veya yatak");
  await search.fill("1044");
  await expect(form.locator(".wf-results button")).toContainText("Öykü Yılmaz");
  await search.press("Enter");
  await expect(form).toContainText("₺" + pretty(charge.balance));
  const amount = form.getByLabel("Tutar (₺)");
  await amount.fill("12,75");
  await expect(form.locator(".wf-balance")).toContainText(
    "₺" + pretty(charge.balance - 12.75),
  );

  const isPayment = (req: Request) =>
    req.method() === "POST" && new URL(req.url()).pathname === "/api/payments";
  const attempts: Request[] = [];
  page.on("request", (req) => {
    if (isPayment(req)) attempts.push(req);
  });
  // Önce çevrimdışı gönderimi dene. Arama, CSRF belirtecini önceden aldı.
  await context.setOffline(true);
  try {
    await form.getByRole("button", { name: "Ödeme al", exact: true }).click();
    await expect(form.getByRole("alert")).toContainText(
      "Ödeme yanıtı alınamadı.",
    );
    await expect(amount).toHaveValue("12,75");
    await expect(amount).not.toBeEditable();
    await expect(form.getByLabel("Tahakkuk")).toBeDisabled();
    await expect(form).toContainText("Öykü Yılmaz");
    expect(attempts).toHaveLength(1);
    expect(attempts[0].failure()).not.toBeNull();
  } finally {
    await context.setOffline(false);
  }
  const first = attempts[0].postDataJSON();
  expect(first.chargeId).toBe(charge.chargeId);
  expect(first.requestKey).toMatch(/^[0-9a-f-]{36}$/i);
  expect(first.amount).toBe("12.75");

  // İkinci kesinti tam POST başlatıldıktan sonra olur. Chrome sürmekte olan
  // isteğin cevabını teslim edebilir. Ağ yanıtlarına müdahale edilmez.
  const retry = form.getByRole("button", { name: "Aynı ödemeyi tekrar dene" });
  const interrupted = page
    .waitForRequest(isPayment)
    .then(() => context.setOffline(true));
  try {
    await retry.click();
    await interrupted;
    await expect.poll(() => attempts.length).toBe(2);
    await expect
      .poll(() =>
        page
          .locator("dialog")
          .evaluateAll(
            (ds) =>
              ds.length === 0 ||
              !!ds[0].querySelector("button[type=submit]:enabled"),
          ),
      )
      .toBeTruthy();
  } finally {
    await context.setOffline(false);
  }
  if (await form.count()) {
    await expect(form.getByRole("alert")).toContainText(
      "Ödeme yanıtı alınamadı.",
    );
    await retry.click();
  }
  await expect(form).toHaveCount(0);
  for (const req of attempts) expect(req.postDataJSON()).toEqual(first);
  const response = await attempts.at(-1)!.response();
  expect(response?.status()).toBe(200);
  const receipt = await response!.json();

  // Makbuz alındıktan sonra ağdaki yinelenen teslimi de aynı anahtarla sına.
  const csrf = await (await page.request.get("/api/csrf")).json();
  const duplicate = await page.request.post("/api/payments", {
    data: first,
    headers: { "X-CSRF-TOKEN": csrf.token },
  });
  expect(duplicate.status()).toBe(200);
  expect(await duplicate.json()).toEqual(receipt);
  const state = await page.request.get("/api/data");
  expect(state.ok()).toBeTruthy();
  const { charges, payments } = await state.json();
  expect(charges).toContainEqual(
    expect.objectContaining({
      chargeId: first.chargeId,
      studentNumber: "1044",
      paid: charge.paid + 12.75,
      balance: charge.balance - 12.75,
    }),
  );
  const previous = new Set(initial.payments.map((p: Receipt) => p.id));
  expect(
    payments.filter(
      (p: Receipt) => p.chargeId === first.chargeId && !previous.has(p.id),
    ),
  ).toEqual([
    expect.objectContaining({
      id: receipt.id,
      amount: 12.75,
      reversalId: null,
    }),
  ]);
  console.log(
    `1044 • ${pretty(charge.balance)} TL → ${pretty(charge.balance - 12.75)} TL. Tek yeni makbuz, tarayıcıdan ${attempts.length} deneme.`,
  );
});
