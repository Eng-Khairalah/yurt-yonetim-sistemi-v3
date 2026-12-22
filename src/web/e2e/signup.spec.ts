// YYS:browser
import { expect, test } from "@playwright/test";
import { login } from "./util";

test("UI01 • Öğrenci kaydı, düzenleme ve profilden ilk yerleşim", async ({
  page,
}) => {
  await login(page, "operasyon");
  await page.getByRole("link", { name: "Öğrenciler", exact: true }).click();
  const main = page.getByRole("main");
  const form = page.getByRole("dialog");
  const number = form.getByLabel("Öğrenci numarası");
  const create = form.getByRole("button", { name: "Öğrenciyi kaydet" });
  const saveResult = () =>
    page.waitForResponse(
      (r) =>
        new URL(r.url()).pathname === "/api/students" &&
        r.request().method() === "POST",
    );

  await main.getByRole("button", { name: "Yeni öğrenci" }).click();
  await number.fill("١٠٤٢");
  await expect(number).toHaveValue("1042");
  await form.getByLabel("Ad", { exact: true }).fill("Büşra");
  await form.getByLabel("Soyad").fill("Şimşek");
  await form.getByLabel("Doğum yılı").selectOption("2004");
  await form.getByLabel("Doğum ayı").selectOption("02");
  await form.getByLabel("Doğum günü").selectOption("29");
  const duplicate = saveResult();
  await create.click();
  expect((await duplicate).status()).toBe(409);
  await expect(form.getByRole("alert")).toContainText("zaten var");
  await expect(form.getByLabel("Doğum yılı")).toHaveValue("2004");
  await expect(form.getByLabel("Soyad")).toHaveValue("Şimşek");

  await number.fill("٩٥٠٠١");
  await expect(number).toHaveValue("95001");
  const registration = saveResult();
  await create.click();
  const response = await registration;
  expect(response.status()).toBe(200);
  const { id } = await response.json();
  expect(id).toBeGreaterThan(0);
  await expect(form).toHaveCount(0);

  const search = main.getByRole("searchbox", { name: "Öğrenci ara" });
  await search.fill("۹۵۰۰۱");
  await expect(search).toHaveValue("95001");
  const row = main.getByRole("row").filter({ hasText: "95001" });
  await expect(row).toHaveCount(1);
  await row.getByRole("link", { name: "Büşra Şimşek" }).click();
  await expect(page).toHaveURL(new RegExp("/ogrenciler/" + id + "$"));
  const overview = main.locator(".directory-overview");
  await expect(overview).toContainText("29.02.2004");
  await expect(overview).toContainText("Atanmadı");
  await main.getByRole("button", { name: "Düzenle", exact: true }).click();
  await expect(number).toHaveValue("95001");
  await form.getByLabel("Soyad").fill("Şimşekçi");
  const edit = saveResult();
  await form.getByRole("button", { name: "Değişiklikleri kaydet" }).click();
  const edited = await edit;
  expect(edited.status()).toBe(200);
  expect((await edited.json()).id).toBe(id);
  await expect(
    main.getByRole("heading", { name: "Büşra Şimşekçi" }),
  ).toBeVisible();

  await main.getByRole("button", { name: "Yatak ata", exact: true }).click();
  await expect(form).toContainText("Büşra Şimşekçi");
  await expect(form).toContainText("95001");
  await form.getByLabel("Yatak ara").fill("F123-03");
  await form.getByRole("button", { name: "F / 123 / 03 · Boş" }).click();
  await form.getByRole("button", { name: "Yatak ata", exact: true }).click();
  await expect(overview).toContainText("F / 123 / 03");
  await page.goBack();
  await expect(search).toHaveValue("95001");
  await expect(row).toContainText("Büşra Şimşekçi");
  await expect(row).toContainText("F / 123 / 03");
  await page.goForward();
  await page.reload();
  await expect(overview).toContainText("F / 123 / 03");
  await expect(overview).toContainText("29.02.2004");
  await expect(
    main.getByRole("heading", { name: "Büşra Şimşekçi" }),
  ).toBeVisible();
});
