// YYS:regression
import {fixtureNumber} from "./util";
import {test,expect} from "@playwright/test";
import {login} from "./util";

test("BUG-05 · telefon hem formda hem API'de doğrulanır",async({page})=>{
  await login(page);
  const number=fixtureNumber();
  const headers={"X-CSRF-TOKEN":(await (await page.request.get("/api/csrf")).json()).token};
  const data={number,firstName:"Deniz",lastName:"Örnek",birthDate:"2004-02-29"};
  for(const phone of ["abc","123","+1","05551234abc"]){
    const r=await page.request.post("/api/students",{headers,data:{...data,phone}});
    expect(r.status()).toBe(400);
    expect(await r.text()).toContain("Telefon");
  }
  await page.getByRole("button",{name:"Hızlı İşlemler"}).click();
  await page.locator(".quick").getByText("Yeni öğrenci").click();
  const form=page.getByRole("dialog");
  await form.getByLabel("Öğrenci numarası").fill(number);
  await form.getByLabel("Ad",{exact:true}).fill(data.firstName);
  await form.getByLabel("Soyad").fill(data.lastName);
  await form.getByLabel("Doğum yılı").selectOption("2004");
  await form.getByLabel("Doğum ayı").selectOption("02");
  await form.getByLabel("Doğum günü").selectOption("29");
  const phone=form.getByLabel("Telefon",{exact:true});
  await phone.fill("abc");
  await expect(phone).toHaveAttribute("aria-invalid","true");
  await expect(form).toContainText("Geçersiz telefon");
  expect(await phone.evaluate(el=>(el as HTMLInputElement).validity.patternMismatch)).toBe(true);
  await phone.fill("٠٥١١١١١١١١١");
  await expect(phone).toHaveValue("05111111111");
  const saved=page.waitForResponse(r=>r.url().endsWith("/api/students"));
  await form.getByText("Öğrenciyi kaydet").click();
  expect((await saved).status()).toBe(200);
});
