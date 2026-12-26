// YYS:regression
import {fixtureNumber} from "./util";
import { test, expect } from "@playwright/test";
import { login } from "./util";

test("Ad ve soyad hem API hem formda doğrulanır",async({page})=>{
  await login(page);
  const headers={"X-CSRF-TOKEN":(await (await page.request.get("/api/csrf")).json()).token};
  const data={number:"N"+fixtureNumber(),firstName:"نُور",lastName:"O’Çelik",birthDate:"2004-02-29"};
  for(const key of ["firstName","lastName"]) for(const bad of ["İ2","ج٤","Ç۳","A\n","A!","  "]) {
    const r=await page.request.post("/api/students",{headers,data:{...data,[key]:bad}});
    expect(r.status()).toBe(400);
  }
  await page.getByRole("button",{name:"Hızlı İşlemler"}).click();
  await page.locator(".quick").getByText("Yeni öğrenci").click();
  const form=page.getByRole("dialog");
  await form.getByLabel("Öğrenci numarası").fill(data.number);
  await form.getByLabel("Ad",{exact:true}).fill("نُور٤");
  await form.getByLabel("Soyad").fill(data.lastName);
  await form.getByLabel("Doğum yılı").selectOption("2004");
  await form.getByLabel("Doğum ayı").selectOption("02");
  await form.getByLabel("Doğum günü").selectOption("29");
  await form.getByText("Öğrenciyi kaydet").click();
  await expect(form).toContainText("Ad ve soyad yalnızca");
  await form.getByLabel("Ad",{exact:true}).fill(data.firstName);
  const response=page.waitForResponse(r=>r.url().endsWith("/api/students"));
  await form.getByText("Öğrenciyi kaydet").click();
  expect((await response).status()).toBe(200);
});
