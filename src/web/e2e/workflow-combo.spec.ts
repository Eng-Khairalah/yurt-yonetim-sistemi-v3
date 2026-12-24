// YYS:regression
import { test, expect } from "@playwright/test";
import { login } from "./util";

test("Öğrenci araması klavye ve boş sonuç", async ({ page }) => {
  await login(page);
  await page.getByRole("button", { name: "Hızlı İşlemler" }).click();
  await page.locator(".quick").getByText("Oda değiştir").click();
  const modal = page.getByRole("dialog");
  const input = modal.getByRole("combobox", { name: "Öğrenci ara" });
  const list = modal.getByRole("listbox");
  await expect(list).toBeVisible();
  await expect(input).toBeFocused();
  await expect(input).toHaveAttribute(
    "aria-controls",
    (await list.getAttribute("id"))!,
  );
  const check = async (n: number) => {
    const item = list.getByRole("option").nth(n);
    await expect(item).toHaveAttribute("aria-selected", "true");
    await expect(input).toHaveAttribute(
      "aria-activedescendant",
      (await item.getAttribute("id"))!,
    );
    await expect(input).toBeFocused();
  };
  await check(0);
  await input.press("ArrowDown");
  await check(1);
  await input.press("ArrowUp");
  await check(0);
  await input.press("Escape");
  await expect(input).toBeFocused();
  await expect(input).toHaveAttribute("aria-expanded", "false");
  await expect(list).toBeHidden();
  await input.fill("zzzbulunmaz");
  await expect(modal.getByText(/Eşleşme bulunamadı/)).toBeVisible();
  await expect(input).not.toHaveAttribute("aria-activedescendant");
  await input.fill("");
  await expect(input).toHaveAttribute("aria-expanded", "true");
  await input.press("ArrowDown");
  await check(1);
  const number = await list.locator("small").nth(1).innerText();
  await input.press("Enter");
  await expect(modal.locator(".wf-person")).toContainText(number);
});
