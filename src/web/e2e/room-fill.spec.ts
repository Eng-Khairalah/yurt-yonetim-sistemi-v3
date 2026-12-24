// YYS:regression
import {test,expect} from "@playwright/test";
import {login} from "./util";

test("BUG-14 · oda doluluk oranı ve erişilebilir çubuk",async({page})=>{
  await login(page);
  await page.goto("/odalar");
  const rows=page.locator(".directory tbody tr");
  await expect(rows.first()).toBeVisible();
  const actual=await rows.evaluateAll(list=>list.map(row=>{
    const cells=row.querySelectorAll("td");
    return {capacity:Number(cells[2].textContent),occupied:Number(cells[3].textContent),text:cells[5].textContent};
  }));
  expect(actual.some(row=>row.capacity>0)).toBe(true);
  for(const [i,row] of actual.entries()){
    expect(row.text).toBe(row.capacity?"%"+Math.round(100*row.occupied/row.capacity):"Kapasite yok");
    if(row.capacity){
      const bar=rows.nth(i).getByRole("progressbar",{name:/doluluk/});
      await expect(bar).toBeVisible();
      await expect(bar).toHaveAttribute("max",String(row.capacity));
      await expect(bar).toHaveAttribute("value",String(row.occupied));
    }
  }
});
