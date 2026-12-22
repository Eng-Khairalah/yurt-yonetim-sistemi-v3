// YYS:reports
import { test, expect } from "@playwright/test";
import { login } from "./util";
import { readFileSync } from "node:fs";

// Bu dosya yalnız küçük kümede, diğer tarayıcı senaryolarından önce çalışır.
test("REP01 • on iki SQL sonucu, HTTP ve rapor satırları", async ({
  page,
  context,
}) => {
  await login(page);
  await page.goto("/raporlar");
  const select = page.locator(".op-report select").first();
  const groups = readFileSync("../../docs/evidence/queries.txt", "utf8")
    .trim()
    .split(/^Q\d+ geçti .*$/m)
    .slice(1);
  expect(groups.length).toBe(12);
  for (let i = 1; i <= 12; i++) {
    const reply = page.waitForResponse((r) =>
      r.url().endsWith("/api/reports/" + i),
    );
    await select.selectOption(String(i + 1));
    const rows = await (await reply).json();
    const expected = groups[i - 1]
      .trim()
      .split(/\r?\n/)
      .map((s) => s.split("|"));
    expect(rows.length).toBe(expected.length);
    for (let j = 0; j < expected.length; j++) {
      const values = Object.values(rows[j]);
      expect(values.length).toBe(expected[j].length);
      values.forEach((v, k) => {
        const e = expected[j][k];
        if (typeof v === "number") expect(v).toBe(Number(e));
        else if (/^\d{4}-\d\d-\d\d/.test(e))
          expect(
            String(v)
              .replace("T", " ")
              .replace(/\.000$/, "")
              .slice(0, e.length),
          ).toBe(e.replace(/\.000$/, ""));
        else expect(v === null ? "NULL" : v).toBe(e);
      });
    }
    await expect(page.locator(".op-count")).toContainText(
      expected.length + " kayıt",
    );
    await expect(page.locator("tbody tr")).toHaveCount(expected.length);
    if (i === 7)
      await expect(page.locator(".op-report")).toContainText(
        "Düzenleme zamanı bilinmeyen eski tahakkuklar hariçtir.",
      );
    if (i === 9)
      await expect(page.locator(".op-report")).toContainText(
        "Yalnız o an için belgelenmiş kararlar gösterilir.",
      );
    if (i === 6 || i === 7)
      await expect(page.locator(".op-count")).toContainText("2.100,00");
    if (i === 12)
      await expect(page.locator(".op-count")).toContainText("400,00");
    console.log("Q" + i + " SQL = API = ekran satır sayısı", expected.length);
  }
  await context.clearCookies({ name: "yys.session" });
  const res = await page.request.get("/api/session");
  expect(res.status()).toBe(401);
  expect((await res.json()).code).toBe("session");
  await page.reload();
  await expect(page.locator("[name=username]")).toBeVisible();
});
