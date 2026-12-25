// YYS:browser
import { expect, test, type Locator, type Page } from "@playwright/test";
import { login } from "./util";

const dialog = (page: Page) => page.getByRole("dialog");
const button = (where: Page | Locator, name: string) =>
  where.getByRole("button", { name, exact: true });
const history = (page: Page, name: string) =>
  page
    .locator("main section")
    .filter({ has: page.getByRole("heading", { name, exact: true }) });

// Tarayıcının gönderdiği gerçek isteği izle. Yanıtın veya isteğin içeriğini değiştirme.
async function submit(
  page: Page,
  path: string,
  label: string,
  action: "enter" | "double" | "click" = "click",
  status = 200,
) {
  const send = button(dialog(page), label);
  await expect(send).toBeEnabled();
  const reply = page.waitForResponse(
    (response) =>
      new URL(response.url()).pathname === "/api/" + path &&
      response.request().method() === "POST",
  );
  if (action === "enter") await send.press("Enter");
  else if (action === "double") await send.dblclick();
  else await send.click();
  const response = await reply;
  expect(response.status(), path).toBe(status);
  const body = await response.json();
  if (status === 200) {
    expect(body.id).toBeGreaterThan(0);
    await expect(dialog(page)).toHaveCount(0);
  } else await expect(dialog(page).getByRole("alert")).toBeVisible();
  return body;
}

async function selectBed(page: Page, label: string) {
  await button(page.getByRole("main"), "Yatak ata").click();
  const form = dialog(page);
  await expect(form).toContainText("Şule Işık");
  const submitButton = button(form, "Yatak ata");
  await expect(submitButton).toBeDisabled();
  await form.getByLabel("Yatak ara").fill("F124");
  const choice = button(form, label + " · Boş");
  await choice.click();
  await expect(choice).toHaveAttribute("aria-pressed", "true");
  await expect(submitButton).toBeEnabled();
}

test("UI01, LV01 ve OUT01 • İki sekme, geçici çıkış, izin, kesin ayrılış ve yeniden giriş", async ({
  page,
  context,
}) => {
  test.setTimeout(150_000);
  await login(page, "admin");
  const overview = page.locator(".directory-overview");
  const form = dialog(page);
  let entries = 0;
  page.on("request", (request) => {
    if (
      request.method() === "POST" &&
      new URL(request.url()).pathname === "/api/check-in"
    )
      entries++;
  });
  let firstStay = 0;
  await test.step("UI01 • Öğrenciyi bul, geri dön ve aynı kaydı iki sekmede aç", async () => {
    await page.goto("/ogrenciler");
    const search = page.getByRole("searchbox", { name: "Öğrenci ara" });
    await search.fill("١٠٤٥");
    await expect(page.locator(".directory-meta [role=status]")).toHaveText(
      "1 öğrenci",
    );
    const profile = page.getByRole("link", { name: "Şule Işık", exact: true });
    await profile.click();
    await expect(overview).toContainText("Atanmadı");
    await page.goBack();
    await expect(search).toHaveValue("1045");
    await profile.click();
    await expect(overview).toContainText("Atanmadı");
    const other = await context.newPage();
    try {
      await other.goto(page.url());
      await selectBed(other, "F / 124 / 02");
      await selectBed(page, "F / 124 / 01");
      expect(entries).toBe(0);
      firstStay = (await submit(page, "check-in", "Yatak ata", "double")).id;
      await expect(overview).toContainText("F / 124 / 01");
      expect(entries).toBe(1);
      const stale = await submit(other, "check-in", "Yatak ata", "click", 409);
      expect(stale.code).toBe("conflict");
      await expect(dialog(other)).toContainText("Şule Işık");
      await expect(button(dialog(other), "F / 124 / 02 · Boş")).toHaveAttribute(
        "aria-pressed",
        "true",
      );
      other.once("dialog", (d) => d.accept());
      await button(dialog(other), "Vazgeç").click();
      await expect(dialog(other)).toHaveCount(0);
    } finally {
      await other.close();
    }
    await page.reload();
    await expect(overview).toContainText("F / 124 / 01");
    await expect(
      history(page, "Yatak geçmişi").locator("tbody tr"),
    ).toHaveCount(1);
    await expect(history(page, "Konaklamalar").locator("tbody tr")).toHaveCount(
      1,
    );
  });

  await test.step("LV01 • Geçici çıkış ve giriş yatağı korur", async () => {
    for (const [movement, state] of [
      ["Çıkış", "Geçici çıkış"],
      ["Giriş", "Yurtta"],
    ]) {
      await button(page, "Hareket ekle").click();
      await expect(form.locator("dd").last()).toHaveText(movement);
      await submit(page, "gate", "Geçişi kaydet", "enter");
      await expect(overview).toContainText(state);
      await expect(overview).toContainText("F / 124 / 01");
    }
    await expect(
      history(page, "Geçici giriş ve çıkışlar").locator("tbody tr"),
    ).toHaveCount(2);
  });

  await test.step("LV01 • Taslak silme ve yeni iznin onay süreci", async () => {
    const future = (days: number) =>
      new Date(Date.now() + days * 86400000).toISOString().slice(0, 10);
    const reason = "Deneme öğrenci gezisi";
    const profileUrl = page.url();
    for (const remove of [true, false]) {
      await button(page, "İzin talebi oluştur").click();
      await form.getByLabel("Başlangıç",{exact:true}).fill(future(3) + "T09:00");
      await form.getByLabel("Bitiş",{exact:true}).fill(future(4) + "T18:00");
      await form.getByLabel("İzin gerekçesi").fill(reason);
      await submit(page, "leaves", "Taslak Olarak Kaydet");
      await expect(history(page, "İzinler")).toContainText("Taslak");
      await page.goto("/izinler");
      await page
        .getByRole("searchbox", { name: "Öğrenci adı veya numarası" })
        .fill("1045");
      const request = page.getByRole("row").filter({ hasText: reason });
      await expect(request).toContainText("Şule Işık");
      if (remove) {
        await button(request, "Taslağı sil").click();
        await submit(page, "delete-draft", "Taslağı sil");
        await expect(request).toHaveCount(0);
      } else {
        for (const [action, next] of [
          ["Onaya gönder", "Bekliyor"],
          ["Onayla", "Onaylandı"],
        ]) {
          await button(request, action).click();
          await expect(form).toContainText("→ " + next);
          await submit(page, "decide", "Kararı kaydet");
          await expect(request).toContainText(next);
        }
        await expect(button(request, "Taslağı sil")).toHaveCount(0);
      }
      await page.goto(profileUrl);
      await expect(overview).toContainText("F / 124 / 01");
    }
    await expect(history(page, "İzinler")).toContainText("Onaylandı");
  });

  await test.step("OUT01 • Borç onayı, izin iptali ve yeni konaklama", async () => {
    await button(page, "Ücret ekle").click();
    const month = await form.locator("input[name=period]").inputValue();
    await form.getByLabel("Son ödeme tarihi",{exact:true}).fill(month + "-28");
    await form.getByLabel("Tutar (₺)").fill("٢٥٫٥٠");
    await expect(form.getByLabel("Tutar (₺)")).toHaveValue("25,50");
    await submit(page, "charges", "Ücret oluştur");
    await expect(overview).toContainText("25,50");
    await button(page, "Barınmayı Sonlandır").click();
    await expect(form).toContainText("F / 124 / 01");
    await expect(
      form
        .locator("div")
        .filter({ has: page.getByText("İptal edilecek izin", { exact: true }) })
        .last()
        .locator("dd"),
    ).toHaveText("1");
    await expect(button(form, "Ayrılışı onayla")).toBeDisabled();
    await form
      .getByRole("checkbox", { name: /25,50.*borcun korunacağını/ })
      .check();
    const closed = await submit(page, "check-out", "Ayrılışı onayla");
    expect(closed.id).toBe(firstStay);
    await expect(overview).toContainText("Atanmadı");
    await expect(overview).toContainText("Ayrıldı");
    await expect(overview).toContainText("25,50");
    await expect(history(page, "İzinler")).toContainText("İptal");
    await expect(page.getByRole("main")).toHaveAttribute("aria-busy", "false");
    await selectBed(page, "F / 124 / 02");
    await expect(button(form, "F / 124 / 01 · Boş")).toBeEnabled();
    const opened = await submit(page, "check-in", "Yatak ata", "enter");
    expect(opened.id).not.toBe(firstStay);
    expect(entries).toBe(2);
    await expect(overview).toContainText("F / 124 / 02");
    await page.reload();
    await expect(overview).toContainText("F / 124 / 02");
    await expect(overview).toContainText("25,50");
    const stays = history(page, "Konaklamalar").locator("tbody tr");
    await expect(stays).toHaveCount(2);
    await expect(stays.filter({ hasText: "Devam ediyor" })).toContainText(
      "0,00",
    );
    await expect(stays.filter({ hasText: "25,50" })).toHaveCount(1);
    await expect(
      history(page, "Yatak geçmişi").locator("tbody tr"),
    ).toHaveCount(2);
  });
});

test("HR01 • Görevsiz personel, çakışan ve bitişik vardiyalar", async ({
  page,
}) => {
  test.setTimeout(60_000);
  await login(page, "admin");
  await page.goto("/personel");
  const filter = page.getByLabel("Kayıt filtresi");
  const staff = page.getByRole("row").filter({ hasText: "P01" });
  await filter.selectOption("idle");
  await expect(page.locator("tbody tr")).toHaveCount(1);
  const idle = page.getByRole("row").filter({ hasText: "P03" });
  await expect(idle).toContainText("Selin Aksoy");
  await expect(idle.getByRole("cell").nth(2)).toHaveText("0");
  await filter.selectOption("assigned");
  await expect(staff.getByRole("cell").nth(2)).toHaveText("1");
  await button(staff, "Görev ata").click();
  const form = dialog(page);
  await expect(
    form.locator("select[name=staffId] option:checked"),
  ).toContainText("Elif Aydın");
  await form
    .getByLabel("Görev", { exact: true })
    .selectOption({ label: "Kat denetimi" });
  await form.getByLabel("Başlangıç",{exact:true}).fill("2026-10-14T11:59");
  await form.getByLabel("Bitiş",{exact:true}).fill("2026-10-14T14:00");
  const conflict = await submit(page, "assignments", "Görev ata", "click", 409);
  expect(conflict.code).toBe("overlap");
  await expect(form.getByLabel("Bitiş",{exact:true})).toHaveValue("14.10.2026 14:00");
  await form.getByLabel("Başlangıç",{exact:true}).fill("2026-10-14T12:00");
  await submit(page, "assignments", "Görev ata");
  await expect(staff.getByRole("cell").nth(2)).toHaveText("2");
  await page.getByRole("tab",{name:"Görev çizelgesi"}).click();
  const shifts = page.getByRole("row").filter({ hasText: "Elif Aydın" });
  await expect(shifts).toHaveCount(2);
  await expect(shifts.filter({ hasText: "14:00" })).toContainText(
    "Kat denetimi",
  );
});
