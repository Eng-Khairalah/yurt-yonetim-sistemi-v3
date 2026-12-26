// YYS:regression
import {test,expect} from "@playwright/test";
import {login} from "./util";
for(const [width,height] of [[390,844],[768,1024]]){
  test("BUG-12 · hesap ve tüm liste alanları "+width,async({page})=>{
    await page.setViewportSize({width,height});
    await login(page);
    for(const path of ["/odalar","/ogrenciler"]){
      await page.goto(path);
      const account=page.getByRole("button",{name:"Hesap",exact:true});
      await expect(account).toBeInViewport({ratio:1});
      await account.click();
      await expect(page.locator(".account").getByText("Hesabım")).toBeInViewport();
      await account.click();
      const row=page.locator(".directory tbody tr").first();
      await expect(row).toBeVisible();
      const cells=row.locator("td[data-label]");
      await expect(cells).toHaveCount(path==="/odalar"?8:6);
      if (path === "/odalar") await expect(row.locator('td[data-label="Bakımda"]')).toHaveText(/^\d+$/);
      expect(await cells.evaluateAll(items=>items.every(el=>{
        const rect=el.getBoundingClientRect();
        return rect.left>=0 && rect.right<=innerWidth && el.scrollWidth<=el.clientWidth+1 &&
          getComputedStyle(el,"::before").content.includes(el.getAttribute("data-label")!);
      }))).toBe(true);
      expect(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth)).toBe(true);
      await expect(row.locator("td").last().locator("button,a").first()).toBeVisible();
    }
  });
}
