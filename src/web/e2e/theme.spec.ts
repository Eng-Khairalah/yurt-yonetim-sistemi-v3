// YYS:regression
import { test, expect } from "@playwright/test";

test("theme icon changes preference and persists across reload", async ({ page }) => {
  await page.goto("/");
  const trigger = page.getByRole("button", { name: /Görünüm teması:/ });
  await expect(trigger).toBeVisible();
  await trigger.click();
  await page.getByRole("button", { name: "Koyu Tema", exact: true }).click();
  await expect(page.locator("html")).toHaveAttribute("data-theme", "dark");
  await expect(trigger).toHaveAccessibleName("Görünüm teması: Koyu Tema");
  await expect(page.getByRole("group", { name: "Görünüm teması" })).toHaveCount(0);
  await page.reload();
  await expect(page.locator("html")).toHaveAttribute("data-theme", "dark");
  await trigger.click();
  await page.getByRole("button", { name: "Açık Tema", exact: true }).click();
  await expect(page.locator("html")).toHaveAttribute("data-theme", "light");
});

test("system theme follows browser preference on a narrow viewport", async ({ page }) => {
  await page.setViewportSize({ width: 390, height: 844 });
  await page.emulateMedia({ colorScheme: "dark" });
  await page.goto("/");
  const trigger = page.getByRole("button", { name: /Görünüm teması:/ });
  await trigger.click();
  await page.getByRole("button", { name: "Sistem Teması", exact: true }).click();
  await expect(page.locator("html")).toHaveAttribute("data-theme", "dark");
  await page.emulateMedia({ colorScheme: "light" });
  await expect(page.locator("html")).toHaveAttribute("data-theme", "light");
  await expect(trigger).toHaveAccessibleName("Görünüm teması: Sistem Teması");
  await trigger.click();
  await page.keyboard.press("Escape");
  await expect(trigger).toHaveAttribute("aria-expanded", "false");
});
