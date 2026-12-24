// YYS:regression
import {test,expect} from "@playwright/test";
import {connect} from "./block-util";
import {paymentDate} from "../src/calendar";

test("BUG-21 · ödeme saati ve İstanbul tarihi",()=>{
  expect(paymentDate("2026-09-05T00:00:00")).toBe("05.09.2026");
  expect(paymentDate("2026-09-05T14:32:00")).toBe("05.09.2026 14:32");
  expect(paymentDate("2026-09-05T22:32:00Z")).toBe("06.09.2026 01:32");
});

for(const user of ["ogrenci2","admin"]){
  test("BUG-03 · makbuz önizleme ve yalnız makbuzu yazdırma "+user,async({page})=>{
    await page.addInitScript(()=>{window.print=()=>{document.body.dataset.printed="yes";};});
    await connect(page.request,user);
    await page.goto(user==="admin"?"/odemeler":"/ogrenci/ucretler");
    if(user==="admin") await page.getByRole("tab",{name:"Ödemeler"}).click();
    const button=page.getByRole("button",{name:/^Makbuz #\d+$/}).first();
    await expect(button).toBeVisible();
    const id=(await button.innerText()).split("#")[1];
    await button.click();
    const dialog=page.getByRole("dialog");
    await expect(dialog).toContainText("Ödeme makbuzu #"+id);
    await expect(dialog).toContainText(/Tahakkuk #\d+/);
    await expect(dialog).toContainText("Tahsilat tutarı");
    await expect(dialog).not.toContainText(" 00:00");
    await dialog.getByText("Yazdır / PDF olarak kaydet").click();
    await expect(page.locator("body")).toHaveAttribute("data-printed","yes");
    await page.emulateMedia({media:"print"});
    await expect(page.locator("main")).toBeHidden();
    await expect(dialog.locator(".print-sheet")).toBeVisible();
    await expect(dialog.getByText("Yazdır / PDF olarak kaydet")).toBeHidden();
    const pdf=await page.pdf({format:"A4"});
    expect(pdf.subarray(0,5).toString()).toBe("%PDF-");
    expect(pdf.length).toBeGreaterThan(5000);
    await page.emulateMedia({media:"screen"});
    await page.keyboard.press("Escape");
    await expect(button).toBeVisible();
  });
}
