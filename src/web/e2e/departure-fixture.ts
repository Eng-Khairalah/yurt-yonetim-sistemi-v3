import { expect,type APIRequestContext } from "@playwright/test";
import {fixtureNumber} from "./util";
export async function departureFixture(ctx:APIRequestContext,withDebt=true){
 const headers={"X-CSRF-TOKEN":(await (await ctx.get("/api/csrf")).json()).token};
 const add=async(path:string,data:object)=>{
   const response=await ctx.post("/api/"+path,{headers,data});
   expect(response.status(),path).toBe(200);
   return (await response.json()).id as number;
 };
 const number=fixtureNumber();
 const rooms=await ctx.post("/api/rooms/search",{headers,data:{q:"A / 101"}});
 const roomId=(await rooms.json()).items[0].id;
 const bedId=await add("beds",{roomId,code:number.slice(-11),enabled:true});
 const studentId=await add("students",{number,firstName:"Ayrılış",lastName:"Sınaması",birthDate:"2004-02-03"});
 const stayId=await add("check-in",{studentId,bedId});
 if(withDebt){
 const data=await (await ctx.get("/api/options/charges")).json();
 data.asOf=(await (await ctx.get("/api/dashboard")).json()).asOf;
 const period=data.asOf.slice(0,7)+"-01";
 await add("charges",{stayId,feeTypeId:data.feeTypes[0].id,period,dueDate:period,amount:100});
 }
 return number;
}
