// YYS:regression
import {test,expect} from "@playwright/test";
import {login} from "./util";
test("Binadan temizlik vardiyası açılır, düzeltilir ve geçmişte kalır",async({page})=>{
 await login(page);
 await page.goto("/binalar");
 const card=page.locator(".building-grid article").first();
 const title=await card.getByRole("heading").innerText();
 await card.getByText("Personel ve vardiyalar").click();
 const name="Gül "+Date.now();
 const dialog=page.getByRole("dialog");
 const click=(text:string)=>page.getByRole("main").getByRole("button",{name:text,exact:true}).first().click();
 const save=async(text:string)=>{
 await dialog.getByRole("button",{name:text,exact:true}).click();
 await expect(dialog).toBeHidden();
 await page.reload();
 };
 await click("Personel ekle");
 await dialog.getByLabel("Personel kodu").fill("P"+Date.now());
 await dialog.getByLabel("Ad soyad").fill(name);
 await save("Personeli kaydet");
 const duty="Temizlik Görevlisi";
 const all=await (await page.request.get("/api/data")).json();
 if(!all.duties.some((d:{name:string})=>d.name===duty)){
 await click("Görev tanımla");
 await dialog.getByLabel("Görev adı").fill(duty);
 await save("Görevi kaydet");
 }
 await click("Görev ata");
 await expect(dialog.locator("[name=blockId] option:checked")).toContainText(title.trim());
 const option=dialog.locator("select[name=staffId] option").filter({hasText:name});
 await dialog.getByLabel("Personel",{exact:true}).selectOption({value:await option.getAttribute("value") as string});
 await dialog.getByLabel("Görev",{exact:true}).selectOption({label:duty});
 await dialog.getByLabel("Başlangıç",{exact:true}).fill("2097-05-01T08:00");
 await dialog.getByLabel("Bitiş",{exact:true}).fill("2097-05-01T11:00");
 await save("Görev ata");
 const rows=page.getByRole("row").filter({hasText:name});
 await rows.getByText("Düzenle").click();
 await dialog.getByLabel("Bitiş",{exact:true}).fill("2097-05-01T12:00");
 await dialog.getByLabel("Değişiklik gerekçesi").fill("Ek saat");
 await save("Değişiklikleri kaydet");
 await expect(rows).toHaveCount(2);
 await rows.filter({hasText:"12:00"}).getByText("İptal et").click();
 await dialog.getByLabel("İptal gerekçesi").fill("Plan değişti");
 await save("İptali onayla");
 await expect(rows.filter({hasText:"Plan değişti"})).toHaveCount(1);
 await expect(rows.filter({hasText:"Ek saat"})).toHaveCount(1);
 await expect(rows.getByRole("button")).toHaveCount(0);
});
