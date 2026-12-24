// YYS:regression
import { test, expect } from "@playwright/test";
import { login } from "./util";

test("Escape yalnız açık menünün odağını geri verir", async ({ page }) => {
  await login(page);
  await page.goto("/ogrenciler");
  const quick = page.getByRole("button", { name: "Hızlı İşlemler" });
  const search = page.getByRole("searchbox", { name: "Öğrenci ara" });
  await quick.click();
  await page.locator(".quick button").first().press("Escape");
  await expect(quick).toBeFocused();
  await expect(quick).toHaveAttribute("aria-expanded", "false");
  await search.fill("20");
  await search.press("Escape");
  await expect(search).toBeFocused();
  await quick.click();
  await page.locator(".quick").getByText("Oda değiştir").click();
  await expect(page.getByRole("dialog")).toBeVisible();
  await page.keyboard.press("Escape");
  await expect(page.getByRole("dialog").getByRole("combobox")).toBeFocused();
  await page.keyboard.press("Escape");
  await expect(page.getByRole("dialog")).toBeHidden();
  await expect(quick).toBeFocused();
});
