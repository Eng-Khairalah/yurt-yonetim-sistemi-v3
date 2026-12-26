// YYS:regression
import { portalLink } from "./util";
import {test,expect} from "@playwright/test";
import {testAccount} from "./util";

test("Bina müdürü oda kapasitesini kendi bina ekranında açabilir",async({page})=>{
 const account=testAccount("bina-a");
 await page.goto("/");
 await page.locator("[name=username]").fill(account.username);
 await page.locator("[name=password]").fill(account.password);
 await page.getByRole("button",{name:"Giriş yap"}).click();
 await portalLink(page, "Odalar ve Yataklar");
 const room=page.locator("article").filter({hasText:"Oda 101"}).first();
 await expect(room).toBeVisible();
 await expect(page.locator(".bed-detail")).toHaveCount(0);
 const summary=await (await page.request.get("/api/building/rooms?page=1&summary=true")).json();
 expect(summary.beds).toHaveLength(0);
 const first=summary.rooms.find((r:{number:string})=>r.number==="101");
 await room.getByRole("button",{name:"Oda 101"}).click();
 await expect(room.getByRole("button",{name:"Yatak Ekle"})).toBeVisible();
 await page.reload();
 await room.getByRole("button",{name:"Oda Kapasitesini Düzenle"}).click();
 await expect(page.getByRole("dialog").getByLabel("Yeni kapasite")).toBeVisible();
 await page.keyboard.press("Escape");
 const read=async()=>(await (await page.request.get("/api/building/rooms?page=1&roomId="+first.id)).json());
 const before=await read();
 await room.getByRole("button",{name:"Yatak Ekle"}).click();
 await page.getByRole("button",{name:"Yatağı ekle"}).click();
 await expect(room).toContainText("Kapasite "+(first.capacity+1)+" ·");
 const after=await read();
 const bed=after.beds.find((b:{bedId:number})=>!before.beds.some((old:{bedId:number})=>old.bedId===b.bedId));
 expect(bed.state).toBe("Boş");
 await room.locator(".bed-detail").filter({hasText:bed.label+" ·"}).click();
 for(const [action,state] of [["Bakıma al","Bakımda"],["Hizmete aç","Boş"]]){
   await room.getByText("Yatak Durumunu Düzenle").click();
   await page.getByRole("dialog").getByText(action).click();
   await expect(page.getByRole("dialog")).toBeHidden();
   await expect(room.locator(".portal-line")).toContainText(state);
   expect((await read()).rooms[0].capacity).toBe(first.capacity+1);
 }
 await page.getByText("Odaya dön").click();
 await expect(room.locator(".bed-detail").first()).toBeVisible();
 await expect(page.getByRole("button",{name:"Oda ekle"})).toHaveCount(0);
});
