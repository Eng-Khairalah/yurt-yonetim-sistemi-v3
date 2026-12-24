// YYS:regression
import { test, expect, type Page } from "@playwright/test";
import { randomUUID } from "node:crypto";
import { login } from "./util";

async function setup(page: Page) {
  await login(page);
  const ctx = page.request;
  const headers = {
    "X-CSRF-TOKEN": (await (await ctx.get("/api/csrf")).json()).token,
  };
  const post = async (path: string, data: object) => {
    const result = await ctx.post("/api/" + path, { headers, data });
    expect(result.status(), path).toBe(200);
    return result.json();
  };
  const read = async () => (await ctx.get("/api/data")).json();
  const submit = async (path: string, label: string) => {
    const response = page.waitForResponse("**/api/" + path);
    await page
      .getByRole("dialog")
      .getByRole("button", { name: label, exact: true })
      .click();
    expect((await response).status()).toBe(200);
    await expect(page.getByRole("dialog")).toHaveCount(0);
    await page.reload();
  };
  return { post, read, submit };
}
test("M14 • İptal edilen makbuz korunur ve bakiye geri yüklenir", async ({
  page,
}) => {
  const { read, post, submit } = await setup(page);
  const current = (await read()).charges.find(
    (c: { studentNumber: string; balance: number }) =>
      c.studentNumber === "1044" && c.balance > 1,
  );
  const data = {
    chargeId: current.chargeId,
    amount: "1.00",
    requestKey: randomUUID(),
  };
  await post("payment-intents", data);
  const { id } = await post("payments", data);
  await post("payment-intents/" + data.requestKey + "/acknowledge", {});
  const balance = async () =>
    (await read()).charges.find(
      (c: { chargeId: number }) => c.chargeId === current.chargeId,
    ).balance;
  expect(await balance()).toBe(current.balance - 1);
  await page.goto("/odemeler");
  const list = async () => {
    await page.getByRole("tab", { name: "Ödemeler", exact: true }).click();
    await page
      .getByRole("searchbox", { name: "Öğrenci adı veya numarası" })
      .fill("1044");
    return page
      .getByRole("row")
      .filter({
        has: page.getByRole("button", { name: "Makbuz #" + id, exact: true }),
      });
  };
  await (await list()).getByText("İptal et").click();
  const reason = "Hatalı tutar " + id;
  await page.getByLabel("İptal gerekçesi").fill(reason);
  await submit("reverse", "İptali onayla");
  const row = await list();
  await expect(row).toContainText(reason);
  await expect(row.getByText("İptal et")).toHaveCount(0);
  await row.getByRole("button",{name:"Makbuz #"+id,exact:true}).click();
  await expect(page.getByRole("dialog")).toContainText("İptal edildi");
  await page.keyboard.press("Escape");
  expect(await balance()).toBe(current.balance);
  const receipt = (await read()).payments.filter(
    (r: { id: number }) => r.id === id,
  );
  expect(receipt).toHaveLength(1);
  expect(receipt[0].reversalId).toBeGreaterThan(0);
});
test("M14 • Bekleyen izin reddi ve onaylanmış izin iptali kalıcıdır", async ({
  page,
}) => {
  const { read, post, submit } = await setup(page);
  const { stayId } = (await read()).charges.find(
    (c: { studentNumber: string }) => c.studentNumber === "1042",
  );
  for (const cancel of [false, true]) {
    const day = new Date(Date.now() + (cancel ? 72 : 71) * 86400000)
      .toISOString()
      .slice(0, 10);
    const reason = "M14 " + Date.now();
    const { id } = await post("leaves", {
      stayId,
      reason,
      startAt: day + "T09:00",
      endAt: day + "T17:00",
    });
    await page.goto("/izinler");
    const find = async () => {
      await page
        .getByRole("searchbox", { name: "Öğrenci adı veya numarası" })
        .fill("1042");
      return page.getByRole("row").filter({ hasText: reason });
    };
    for (const action of cancel
      ? ["Onaya gönder", "Onayla", "İptal et"]
      : ["Onaya gönder", "Reddet"]) {
      await (
        await find()
      )
        .getByRole("button", { name: action, exact: true })
        .click();
      if (action === "Reddet") {
        await expect(page.getByRole("button",{name:"Kararı kaydet"})).toBeDisabled();
        await page.getByLabel("Ret gerekçesi").fill("Belge eksik");
      }
      await submit("decide", "Kararı kaydet");
    }
    const status = cancel ? "İptal" : "Reddedildi";
    await expect(await find()).toContainText(status);
    if (!cancel) await expect(await find()).toContainText("Belge eksik");
    expect(
      (await read()).leaves.find((r: { id: number }) => r.id === id).status,
    ).toBe(status);
  }
});
