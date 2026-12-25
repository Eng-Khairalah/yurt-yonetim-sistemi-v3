// YYS:regression
import { test, expect } from "@playwright/test";
import { login } from "./util";

test("H02 • Başka oturumda izin açılınca yeni önizleme ve yeni onay gerekir", async ({
  page,
  browser,
}) => {
  const writer = await browser.newPage({ baseURL: process.env.YYS_TEST_URL });
  try {
    await login(page);
    await page.keyboard.press("Control+k");
    await page.getByRole("combobox", { name: "Genel arama" }).fill("2014");
    await page.getByRole("option", { name: /2014/ }).click();
    await page
      .getByRole("button", { name: "Barınmayı Sonlandır", exact: true })
      .click();
    const dialog = page.getByRole("dialog");
    const debt = dialog.getByRole("checkbox", { name: /borcun korunacağını/ });
    await debt.check();
    const count = dialog
      .locator(".wf-review div")
      .filter({ hasText: "İptal edilecek izin" })
      .locator("dd");
    const total = Number(await count.textContent());
    const studentId = new URL(page.url()).pathname.split("/").pop();
    const profile = async () =>
      (await page.request.get("/api/students/" + studentId)).json();
    const initial = await profile();
    const start = new Intl.DateTimeFormat("sv-SE", {
      timeZone: "Europe/Istanbul",
    }).format(Date.now() + 8 * 86400000);
    await login(writer);
    const csrf = await (await writer.request.get("/api/csrf")).json();
    const added = await writer.request.post("/api/leaves", {
      headers: { "X-CSRF-TOKEN": csrf.token },
      data: {
        stayId: initial.student.stayId,
        startAt: start + "T08:00:00",
        endAt: start + "T12:00:00",
        reason: "Önizleme deneyi",
      },
    });
    expect(added.status()).toBe(200);
    const { id } = await added.json();
    let sends = 0;
    page.on("request", (r) => {
      if (r.url().endsWith("/api/check-out")) sends++;
    });
    const confirm = dialog.getByRole("button", { name: "Ayrılışı onayla" });
    const stale = page.waitForResponse("**/api/check-out");
    await confirm.click();
    expect((await stale).status()).toBe(409);
    await expect(dialog.getByRole("alert")).toContainText("yeniden onaylayın");
    await expect(count).toHaveText(String(total + 1));
    await expect(dialog.locator(".wf-history")).toContainText("#" + id + " ·");
    await expect(debt).not.toBeChecked();
    await expect(confirm).toBeDisabled();
    expect((await profile()).student).toEqual(initial.student);
    expect(sends).toBe(1);
    await debt.check();
    await confirm.click();
    await expect(dialog).toHaveCount(0);
    await page.reload();
    await expect(page.locator(".directory-overview")).toContainText("Ayrıldı");
    const final = await profile();
    expect(final.student.stayId).toBeNull();
    expect(final.leaves).toContainEqual(
      expect.objectContaining({ id, status: "İptal" }),
    );
    expect(final.student.balance).toBe(initial.student.balance);
    expect(sends).toBe(2);
  } finally {
    await writer.close();
  }
});
