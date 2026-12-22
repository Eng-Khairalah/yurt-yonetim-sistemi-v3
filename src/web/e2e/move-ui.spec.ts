// YYS:regression
import { test, expect } from "@playwright/test";
import { login, testAccount } from "./util";
test("Öğrenci talebi ve yönetim yanıtı yenilemeden sonra korunur", async ({
  page,
  browser,
  baseURL,
}) => {
  await login(page);
  const student = await browser.newPage({
    baseURL,
    viewport: { width: 390, height: 850 },
  });
  try {
    const user = testAccount("ogrenci");
    await student.goto("/");
    await student.locator("[name=username]").fill(user.username);
    await student.locator("[name=password]").fill(user.password);
    await student.getByRole("button", { name: "Giriş yap" }).click();
    await student
      .locator("main")
      .getByRole("link", { name: "Oda / Yatak Değişikliği" })
      .click();
    await student.getByRole("button", { name: "Değişiklik iste" }).click();
    const dialog = student.getByRole("dialog");
    const reason = "Yakın oda " + Date.now();
    await dialog.getByLabel("Boş yatak").selectOption({ index: 1 });
    await dialog.getByLabel("Gerekçe").fill(reason);
    await dialog.getByRole("button", { name: "Gönder" }).click();
    const item = student.locator("article").filter({ hasText: reason });
    await expect(item).toContainText("Bekliyor");
    await page.getByRole("link", { name: "Taşıma talepleri" }).click();
    await page
      .locator("article")
      .filter({ hasText: reason })
      .getByRole("button", { name: "Reddet" })
      .click();
    await page.getByLabel("Gerekçe").fill("Bakım planı nedeniyle uygun değil.");
    await page.getByRole("button", { name: "İşlemi doğrula" }).click();
    await expect(page.locator("main")).toContainText(
      "Talep sonucu kaydedildi.",
    );
    await student.reload();
    await expect(item).toContainText("Reddedildi");
    await expect(item).toContainText("Bakım planı nedeniyle uygun değil.");
    await expect(item.getByRole("button")).toHaveCount(0);
    expect(
      await student.evaluate(
        () => document.documentElement.scrollWidth <= innerWidth,
      ),
    ).toBe(true);
  } finally {
    await student.close();
  }
});
