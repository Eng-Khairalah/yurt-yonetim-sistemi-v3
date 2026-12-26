// YYS:regression
import { portalLink } from "./util";
import { test, expect } from "@playwright/test";
import { login, testAccount } from "./util";
test("Öğrenci talebi ve yönetim yanıtı yenilemeden sonra korunur", async ({
  page,
  browser,
  baseURL,
},info) => {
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
    await portalLink(student, "Oda / Yatak Değişikliği");
    await student.getByRole("button", { name: "Değişiklik iste" }).click();
    const dialog = student.getByRole("dialog");
    const reason = "Yakın oda " + Date.now();
    await dialog.getByLabel("Taşıma türü").selectOption("Binalar Arası");
    await dialog.getByLabel("Hedef bina").selectOption({index:1});
    const eligible=dialog.getByLabel("Hedef oda").locator('option:enabled:not([value=""])').first();
    await dialog.getByLabel("Hedef oda").selectOption((await eligible.getAttribute("value"))!);
    await dialog.getByRole("combobox",{name:"Boş yatak",exact:true}).selectOption({ index: 1 });
    await expect(dialog).toContainText("Seçilen hedef");
    await dialog.getByLabel("Gerekçe").fill(reason);
    await student.screenshot({path:info.outputPath("hedef.png")});
    await dialog.getByRole("button", { name: "Gönder" }).click();
    const item = student.locator("article").filter({ hasText: reason });
    await expect(item).toContainText("Bekliyor");
    await page.getByRole("link", { name: "Taşıma Talepleri" }).click();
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
