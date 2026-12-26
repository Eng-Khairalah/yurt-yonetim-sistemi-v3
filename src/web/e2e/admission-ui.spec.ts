// YYS:regression
import { portalLink } from "./util";
import {fixtureNumber} from "./util";
import { test, expect } from "@playwright/test";
import { login, testAccount } from "./util";

test("Yeni öğrenci, bina değişikliği ve yerel kabul", async ({ page, browser, baseURL }) => {
  await login(page);
  const number = fixtureNumber();
  await page.getByRole("button", {name:"Hızlı İşlemler"}).click();
  await page.locator(".quick").getByText("Yeni öğrenci").click();
  const form = page.getByRole("dialog");
  await form.getByLabel("Öğrenci numarası").fill(number);
  await form.getByLabel("Ad",{exact:true}).fill("Deniz");
  await form.getByLabel("Soyad").fill("Örnek");
  await form.getByLabel("Doğum yılı").selectOption("2004");
  await form.getByLabel("Doğum ayı").selectOption("02");
  await form.getByLabel("Doğum günü").selectOption("29");
  const blocks = (await (await page.request.get("/api/dashboard")).json()).blocks;
  const block = (code:string) => String(blocks.find((b:{code:string})=>b.code===code).id);
  await form.getByLabel("Kabul binası").selectOption(block("B"));
  const saved = page.waitForResponse(r=>r.url().endsWith("/api/students"));
  await form.getByRole("button",{name:"Öğrenciyi kaydet"}).click();
  const result = await saved;
  expect(result.status()).toBe(200);
  await page.goto("/ogrenciler/"+(await result.json()).id);
  await page.getByRole("button",{name:"Binaya yönlendir"}).click();
  await form.getByLabel("Kabul binası").selectOption(block("A"));
  await form.getByRole("button",{name:"Yönlendir",exact:true}).click();
  await expect(form).toBeHidden();
  const local=await browser.newPage({baseURL,viewport:{width:390,height:844}});
  try {
    const account=testAccount("bina-a");
    await local.goto("/");
    await local.locator("[name=username]").fill(account.username);
    await local.locator("[name=password]").fill(account.password);
    await local.getByRole("button",{name:"Giriş yap"}).click();
    await expect(local.locator("main dl")).toBeVisible();
    const room=(await (await local.request.get("/api/building/rooms?page=1")).json()).rooms.find((r:{enabled:boolean})=>r.enabled);
    const token=(await (await page.request.get("/api/csrf")).json()).token;
    const bed=await page.request.post("/api/beds",{headers:{"X-CSRF-TOKEN":token},data:{roomId:room.id,code:number.slice(-10)}});
    expect(bed.status()).toBe(200);
    const bedId=(await bed.json()).id;
    await portalLink(local, "Öğrenci Kabulü");
    const row=local.locator("article").filter({hasText:number});
    await row.getByRole("button",{name:"Yatak seç"}).click();
    await local.getByLabel("Boş yatak").selectOption(String(bedId));
    await local.getByRole("button",{name:"Kaydı onayla"}).click();
    await expect(local.locator("main")).toContainText("yatak ataması tamamlandı");
    await local.reload();
    await expect(local.getByRole("heading",{name:"Kabul bekleyen öğrenciler"})).toBeVisible();
    await expect(row).toHaveCount(0);
    await page.reload();
    await expect(page.getByRole("button",{name:"Oda değiştir",exact:true})).toBeVisible();
    await expect(page.getByRole("button",{name:"Binaya yönlendir"})).toHaveCount(0);
  } finally { await local.close(); }
});
