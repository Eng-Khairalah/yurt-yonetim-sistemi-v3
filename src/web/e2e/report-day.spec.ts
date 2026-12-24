// YYS:regression
import { expect, test, type Page } from "@playwright/test";
import { login } from "./util";

type Calendar = { asOf: string; blocks: { code: string; id: number }[] };
async function clock(page: Page) {
  const r = await page.request.get("/api/data");
  expect(r.status()).toBe(200);
  const data: Calendar = await r.json();
  const today = data.asOf.slice(0, 10);
  const day = (offset: number) => {
    const date = new Date(today + "T12:00:00Z");
    date.setUTCDate(date.getUTCDate() + offset);
    return date.toISOString().slice(0, 10);
  };
  const block = String(data.blocks.find((b) => b.code === "A")!.id);
  return { today, yesterday: day(-1), tomorrow: day(1), block };
}

const trDay = (iso:string) => iso.split("-").reverse().join(".");
const field = (page: Page) =>
  page.locator(".op-report").getByLabel("Gün", { exact: true });

function report(page: Page, day: string, block: string) {
  return page.waitForResponse((response) => {
    const url = new URL(response.url());
    return (
      url.pathname === "/api/report" &&
      url.searchParams.get("asOf") === day &&
      url.searchParams.get("blockId") === block &&
      response.status() === 200
    );
  });
}

test.use({ timezoneId: "America/Los_Angeles", locale: "ar-SA" });

test("M06 • İstanbul günü, gelecek gün reddi ve bağlantıda bina filtresi", async ({
  page,
}) => {
  await login(page);
  const { today, yesterday, tomorrow, block } = await clock(page);
  const requests: string[] = [];
  page.on("request", (request) => {
    const url = new URL(request.url());
    if (url.pathname === "/api/report")
      requests.push(url.searchParams.get("asOf") ?? "");
  });
  const initial = report(page, today, block);
  await page.goto("/raporlar?blockId=" + block);
  await initial;
  const input = field(page);
  await expect(input).toHaveAttribute("max", today);
  await expect(input).toHaveValue(trDay(today));
  await expect(page.locator(".op-report").getByLabel("Bina")).toHaveValue(
    block,
  );
  const previous = report(page, yesterday, block);
  await input.fill(yesterday);
  await previous;
  await expect(input).toHaveValue(trDay(yesterday));
  expect(new URL(page.url()).searchParams.get("asOf")).toBe(yesterday);
  const reload = report(page, yesterday, block);
  await page.reload();
  await reload;
  await expect(input).toHaveValue(trDay(yesterday));
  await expect(page.locator(".op-report").getByLabel("Bina")).toHaveValue(
    block,
  );
  await input.fill(tomorrow);
  await expect(input).toHaveAttribute("aria-invalid", "true");
  await expect(page.getByRole("alert")).toContainText(
    "İstanbul saatine göre bugün veya daha eski bir gün seçin.",
  );
  await expect(page.locator("main tbody")).toHaveCount(0);
  await input.fill("");
  await expect(page.getByRole("alert")).toContainText(
    "Geçerli bir rapor günü seçin.",
  );
  const now = report(page, today, block);
  await input.fill(today);
  await now;
  await expect(page.locator("main tbody tr").first()).toBeVisible();
  expect(requests).not.toContain(tomorrow);
  expect(requests).not.toContain("");
  const future = await page.request.get("/api/report?asOf=" + tomorrow);
  expect(future.status()).toBe(400);
  expect((await future.json()).code).toBe("report_day");
});

// Sadece ilk saat örneğini İstanbul'da bir önceki günün sonuna taşı.
// Sonraki saat, rapor yanıtları ve bina verileri gerçek sunucudan gelir.
test("M06 • Açık raporda İstanbul gece yarısı ve yeni varsayılan gün", async ({
  page,
}) => {
  await login(page);
  const { today, yesterday, block } = await clock(page);
  await page.route(
    "**/api/dashboard",
    async (route) => {
      const response = await route.fetch();
      const data = await response.json();
      await route.fulfill({
        response,
        json: { ...data, asOf: yesterday + "T23:59:56.000" },
      });
    },
    { times: 1 },
  );
  const before = report(page, yesterday, block);
  const after = report(page, today, block);
  await page.goto("/raporlar?blockId=" + block);
  await before;
  await expect(field(page)).toHaveValue(trDay(yesterday));
  await expect(field(page)).toHaveAttribute("max", yesterday);
  await after;
  await expect(field(page)).toHaveValue(trDay(today));
  await expect(field(page)).toHaveAttribute("max", today);
  await expect(page.locator(".op-report").getByLabel("Bina")).toHaveValue(
    block,
  );
  expect(new URL(page.url()).searchParams.has("asOf")).toBe(false);
});
