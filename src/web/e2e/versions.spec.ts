// YYS:regression
import { expect, test, type Page } from "@playwright/test";
import { login } from "./util";

const editors = [
  { path: "blocks", title: "Yeni bina", code: "M02B", name: "Sedir" },
  { path: "staff", title: "Personel ekle", code: "M02P", name: "Aslı Kaya" },
  { path: "duties", title: "Görev tanımla", code: "", name: "M02 gözetimi" },
] as const;

type Editor = (typeof editors)[number];
type Entry = { id: number; name: string; version: string; code?: string };
const form = (page: Page) => page.getByRole("dialog");
const nameField = (page: Page) => form(page).locator("input[name=name]");
const submit = (page: Page) => form(page).locator("button[type=submit]");
const route = (item: Editor) =>
  item.path === "blocks" ? "/odalar" : "/personel";

async function write(page: Page, item: Editor, name: string, status = 200) {
  await nameField(page).fill(name);
  const reply = page.waitForResponse(
    (r) =>
      r.request().method() === "POST" &&
      new URL(r.url()).pathname === "/api/" + item.path,
  );
  await submit(page).click();
  const response = await reply;
  expect(response.status()).toBe(status);
  const body = await response.json();
  if (status === 200) {
    expect(body.id).toBeGreaterThan(0);
    await expect(form(page)).toHaveCount(0);
  } else {
    expect(body.code).toBe("stale");
    await expect(form(page).getByRole("alert")).toContainText("Kayıt değişti");
    await expect(nameField(page)).toHaveValue(name);
    await expect(submit(page)).toBeDisabled();
  }
  return { id: body.id as number, sent: response.request().postDataJSON() };
}

async function read(page: Page, item: Editor, id: number) {
  const response = await page.request.get("/api/data");
  expect(response.status()).toBe(200);
  const rows: Entry[] = (await response.json())[item.path];
  const current = rows.find((entry) => entry.id === id);
  expect(current?.version).toMatch(/^[A-Za-z0-9+/]{11}=$/);
  return current!;
}

async function edit(page: Page, item: Editor, id: number, name: string) {
  await page.goto(route(item));
  if (item.path === "blocks") {
    await page
      .getByRole("combobox", { name: "Bina", exact: true })
      .selectOption(String(id));
    await page.getByRole("button", { name: "Binayı düzenle" }).click();
  } else {
    if (item.path === "duties")
      await page.getByText("Görev tanımları", { exact: true }).first().click();
    const record = page
      .getByRole("row")
      .filter({ has: page.getByText(name, { exact: true }) });
    await record.getByRole("button", { name: "Düzenle", exact: true }).click();
  }
  await expect(nameField(page)).toHaveValue(name);
}

for (const item of editors) {
  test(
    "M02 • " + item.title + " kaydında eski sürüm ve güvenli yeniden yükleme",
    async ({ page, browser, baseURL }) => {
      const context = await browser.newContext({ baseURL, locale: "tr-TR" });
      try {
        const other = await context.newPage();
        await Promise.all([login(page), login(other)]);
        await page.goto(route(item));
        if (item.path === "blocks")
          await page.getByRole("button", { name: "Ekle", exact: true }).click();
        await page
          .getByRole("button", { name: item.title, exact: true })
          .click();
        if (item.code)
          await form(page).locator("input[name=code]").fill(item.code);
        const created = await write(page, item, item.name);
        expect(created.sent.version).toBeUndefined();
        const { id } = created;
        const first = await read(page, item, id);
        expect(first.name).toBe(item.name);
        await Promise.all(
          [page, other].map((p) => edit(p, item, id, item.name)),
        );

        const accepted = item.name + " Bir";
        const rejected = item.name + " İki";
        const final = item.name + " Son";
        await nameField(other).fill(rejected);
        const winner = await write(page, item, accepted);
        expect(winner.sent).toMatchObject({ id, version: first.version });
        const changed = await read(page, item, id);
        expect(changed.name).toBe(accepted);
        expect(changed.version).not.toBe(first.version);

        const loser = await write(other, item, rejected, 409);
        expect(loser.sent).toMatchObject({ id, version: first.version });
        expect(await read(other, item, id)).toEqual(changed);
        const panel = form(other).getByRole("region", {
          name: "Sunucudaki kayıt",
        });
        await expect(panel).toContainText(accepted);
        if (item.code) await expect(panel).toContainText(item.code);
        const reload = panel.getByRole("button", {
          name: "Güncel kaydı yükle",
        });
        other.once("dialog", (confirmation) => confirmation.dismiss());
        await reload.click();
        await expect(nameField(other)).toHaveValue(rejected);
        await expect(submit(other)).toBeDisabled();
        other.once("dialog", (confirmation) => confirmation.accept());
        await reload.click();
        await expect(panel).toHaveCount(0);
        await expect(nameField(other)).toHaveValue(accepted);

        const reconciled = await write(other, item, final);
        expect(reconciled.sent).toMatchObject({ id, version: changed.version });
        const saved = await read(page, item, id);
        expect(saved.name).toBe(final);
        expect(saved.version).not.toBe(changed.version);
        await page.reload();
        await edit(page, item, id, final);
      } finally {
        await context.close();
      }
    },
  );
}
