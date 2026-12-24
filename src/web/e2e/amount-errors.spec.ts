// YYS:regression
import {test,expect} from "@playwright/test";
import {login} from "./util";
for(const action of ["Ödeme al","Ücret ekle"]){
  test("BUG-09 · geçersiz tutar açıklaması "+action,async({page})=>{
    await login(page);
    if(action==="Ödeme al"){
      await page.getByRole("button",{name:"Hızlı İşlemler"}).click();
      await page.locator(".quick").getByText(action,{exact:true}).click();
    }else{
      await page.goto("/odemeler");
      await page.getByRole("button",{name:action,exact:true}).click();
    }
    const form=page.getByRole("dialog");
    const q=form.getByPlaceholder("Ad, numara veya yatak");
    await q.fill("1042");
    await expect(form.locator(".wf-results button").first()).toContainText("1042");
    await q.press("Enter");
    const amount=form.getByLabel("Tutar (₺)");
    for(const value of ["0","-100","abc","1,234",...(action==="Ödeme al"?["9999999999"]:[])]){
      await amount.fill(value);
      await expect(amount).toHaveAccessibleDescription(value==="9999999999"?/kalan borcu/:/Sıfırdan büyük/);
      await expect(form.locator("button[type=submit]")).toBeDisabled();
    }
    await amount.fill("0,01");
    await expect(form.locator("#amount-error")).toHaveCount(0);
  });
}
