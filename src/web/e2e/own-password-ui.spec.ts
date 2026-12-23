// YYS:regression
import { test, expect } from "@playwright/test";
import { randomUUID } from "node:crypto";
import { login } from "./util";
test("Hesabım ekranı öğrenci parolasını yeniler ve yeniden giriş ister", async ({
  page,
  browser,
  baseURL,
}) => {
  await login(page);
  const ctx = page.request;
  const headers = {
    "X-CSRF-TOKEN": (await (await ctx.get("/api/csrf")).json()).token,
  };
  const { items } = await (
    await ctx.post("/api/accounts/search", {
      headers,
      data: { kind: "ogrenci" },
    })
  ).json();
  const username = "profil-" + randomUUID();
  const created = await ctx.post("/api/accounts/manage", {
    headers,
    data: { action: "Yeni", role: "Öğrenci", studentId: items[0].id, username },
  });
  expect(created.status()).toBe(200);
  const { initial } = await created.json();
  const mobile = await browser.newPage({
    baseURL,
    viewport: { width: 360, height: 800 },
  });
  try {
    const signIn = async (password: string) => {
      await mobile.locator("[name=username]").fill(username);
      await mobile.locator("[name=password]").fill(password);
      await mobile.getByRole("button", { name: "Giriş yap" }).click();
    };
    await mobile.goto("/");
    await signIn(initial);
    await mobile.locator("main").getByRole("link", { name: "Hesabım" }).click();
    const next = randomUUID();
    await mobile.getByLabel("Mevcut parola").fill(initial);
    await mobile.getByLabel("Yeni parola", { exact: true }).fill(next);
    await mobile.getByLabel("Yeni parola tekrarı").fill(randomUUID());
    const submit = mobile.getByRole("button", {
      name: "Parolayı değiştir ve çıkış yap",
    });
    await submit.click();
    await expect(mobile.getByRole("alert")).toContainText("eşleşmiyor");
    await mobile.getByLabel("Yeni parola tekrarı").fill(next);
    await submit.click();
    await expect(mobile.locator("[name=username]")).toBeVisible();
    await signIn(next);
    await expect(
      mobile.getByRole("heading", { name: "Hesabım", exact: true }),
    ).toBeVisible();
    await mobile.reload();
    await expect(mobile.getByLabel("Mevcut parola")).toHaveValue("");
    expect(
      await mobile.evaluate(
        () => document.documentElement.scrollWidth <= innerWidth,
      ),
    ).toBe(true);
  } finally {
    await mobile.close();
  }
});
