import {useState} from "react";

export function LengthHint({value,max}:{value?:string|null;max:number}){
  const length=value?.length??0;
  return <small className="muted" aria-live={length===max?"polite":"off"}>
    {length}/{max}{length===max?" · Karakter sınırına ulaştınız.":""}
  </small>;
}

export function LeaveReason(){
  const [value,setValue]=useState("");
  return <label className="field">
    Gerekçe
    <textarea name="reason" aria-label="Gerekçe" required maxLength={240}
      onInput={e=>setValue(e.currentTarget.value)}/>
    <LengthHint value={value} max={240}/>
  </label>;
}
