// YYS:regression
import { expect, test } from "@playwright/test";
import { login } from "./util";

test("SM01 • Oturum, gösterge, bina raporu ve boş yataklar", async ({
  page,
}) => {
  expect((await (await page.request.get("/api/ready")).json()).ready).toBe(
    true,
  );
  await login(page);
  await page.goto("/raporlar");
  const bar = page.locator(".op-report");
  const block = bar.getByLabel("Bina");
  const target = block.getByRole("option", {name:"A · Akdeniz", exact:true});
  await expect(target).toHaveCount(1);
  const reply = page.waitForResponse(
    (r) => r.url().includes("/api/report?") && r.url().includes("blockId="),
  );
  await block.selectOption({label:"A · Akdeniz"});
  expect((await reply).ok()).toBe(true);
  await expect(page.locator("tbody tr")).toHaveCount(1);
  await expect(page.locator("tbody tr td").first()).toHaveText("A");
  await block.selectOption({ index: 0 });
  await bar.getByLabel("Rapor").selectOption("1");
  await expect(page.locator("tbody")).toContainText("Boş");
  await page.getByRole("button", { name: "Hesap", exact: true }).click();
  await page.getByRole("button", { name: "Çıkış yap" }).click();
  await expect(page.locator("[name=username]")).toBeVisible();
  expect((await page.request.get("/api/session")).status()).toBe(401);
});
