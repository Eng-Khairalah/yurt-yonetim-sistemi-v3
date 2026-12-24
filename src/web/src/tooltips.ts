import "./tooltips.css";

export function installTooltips(){
  const tip=document.createElement("div");
  tip.id="control-tip";
  tip.setAttribute("role","tooltip");
  tip.popover="manual";
  let owner:HTMLElement|undefined;
  let timer:number|undefined;
  function close(){
    clearTimeout(timer);
    if(tip.isConnected)tip.hidePopover();
    tip.remove();
    owner=undefined;
  }
  function schedule(event:Event){
    const el=event.target instanceof Element ?
      event.target.closest<HTMLElement>("[data-tip],button[aria-label],a[aria-label]"):null;
    if(!el || el===owner || (!el.dataset.tip && el.textContent?.trim() && !el.matches(".account-btn,.searchbtn,.shortcuts")))return;
    close();
    owner=el;
    timer=window.setTimeout(()=>{
      if(!el.isConnected || !el.getClientRects().length)return close();
      tip.textContent=el.dataset.tip||el.getAttribute("aria-label");
      (el.closest("dialog")??document.body).append(tip);
      tip.showPopover();
      const rect=el.getBoundingClientRect();
      const left=rect.left+(rect.width-tip.offsetWidth)/2;
      tip.style.left=Math.max(8,Math.min(innerWidth-tip.offsetWidth-8,left))+"px";
      tip.style.top=(rect.bottom+tip.offsetHeight+12<innerHeight?rect.bottom+6:Math.max(4,rect.top-tip.offsetHeight-6))+"px";
    },300);
  }
  document.addEventListener("pointerover",e=>{if(e.pointerType==="mouse")schedule(e);});
  document.addEventListener("focusin",schedule);
  document.addEventListener("focusout",close);
  document.addEventListener("pointerout",e=>{
    if(owner && e.target instanceof Node && owner.contains(e.target) &&
      !(e.relatedTarget instanceof Node && owner.contains(e.relatedTarget)))close();
  });
  document.addEventListener("keydown",close,true);
  document.addEventListener("click",close,true);
  document.addEventListener("scroll",close,true);
  window.addEventListener("resize",close);
}
