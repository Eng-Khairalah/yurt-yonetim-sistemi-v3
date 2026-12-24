import { type Page, expect } from "@playwright/test";
import { readFileSync } from "node:fs";
import { resolve, basename } from "node:path";
export function testAccount(name: string) {
  const file = process.env.YYS_TEST_CREDENTIALS || "";
  const base = new URL(process.env.YYS_TEST_URL || "");
  if (
    base.hostname !== "127.0.0.1" ||
    !/^YYS_V3_Test_\w+\.json$/.test(basename(file)) ||
    resolve(file) !== resolve("../../.local", basename(file))
  )
    throw Error("Yalnızca yerel test hesabı kullanılabilir");
  const creds = JSON.parse(readFileSync(file, "utf8")).find(
    (x: { username: string }) => x.username === name,
  );
  if (!creds) throw Error("Yerel sınama hesabı bulunamadı.");
  return creds as { username: string; password: string };
}
export async function login(page: Page, name = "admin") {
  const creds = testAccount(name);
  await page.goto("/");
  await page.locator("[name=username]").fill(creds.username);
  await page.locator("[name=password]").fill(creds.password);
  await page.getByRole("button", { name: "Giriş yap" }).click();
  await expect(page.locator(".metrics")).toBeVisible();
}
