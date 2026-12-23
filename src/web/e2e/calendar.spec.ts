// YYS:regression
import { expect, test } from "@playwright/test";
import { login } from "./util";
for (const locale of ["ar-SA", "ar-YE", "tr-TR", "en-US"])
  test.describe(locale, () => {
    test.use({
      locale,
      timezoneId: "America/Los_Angeles",
      viewport: { width: 360, height: 800 },
      hasTouch: true,
    });
    test("Türkçe takvim, klavye, dokunma ve iç iletişim kutusu", async ({
      page,
    }) => {
      await login(page);
      await page.goto("/personel");
      await page
        .getByRole("main")
        .getByRole("button", { name: "Görev ata", exact: true })
        .first()
        .click();
      const form = page.locator("dialog[open]").first();
      const field = form.getByLabel("Başlangıç", { exact: true });
      await expect(field).toHaveValue("");
      await field.focus();
      await expect(field).toBeFocused();
      await field.fill("٣١.٠٢.٢٠٢٧ ١٣:٣٠");
      await field.blur();
      await expect(field).toHaveAttribute("aria-invalid", "true");
      await field.fill("۲۸.٠٢.٢٠٢٤ ١٣:٣٠");
      await expect(field).toHaveValue("28.02.2024 13:30");
      const trigger = form.getByRole("button", {
        name: "Takvimi aç · başlangıç",
      });
      await trigger.tap();
      const picker = page.locator("dialog.calendar-picker");
      await expect(picker.locator("abbr").first()).toHaveText("Pzt");
      await expect(picker.locator("abbr").first()).toHaveAttribute(
        "title",
        "Pazartesi",
      );
      expect(await picker.evaluate((e) => e.scrollWidth <= e.clientWidth)).toBe(
        true,
      );
      await page.keyboard.press("ArrowRight");
      await expect(
        picker.getByRole("button", { name: "29.02.2024" }),
      ).toBeFocused();
      await page.keyboard.press("Escape");
      await expect(picker).toHaveCount(0);
      await expect(form).toBeVisible();
      await expect(trigger).toBeFocused();
      await trigger.click();
      await picker.getByRole("button", { name: "29.02.2024" }).tap();
      await picker.getByLabel("Saat (24 saat)").fill("١٧:٤٥");
      await picker.getByRole("button", { name: "Seç", exact: true }).tap();
      await expect(field).toHaveValue("29.02.2024 17:45");
      await expect(form.locator("[name=startAt]")).toHaveValue(
        "2024-02-29T17:45",
      );
      await trigger.click();
      await expect(
        picker.getByLabel("Takvim ayı").locator("option:checked"),
      ).toHaveText("Şubat");
      await expect(picker.getByLabel("Saat (24 saat)")).toHaveValue("17:45");
      await picker.getByRole("button", { name: "Sonraki ay" }).click();
      await expect(
        picker.getByLabel("Takvim ayı").locator("option:checked"),
      ).toHaveText("Mart");
      await expect(picker).not.toContainText(/[٠-٩۰-۹]/);
      await page.keyboard.press("Escape");
      await expect(field).toHaveValue("29.02.2024 17:45");
      await form.getByLabel("Bitiş", { exact: true }).fill("29.02.2024 16:00");
      await form.getByLabel("Bitiş", { exact: true }).blur();
      await expect(form.getByRole("alert")).toContainText(
        "Bitiş başlangıçtan sonra olmalıdır.",
      );
      await expect(
        form.getByRole("button", { name: "Görev ata", exact: true }),
      ).toBeDisabled();
      await expect(form).toBeVisible();
    });
  });
