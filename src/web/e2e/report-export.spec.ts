// YYS:regression
import {test,expect} from "@playwright/test";
import {readFile} from "node:fs/promises";
import {reportCsv} from "../src/reportCsv";
import {login} from "./util";

test("BUG-11 · CSV Türkçe biçimi ve metin koruması",()=>{
  expect(reportCsv(["Tutar","Ad"],[[1200.5,'A;"Ş"'],[0," =2+2"]])).toBe(
    '\uFEFF"Tutar";"Ad"\r\n"1200,5";"A;""Ş"""\r\n"0";"\' =2+2"\r\n');
});

test("BUG-11 · on iki raporun tüm sonuçlarını indir",async({page})=>{
  test.setTimeout(150000);
  await login(page);
  await page.goto("/raporlar");
  const select=page.locator(".op-report select").first();
  let downloaded=0;
  for(let i=1;i<=12;i++){
    const reply=page.waitForResponse(r=>r.url().endsWith("/api/reports/"+i));
    await select.selectOption(String(i+1));
    const rows=await (await reply).json();
    const grid=page.locator(".ops-grid");
    await expect(grid.locator(".op-count span")).toHaveText(rows.length+" kayıt");
    const button=grid.getByRole("button",{name:"CSV indir"});
    if(!rows.length){await expect(button).toBeDisabled();continue;}
    const pending=page.waitForEvent("download");
    await button.click();
    const file=await pending;
    expect(file.suggestedFilename()).toMatch(/\.csv$/);
    const csv=await readFile(await file.path(),"utf8");
    expect(csv.startsWith("\uFEFF")).toBe(true);
    expect(csv.trimEnd().split("\r\n")).toHaveLength(rows.length+1);
    downloaded++;
  }
  expect(downloaded).toBeGreaterThan(0);
});
