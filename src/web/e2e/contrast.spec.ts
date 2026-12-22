// YYS:browser
import { expect, test } from "@playwright/test";
import { login } from "./util";

function luminance(color: string) {
  const [r, g, b] = color
    .match(/\d+/g)!
    .map(Number)
    .map((c) => c / 255)
    .map((c) => (c <= 0.04045 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4));
  return r * 0.2126 + g * 0.7152 + b * 0.0722;
}
test("Alan sınırı ve ipucunun hesaplanan renkleri", async ({ page }) => {
  await login(page);
  await page.goto("/ogrenciler");
  const field = page.getByRole("searchbox", { name: "Öğrenci ara" });
  await expect(field).toBeVisible();
  const { border, placeholder, bg, canvas, opacity } = await field.evaluate(
    (el) => ({
      border: getComputedStyle(el).borderTopColor,
      placeholder: getComputedStyle(el, "::placeholder").color,
      opacity: getComputedStyle(el, "::placeholder").opacity,
      bg: getComputedStyle(el).backgroundColor,
      canvas: getComputedStyle(document.documentElement).backgroundColor,
    }),
  );
  expect(opacity).toBe("1");
  for (const [fg, back, min] of [
    [border, bg, 3],
    [border, canvas, 3],
    [placeholder, bg, 4.5],
  ] as const) {
    const ratio = (luminance(back) + 0.05) / (luminance(fg) + 0.05);
    console.log(fg, back, ratio.toFixed(2));
    expect(ratio).toBeGreaterThanOrEqual(min);
  }
});
