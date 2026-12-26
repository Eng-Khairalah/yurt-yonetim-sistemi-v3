// YYS:regression
import { test, expect, type APIRequestContext } from "@playwright/test";
import { testAccount } from "./util";

async function session(ctx: APIRequestContext, name: string) {
  const csrf = async () => ({"X-CSRF-TOKEN":(await (await ctx.get("/api/csrf")).json()).token});
  expect((await ctx.post("/api/login",{headers:await csrf(),data:testAccount(name)})).status()).toBe(200);
  const headers = await csrf();
  return async (data: object) => (await ctx.post("/api/building/capacity",{headers,data})).status();
}

type Slot = { bedId:number; version:string; roomId:number; state:string };
test("Kapasite, sürüm yarışı, bina sınırı ve bakım", async ({request,playwright,baseURL}) => {
  const other = await playwright.request.newContext({baseURL});
  const admin = await playwright.request.newContext({baseURL});
  try {
    const mine = await session(request,"bina-a");
    const outside = await session(other,"bina-b");
    const global = await session(admin,"admin");
    const list = async () => (await request.get("/api/building/rooms?page=1")).json();
    const first = await list();
    const occupied:Slot = first.beds.find((b:Slot) => b.state==="Dolu");
    const roomId = occupied.roomId;
    const details = async () => (await admin.get("/api/rooms/"+roomId)).json();
    const foreign=await other.get("/api/building/rooms?page=1&roomId="+roomId);
    expect(foreign.status()).toBe(403);
    const before = await details();
    const input = async (target:number,beds:Slot[]=[]) => {
      const page = await list();
      return { roomId, roomVersion:page.rooms.find((r:{id:number})=>r.id===roomId).version,
        expected:page.beds.filter((b:Slot)=>b.roomId===roomId && b.state!=="Kaldırıldı").length,
        target, selection:beds.map(b=>({id:b.bedId,version:b.version})), reason:"Sınama" };
    };
    const n = before.capacity;
    expect(await mine(await input(n-1,[occupied]))).toBe(409);
    const grow = await input(n+1);
    expect(await outside(grow)).toBe(403);
    expect((await Promise.all([mine(grow),mine(grow)])).sort()).toEqual([200,409]);
    expect((await details()).capacity).toBe(n+1);
    expect(await global(await input(n+3))).toBe(200);
    const added = async ():Promise<Slot[]> => (await list()).beds.filter((b:Slot)=>b.roomId===roomId &&
      !first.beds.some((old:Slot)=>old.bedId===b.bedId));
    const slots = await added();
    expect(slots).toHaveLength(3);
    expect(await mine({...await input(n+3,[slots[0]]),maintenance:true})).toBe(200);
    expect(await details()).toMatchObject({capacity:n+3,maintenance:before.maintenance+1,available:before.available+2});
    expect(await mine(await input(n,slots))).toBe(409);
    expect(await mine(await input(n,await added()))).toBe(200);
    expect((await added()).every(b=>b.state==="Kaldırıldı")).toBe(true);
    expect(await details()).toMatchObject({capacity:n,maintenance:before.maintenance,occupied:before.occupied,available:before.available});
  } finally { await other.dispose(); await admin.dispose(); }
});
