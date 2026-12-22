// YYS:regression
import { test, expect } from "@playwright/test";
import { testAccount } from "./util";

for (const [name, label, home] of [
  ["admin","Yurt Müdürü","/"],
  ["bina-a","Bina Müdürü","/bina"],
  ["bina-b","Bina Müdürü","/bina"],
  ["ogrenci","Öğrenci","/ogrenci"],
]) {
  test("Sunucu oturumu ve yönetim sınırı · "+name, async ({request}) => {
    const csrf = async () => ({ "X-CSRF-TOKEN": (await (await request.get("/api/csrf")).json()).token });
    expect((await request.get("/api/dashboard")).status()).toBe(401);
    const response = await request.post("/api/login", {
      headers:await csrf(), data:testAccount(name)
    });
    expect(response.status()).toBe(200);
    const user = await response.json();
    expect(user.roleLabel).toBe(label);
    expect(user.home).toBe(home);
    expect(user).not.toHaveProperty("passwordHash");
    expect(user).not.toHaveProperty("version");
    expect(await (await request.get("/api/session")).json()).toEqual(user);
    const headers = await csrf();
    for(const path of ["data","dashboard","beds","students/1","report","options/assignments"]) {
      const r = await request.get("/api/"+path);
      expect(r.status(), path).toBe(name==="admin" ? 200 : 403);
    }
    if (name !== "admin") {
      for (const path of ["operations/payments/search","students/search","charges","blocks","payments","check-out"]) {
        const r = await request.post("/api/"+path,{headers,data:{}});
        expect(r.status(),path).toBe(403);
      }
    }
    expect((await request.post("/api/logout",{headers})).status()).toBe(204);
    expect((await request.get("/api/session")).status()).toBe(401);
  });
}
