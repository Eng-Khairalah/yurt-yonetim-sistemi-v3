// YYS:regression
import { expect, test, type Page } from "@playwright/test";
import { login } from "./util";

async function draft(page: Page) {
  await page.getByRole("button", { name: "Hızlı İşlemler" }).click();
  await page.locator(".quick").getByText("Yeni öğrenci").click();
  const form = page.getByRole("dialog");
  await form.getByLabel("Öğrenci numarası").fill("1042");
  return form;
}

async function attempt(
  page: Page,
  action: "back" | "forward" | "link" | "escape",
  approve: boolean,
) {
  const prompt = page.waitForEvent("dialog").then(async (d) => {
    expect(d.type()).toBe("confirm");
    if (approve) await d.accept();
    else await d.dismiss();
  });
  // Modal arka planı etkisiz kılar. Aynı yönlendiricinin bağlantı olayını tetikle.
  if (action === "link")
    await page
      .locator('header a[href="/odalar"]')
      .first()
      .dispatchEvent("click", { button: 0 });
  else if (action === "escape") await page.keyboard.press("Escape");
  else await page.evaluate((move) => history[move](), action);
  await prompt;
}

test("M01 • Geri, ileri, bağlantı ve Escape yalnız onayla taslağı kapatır", async ({
  page,
}) => {
  await login(page);
  await page.getByRole("link", { name: "Öğrenciler", exact: true }).click();
  for (const [action, destination] of [
    ["back", "/"],
    ["forward", "/ogrenciler"],
    ["link", "/odalar"],
    ["escape", "/odalar"],
  ] as const) {
    const form = await draft(page);
    const before = page.url();
    await attempt(page, action, false);
    await expect(page).toHaveURL(before);
    await expect(form.getByLabel("Öğrenci numarası")).toHaveValue("1042");
    await attempt(page, action, true);
    await expect(form).toHaveCount(0);
    await expect(page).toHaveURL(destination);
  }
  await page.getByRole("button", { name: "Hızlı İşlemler" }).click();
  await page.locator(".quick").getByText("Yeni öğrenci").click();
  await expect(page.getByLabel("Öğrenci numarası")).toHaveValue("");
  await page.evaluate(() => history.back());
  await expect(page).toHaveURL("/ogrenciler");
  await expect(page.getByRole("dialog")).toHaveCount(0);
});

test("M01 • Gönderim sırasında gezinme engellenir, ret sonrası kullanıcı karar verir", async ({
  page,
}) => {
  await login(page);
  await page.getByRole("link", { name: "Öğrenciler", exact: true }).click();
  const form = await draft(page);
  await form.getByLabel("Ad", { exact: true }).fill("Örnek");
  await form.getByLabel("Soyad").fill("Öğrenci");
  await form.getByLabel("Doğum yılı").selectOption("2004");
  await form.getByLabel("Doğum ayı").selectOption("02");
  await form.getByLabel("Doğum günü").selectOption("29");
  let release!: () => void;
  const gate = new Promise<void>((resolve) => (release = resolve));
  await page.route("**/api/students", async (route) => {
    const response = await route.fetch();
    await gate;
    await route.fulfill({ response });
  });
  const send = form.getByRole("button", { name: "Öğrenciyi kaydet" });
  const post = page.waitForRequest("**/api/students");
  await send.click();
  await post;
  try {
    const reverted = page.waitForEvent(
      "framenavigated",
      (f) => new URL(f.url()).pathname === "/ogrenciler",
    );
    await page.evaluate(() => history.back());
    await reverted;
    await page.keyboard.press("Escape");
    await expect(form.getByLabel("Soyad")).toBeDisabled();
  } finally {
    release();
  }
  await expect(form.getByRole("alert")).toContainText("zaten var");
  await attempt(page, "back", false);
  await expect(form.getByLabel("Soyad")).toHaveValue("Öğrenci");
  await attempt(page, "back", true);
  await expect(page).toHaveURL("/");
  await expect(form).toHaveCount(0);
});
