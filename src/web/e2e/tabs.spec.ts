// YYS:regression
import {test,expect} from "@playwright/test";
import {login} from "./util";
for(const width of [360,1366]){
 test("M12 · klavye ve etkin panel "+width,async({page})=>{
 await page.setViewportSize({width,height:850});
 await login(page);
 for(const [path,n] of [["odemeler",2],["personel",3]] as const){
 await page.goto("/"+path);
 const tabs=page.getByRole("tab");
 await expect(tabs).toHaveCount(n);
 await tabs.first().focus();
 for(const [key,index] of [["ArrowRight",1],["End",n-1],["ArrowRight",0],["ArrowLeft",n-1],["Home",0]] as const){
 await page.keyboard.press(key);
 const tab=tabs.nth(index);
 await expect(tab).toBeFocused();
 await expect(tab).toHaveAttribute("aria-selected","true");
 await expect(tab).toHaveCSS("text-decoration-line","underline");
 await expect(page.getByRole("tabpanel")).toHaveAttribute("id",(await tab.getAttribute("aria-controls"))!);
 await expect(page.getByRole("tabpanel")).toHaveCount(1);
 expect(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth)).toBeTruthy();
 }
 }
 });
}
