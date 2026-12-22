// YYS:regression
import { expect, test } from "@playwright/test";
import { login } from "./util";

test("Özet tam geçmiş veya yatak listesi indirmeden açılır", async ({ page }) => {
  const broad: string[] = [];
  page.on("request", (request) => {
    const { pathname } = new URL(request.url());
    if (["/api/data", "/api/beds"].includes(pathname)) broad.push(pathname);
  });
  const loaded = page.waitForResponse((r) => new URL(r.url()).pathname === "/api/dashboard");
  await login(page);
  const summary = await (await loaded).json();
  expect(summary.gates.length).toBeLessThanOrEqual(8);
  expect(summary.leaves).toHaveLength(Math.min(summary.pendingLeaves, 4));
  for (const key of ["capacity", "occupied"]) {
    expect(summary.blocks.reduce((n: number, b: Record<string, number>) => n + b[key], 0)).toBe(summary[key]);
  }
  await expect(page.locator(".bar-row")).toHaveCount(summary.blocks.length);
  await page.reload();
  await expect(page.locator(".metrics")).toBeVisible();
  expect(broad).toEqual([]);
});
