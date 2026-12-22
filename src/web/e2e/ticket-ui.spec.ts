// YYS:regression
import { test, expect } from "@playwright/test";
import { login, testAccount } from "./util";
test("Bina müdürü hakkında özel başvuru ve çözüm geçmişi", async ({
  page,
  browser,
  baseURL,
}) => {
  await login(page);
  const p = await browser.newPage({
    baseURL,
    viewport: { width: 390, height: 850 },
  });
  try {
    const user = testAccount("ogrenci");
    await p.goto("/");
    await p.locator("[name=username]").fill(user.username);
    await p.locator("[name=password]").fill(user.password);
    await p.getByRole("button", { name: "Giriş yap" }).click();
    await p
      .locator("main")
      .getByRole("link", { name: "Şikâyet ve Önerilerim" })
      .click();
    await p.getByRole("button", { name: "Yeni başvuru" }).click();
    const dialog = p.getByRole("dialog");
    const title = "Özel görüşme " + Date.now();
    await dialog.getByLabel("Kategori").selectOption("Bina müdürü");
    await dialog.getByLabel("Konu").fill(title);
    await dialog
      .getByLabel("Açıklama")
      .fill("Yurt müdürüyle görüşmek istiyorum.");
    await dialog.getByRole("button", { name: "Gönder" }).click();
    const entry = p.locator("article").filter({ hasText: title });
    await expect(entry).toContainText("Alındı");
    await page.getByRole("link", { name: "Özel başvurular" }).click();
    const office = page.locator("article").filter({ hasText: title });
    for (const status of ["İşlemde", "Çözüldü", "Kapandı"]) {
      await office.getByRole("button", { name: "Yanıtla" }).click();
      const reply = page.getByRole("dialog");
      await reply.getByLabel("Durum").selectOption(status);
      await reply.getByLabel("Öğrenciye yanıt").fill("Görüşme · " + status);
      await reply.getByRole("button", { name: "Gönder" }).click();
      await expect(office).toContainText("Görüşme · " + status);
    }
    await p.reload();
    await expect(entry.locator("li")).toHaveCount(4);
    await expect(entry).toContainText("Görüşme · Kapandı");
  } finally {
    await p.close();
  }
});
