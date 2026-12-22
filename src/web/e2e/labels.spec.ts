// YYS:browser
import { test, expect } from "@playwright/test";
import { login } from "./util";

test("M03 • Aynı kısa kod iki odayı bulur, açık adres tek yatağı seçer", async ({
  page,
}) => {
  await login(page);
  async function create(path: string, data: object): Promise<number> {
    const csrf = await (await page.request.get("/api/csrf")).json();
    const response = await page.request.post("/api/" + path, {
      data,
      headers: { "X-CSRF-TOKEN": csrf.token },
    });
    expect(response.ok()).toBe(true);
    return (await response.json()).id;
  }
  const blockId = await create("blocks", {
    code: "A1",
    name: "Etiket denemesi",
  });
  const roomId = await create("rooms", { blockId, number: "01" });
  const bedId = await create("beds", { roomId, code: "02" });
  await page.goto("/odalar");
  const roomSearch = page.getByLabel("Oda ara", { exact: true });
  const rooms = page.locator("tbody .directory-name");
  await roomSearch.fill("A101");
  await expect(rooms).toHaveCount(2);
  await expect(rooms.filter({ hasText: /^A \/ 101$/ })).toHaveCount(1);
  await expect(rooms.filter({ hasText: /^A1 \/ 01$/ })).toHaveCount(1);
  await roomSearch.fill("A1/01/02");
  await expect(rooms).toHaveText(["A1 / 01"]);
  await rooms.click();
  await expect(page).toHaveURL("/odalar/" + roomId);
  await expect(page.locator(".directory-bed-label strong")).toHaveText([
    "A1 / 01 / 02",
  ]);

  await page.getByRole("button", { name: "Hızlı İşlemler" }).click();
  await page
    .locator(".quick")
    .getByText("Oda değiştir", { exact: true })
    .click();
  const dialog = page.getByRole("dialog");
  await dialog.getByPlaceholder("Ad, numara veya yatak").fill("2173");
  await dialog
    .locator(".wf-results button")
    .filter({ hasText: "2173" })
    .click();
  const bedSearch = dialog.getByLabel("Yatak ara");
  const buttons = dialog.locator(".wf-beds button");
  await bedSearch.fill("A101-02");
  await expect(buttons).toHaveCount(2);
  await bedSearch.fill("A / 101 / 02");
  await expect(buttons).toHaveCount(1);
  await expect(buttons.locator("strong")).toHaveText("A / 101 / 02");
  await bedSearch.fill("A1 / 01 / 02");
  await expect(buttons).toHaveCount(1);
  await expect(buttons.locator("strong")).toHaveText("A1 / 01 / 02");
  await buttons.click();
  await expect(dialog.locator(".wf-comparison strong").last()).toHaveText(
    "A1 / 01 / 02",
  );
  const saved = page.waitForResponse((r) => r.url().endsWith("/api/transfer"));
  await dialog
    .getByRole("button", { name: "Oda değiştir", exact: true })
    .click();
  const response = await saved;
  expect(response.ok()).toBe(true);
  expect(response.request().postDataJSON().bedId).toBe(bedId);
  await expect(dialog).toHaveCount(0);
  await page.goto("/odalar/" + roomId);
  await expect(page.locator(".directory-beds")).toContainText("2173");

  await page.goto("/raporlar");
  await page.locator(".op-report select").first().selectOption("3");
  const report = page.locator(".ops-grid");
  await expect(report.locator("thead")).toContainText("Bina");
  const field = report.getByLabel("Listede ara");
  await field.fill("A101");
  await expect(report.locator("tbody tr")).toHaveCount(2);
  await field.fill("A1/01");
  await expect(report.locator("tbody tr")).toHaveCount(1);
  await expect(report.locator("tbody td").nth(0)).toHaveText("A1");
  await expect(report.locator("tbody td").nth(1)).toHaveText("01");
});
