// YYS:regression
import {test,expect} from "@playwright/test";
import {login} from "./util";
test("BUG-13 · fare, klavye ve daraltılmış menü ipuçları",async({page})=>{
  await page.setViewportSize({width:1440,height:900});
  await login(page);
  const tip=page.getByRole("tooltip");
  const info=page.locator(".rail-item .icon-btn").first();
  await info.hover();
  await expect(tip).toHaveText((await info.getAttribute("data-tip"))!);
  await info.click();
  await expect(page.locator(".rail-info").first()).toBeVisible();
  await page.keyboard.press("Escape");
  await page.locator(".account-btn").focus();
  await expect(tip).toHaveText("Hesap");
  await page.keyboard.press("Escape");
  await expect(tip).toBeHidden();
  await page.getByRole("button",{name:"Menüyü daralt"}).click();
  const link=page.locator(".rail-item a").first();
  await link.hover();
  await expect(tip).toContainText((await link.getAttribute("aria-label"))!);
  await expect(tip).toBeInViewport({ratio:1});
});
