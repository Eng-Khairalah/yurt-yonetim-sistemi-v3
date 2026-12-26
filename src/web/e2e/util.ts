import { type Page, expect } from "@playwright/test";
import { readFileSync } from "node:fs";
import { resolve, basename } from "node:path";
// Saatin sekizlik basamaklarını 2–9 aralığına taşı. Böylece yeni öğrenci
// numaraları 1042, 1043, 2014 gibi sabit arama örneklerini içeremez.
export function fixtureNumber() {
  return Date.now().toString(8).replace(/\d/g, digit => String(Number(digit) + 2));
}

export async function portalLink(page: Page, name: string) {
  await page.locator(".portal header").waitFor();
  const menu=page.getByRole("button",{name:"Menü",exact:true});
  if(await menu.isVisible()) await menu.click();
  await page.getByRole("navigation",{name:"Ana menü"}).getByRole("link",{name,exact:true}).click();
}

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
