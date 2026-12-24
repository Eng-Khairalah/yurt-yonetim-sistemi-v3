// YYS:regression
import {test,expect} from "@playwright/test";
import {connect} from "./block-util";

test("BUG-16 · komut, başlık, kapalı program ve izin tutarlılığı",async({page})=>{
  await connect(page.request,"admin");
  await page.goto("/giris-cikis");
  await page.getByRole("button",{name:"Geçişi kaydet"}).click();
  const dialog=page.getByRole("dialog");
  await expect(dialog.getByRole("button",{name:"Geçişi kaydet"})).toBeVisible();
  await dialog.getByText("Vazgeç").click();
  await page.goto("/kullanicilar");
  await expect(page.locator(".account-head")).toContainText("Rol · Bina · Durum");
  await page.route("**/api/programs?*",route=>route.fulfill({json:{
    items:[{id:1,total:1,name:"Kayıt denemesi",windowState:"Kapalı",status:"Yayında",
      startsAt:"2099-02-03T10:30:00",opensAt:"2021-01-01T00:00:00",closesAt:"2021-01-02T00:00:00",
      available:36,capacity:36}],applications:[],audience:[]
  }}));
  await page.goto("/programlar");
  const item=page.locator("article").filter({hasText:"Kayıt denemesi"});
  await expect(item).toContainText("Kayıt sona erdi");
  await expect(item).not.toContainText("yer kaldı");
  await expect(item.getByRole("button",{name:/Düzenle|iptal et|Arşivle/})).toHaveCount(0);
  await page.route("**/api/rooms/search",route=>route.fulfill({json:{items:[{id:1,label:"A / QA-901",number:"QA-901"}]}}));
  await page.route("**/api/students/search",route=>route.fulfill({json:{items:[{id:2,name:"QA-901 Öğrenci",number:"901"}]}}));
  await page.keyboard.press("Control+k");
  const search=page.getByLabel("Genel arama");
  await search.fill("QA-901");
  await expect(page.getByRole("option").first()).toContainText("Oda");
  await search.press("Enter");
  await expect(page).toHaveURL(/odalar\/1$/);
  await connect(page.request,"ogrenci");
  await page.goto("/ogrenci/izinler");
  await page.getByRole("button",{name:"Yeni izin talebi"}).click();
  await expect(dialog).toContainText("Azami izin süresi");
  await dialog.getByText("Vazgeç").click();
  await expect(dialog).toHaveCount(0);
});
