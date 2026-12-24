// YYS:regression
import {test,expect} from "@playwright/test";
import {connect} from "./block-util";
for(const room of [true,false]){
  test("BUG-15 · karakter sınırı "+(room?"oda":"izin"),async({page})=>{
    await connect(page.request,room?"admin":"ogrenci");
    await page.goto(room?"/odalar":"/ogrenci/izinler");
    if(room){
      await page.getByRole("button",{name:"Ekle",exact:true}).click();
      await page.locator(".add-options").getByText("Yeni oda").click();
    }else await page.getByRole("button",{name:"Yeni izin talebi"}).click();
    const dialog=page.getByRole("dialog");
    const input=dialog.getByLabel(room?"Oda numarası":"Gerekçe",{exact:true});
    const max=room?12:240;
    await input.fill("Ş".repeat(max+60));
    await expect(input).toHaveValue("Ş".repeat(max));
    await expect(dialog).toContainText(max+"/"+max+" · Karakter sınırına ulaştınız.");
    await input.fill("ABC");
    await expect(dialog).toContainText("3/"+max);
    await expect(dialog).not.toContainText("sınırına ulaştınız");
  });
}
