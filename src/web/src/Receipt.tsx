import {useState} from "react";
import {createPortal} from "react-dom";
import {paymentDate} from "./calendar";
export {paymentDate} from "./calendar";
import {Modal, money} from "./shared";
import "./print.css";

type Payment = {
  id:number; chargeId:number; paidAt:string; amount:number;
  paymentMode:string; reversedAt:string|null;
};


export function Receipt({payment:p,student}:{payment:Payment;student:string}){
  const [open,show]=useState(false);
  return <>
    <button type="button" className="link" onClick={()=>show(true)}>Makbuz #{p.id}</button>
    {open && createPortal(<Modal title="Ödeme makbuzu" close={()=>show(false)}>
      <article className="print-sheet stack">
        <header>
          <strong>Yurt Yönetim Sistemi</strong>
          <h2>Ödeme makbuzu #{p.id}</h2>
        </header>
        <p>Öğrenci · {student}</p>
        <p>Tahakkuk #{p.chargeId} · {paymentDate(p.paidAt)}</p>
        <strong>Tahsilat tutarı · {money(p.amount)}</strong>
        <p>{p.paymentMode==="Demo"?"Deneme ödemesi · Gerçek para çekilmedi.":"Personel tahsilatı"}</p>
        <strong>{p.reversedAt?"İptal edildi · "+paymentDate(p.reversedAt):"Geçerli"}</strong>
        <button className="btn primary" onClick={()=>window.print()}>Yazdır / PDF olarak kaydet</button>
      </article>
    </Modal>,document.body)}
  </>;
}
