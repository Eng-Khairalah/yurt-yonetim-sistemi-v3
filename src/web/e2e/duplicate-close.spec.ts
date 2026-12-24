// YYS:regression
import {test,expect} from "@playwright/test";
import {login} from "./util";

test("BUG-01 · yinelenen oda ve yatakta üç kapatma yolu ve yeni kayıt",async({page})=>{
  await login(page);
  const headers={"X-CSRF-TOKEN":(await (await page.request.get("/api/csrf")).json()).token};
  const code="D"+String(Date.now()).slice(-8);
  const post=async(path:string,data:object)=>{
    const r=await page.request.post("/api/"+path,{headers,data});
    expect(r.status()).toBe(200);
    return (await r.json()).id;
  };
  const blockId=await post("blocks",{code,name:code});
  const roomId=await post("rooms",{blockId,number:"301"});
  await post("beds",{roomId,code:"01"});
  await page.goto("/binalar");
  const card=page.locator(".building-grid article").filter({hasText:code});
  const dialog=page.getByRole("dialog");
  const add=page.getByRole("button",{name:"Ekle",exact:true});
  await card.getByText("Odalar ve yataklar").click();
  for(const room of [true,false]){
    if(!room)await page.locator("tbody a").filter({hasText:"301"}).first().click();
    const save=dialog.getByText(room?"Odayı kaydet":"Yatağı kaydet");
    const input=dialog.getByLabel(room?"Oda numarası":"Yatak kodu");
    for(const action of ["Vazgeç","Kapat","Escape","Yeni"]){
      await add.click();
      await page.getByText(room?"Yeni oda":"Yatak ekle",{exact:true}).first().click();
      await input.fill(action==="Yeni"?(room?"302":"02"):(room?"301":"01"));
      const response=page.waitForResponse(r=>r.url().endsWith(room?"/api/rooms":"/api/beds") && r.request().method()==="POST");
      await save.click();
      expect((await response).status()).toBe(action==="Yeni"?200:409);
      if(action!=="Yeni"){
        await expect(dialog.getByRole("alert")).toBeVisible();
        if(action==="Escape")await page.keyboard.press("Escape");
        else await dialog.getByRole("button",{name:action,exact:true}).click();
      }
      await expect(dialog).toHaveCount(0);
    }
  }
  await page.reload();
  await expect(page.locator(".directory-beds")).toContainText("02");
});
