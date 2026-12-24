// YYS:browser
import { test, expect, type Page } from "@playwright/test";
import { login } from "./util";
import { mkdirSync } from "node:fs";
import { resolve } from "node:path";

const evidence = resolve(process.env.YYS_EVIDENCE || "../../.local/ui");
async function capture(page: Page, name: string) {
  if (!process.env.YYS_EVIDENCE) return;
  mkdirSync(evidence, { recursive: true });
  await page.mouse.move(0, 0);
  await page.evaluate(() => document.fonts.ready);
  await page.waitForTimeout(220);
  await page.screenshot({
    path: resolve(evidence, name + ".png"),
    animations: "disabled",
  });
}
async function quick(page: Page, action: string, number: string) {
  await page.getByRole("button", { name: "Hızlı İşlemler" }).click();
  await page.locator(".quick").getByText(action, { exact: true }).click();
  const dialog = page.getByRole("dialog");
  const q = dialog.getByPlaceholder("Ad, numara veya yatak");
  await q.fill(number);
  await expect(dialog.locator(".wf-results button").first()).toContainText(
    number,
  );
  await q.press("Enter");
  return dialog;
}
async function transfer(page: Page, number: string, bed: string) {
  const d = await quick(page, "Oda değiştir", number);
  await d.getByPlaceholder("Oda veya yatak kodu").fill(bed);
  await d.getByRole("button", { name: bed + " · Boş" }).click();
  return d;
}
test("UI01 UI04 UI06 • iki sekme, gerçek devir ve tahsilat", async ({
  page,
  context,
}) => {
  const errors: string[] = [];
  page.on("pageerror", (e) => errors.push(e.message));
  const mutations: string[] = [];
  page.on("request", (r) => {
    if (
      r.method() === "POST" &&
      /\/(payments|check-in|transfer)$/.test(r.url())
    )
      mutations.push(r.url());
  });
  await login(page);
  const other = await context.newPage();
  await other.goto("/");
  await expect(other.locator(".metrics")).toBeVisible();
  await transfer(other, "1043", "B / 204 / 01");
  for (const [label, width, height] of [
    ["mobile", 360, 820],
    ["desktop", 1366, 900],
  ] as const) {
    await page.setViewportSize({ width, height });
    await page.evaluate(() => window.scrollTo(0, 0));
    await expect(page.locator(".metrics")).toContainText("122.100,00");
    await capture(page, label + "-dashboard");
    await page.getByRole("button", { name: "Hızlı İşlemler" }).click();
    await capture(page, label + "-quick");
    await page.keyboard.press("Escape");
    await page.keyboard.press("Control+k");
    await page.getByRole("combobox").fill("١٠٤٢");
    await expect(page.getByRole("option").first()).toContainText("İpek Şahin");
    await capture(page, label + "-lookup");
    await page.keyboard.press("Escape");
    const d = await transfer(page, "1042", "B / 204 / 01");
    await capture(page, label + "-transfer");
    expect(mutations).toHaveLength(0);
    if (label === "mobile") {
      page.once("dialog", (d) => d.accept());
      await page.keyboard.press("Escape");
      await expect(d).toHaveCount(0);
      const payment = await quick(page, "Ödeme al", "1042");
      await payment.getByLabel("Tutar (₺)").fill("٣٠٠");
      await capture(page, label + "-payment");
      page.once("dialog", (d) => d.accept());
      await page.keyboard.press("Escape");
      await expect(payment).toHaveCount(0);
    }
  }
  const dialog = page.getByRole("dialog");
  await dialog
    .getByRole("button", { name: "Oda değiştir", exact: true })
    .dblclick();
  await expect(dialog).toHaveCount(0);
  await expect(page.getByRole("status")).toContainText("Yatak değiştirildi");
  const conflict = other.getByRole("dialog");
  await conflict
    .getByRole("button", { name: "Oda değiştir", exact: true })
    .click();
  await expect(conflict).toContainText("Bu yatak az önce doldu.");
  await expect(conflict).toContainText("Çağrı");
  await other.close();
  const payment = await quick(page, "Ödeme al", "1042");
  const amount = payment.getByLabel("Tutar (₺)");
  await amount.fill("۳۰۰,۰۰");
  await capture(page, "desktop-payment");
  await amount.press("Enter");
  await expect(payment).toHaveCount(0);
  await expect(page.locator(".metrics")).toContainText("121.800,00");
  expect(mutations).toHaveLength(2);
  await page.locator("a.metric").nth(2).click();
  await expect(page.locator(".op-count").first()).toContainText("163");
  await page.goBack();
  await page.keyboard.press("Control+k");
  await page.getByRole("combobox").fill("1042");
  await expect(page.getByRole("option").first()).toContainText("İpek Şahin");
  await page.keyboard.press("Enter");
  await expect(page.locator("main")).toContainText("B / 204 / 01");
  await expect(page.locator("main")).toContainText("700,00");
  await page.reload();
  await expect(page.locator("main")).toContainText("B / 204 / 01");
  await expect(page.locator("main")).toContainText("700,00");
  expect(errors).toEqual([]);
});
