// YYS:regression
import {test,expect} from "@playwright/test";
import {login} from "./util";

for(const locale of ["tr-TR","ar-SA","en-US"]) test("REV-001/003/004 · "+locale,async({browser,baseURL},info)=>{
  const page=await browser.newPage({locale,baseURL,viewport:{width:390,height:844}});
  try {
    await login(page);
    await page.goto("/programlar");
    await page.getByRole("button",{name:"Yeni program"}).click();
    const d=page.getByRole("dialog");
    const file=d.locator("input[type=file]");
    await expect(file).toBeHidden();
    await expect(d.getByRole("button",{name:"Dosya Seç"})).toBeVisible();
    await expect(d).toContainText("Henüz Dosya Seçilmedi");
    await d.getByText("Mevcut binaları seç").click();
    await expect(d.getByLabel("Tüm Yurt")).not.toBeChecked();
    expect(await d.locator("input:checked").count()).toBeGreaterThan(1);
    await d.getByText("Seçimi temizle").click();
    await expect(d.locator("input:checked")).toHaveCount(0);
    await d.getByLabel("Tüm Yurt").check();
    for(const size of [6,524289]){
      await file.setInputFiles({name:"bozuk.png",mimeType:"image/png",buffer:Buffer.alloc(size)});
      await expect(d.getByRole("alert")).toHaveText(size===6?"PNG dosyası okunamadı.":"En fazla 512 KiB PNG seçin.");
    }
    await page.goto("/internet");
    const start=page.getByLabel("İlk Gün",{exact:true});
    const end=page.getByLabel("Son Gün",{exact:true});
    await expect(start).toHaveAttribute("placeholder","GG.AA.YYYY");
    await start.fill("٠٢.٠٣.٢٠٢٦");
    await expect(start).toHaveValue("02.03.2026");
    await end.fill("01.03.2026");
    await end.blur();
    await expect(end).toHaveAttribute("aria-invalid","true");
    await end.fill("04.03.2026");
    const response=page.waitForResponse(r=>r.url().includes("from=2026-03-02")&&r.url().includes("until=2026-03-04"));
    await page.getByRole("button",{name:"Filtrele"}).click();
    expect((await response).ok()).toBe(true);
    await page.screenshot({path:info.outputPath("takvim.png")});
    await page.getByRole("button",{name:"Temizle"}).click();
    await expect(page.getByLabel("İlk Gün",{exact:true})).toHaveValue("");
  } finally {await page.close();}
});
