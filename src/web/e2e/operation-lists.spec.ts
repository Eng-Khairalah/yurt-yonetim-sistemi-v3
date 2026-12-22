// YYS:regression
import { expect, test } from "@playwright/test";
import { login } from "./util";

test("İşlem listeleri sayfalama, sıralama ve filtre toplamlarını korur", async ({ page }) => {
  await login(page);
  const { token } = await (await page.request.get("/api/csrf")).json();
  const all = await (await page.request.get("/api/data")).json();
  const search = (name: string, data: object) => page.request.post("/api/operations/" + name + "/search", {
    headers: { "X-CSRF-TOKEN": token }, data,
  });
  for (const [list, sort] of Object.entries({
    charges:"balance", payments:"id", placements:"active", leaves:"status",
    gates:"eventAt", staff:"assignmentCount", duties:"name", assignments:"startAt"
  })) {
    const result = await search(list, {sort, pageSize: 2});
    expect(result.status(), list).toBe(200);
    const {items,total} = await result.json();
    expect(total).toBe(all[list].length);
    expect(items).toHaveLength(Math.min(2,total));
    if (total > 2) {
      const second = await (await search(list,{sort,page:2,pageSize:2})).json();
      expect(new Set([...items,...second.items].map(r=>r.id)).size).toBe(Math.min(4,total));
    }
  }
  const open = await (await search("charges", {filter:"open",pageSize:1})).json();
  expect(open.amount).toBeCloseTo(all.charges.reduce((n:number,r:{balance:number})=>n+r.balance,0));
  const placement = all.placements[0];
  const matches = await (await search("placements",{q:placement.label})).json();
  expect(matches.total).toBe(all.placements.filter((r:{bedId:number})=>r.bedId===placement.bedId).length);
  for(const bad of [{page:0},{pageSize:101},{sort:"unknown"},{filter:"unknown"}])
    expect((await search("gates",bad)).status()).toBe(400);
});
