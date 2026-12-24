type Control = HTMLInputElement | HTMLTextAreaElement | HTMLSelectElement;

function message(control:Control){
  const v=control.validity;
  if(v.valueMissing){
    if(control instanceof HTMLSelectElement) return "Lütfen bir seçenek seçin.";
    if(control.type==="checkbox") return "Devam etmek için bu kutuyu işaretleyin.";
    if(control.type==="radio") return "Lütfen bir seçim yapın.";
    return "Lütfen bu alanı doldurun.";
  }
  if(control.type==="tel")return "Geçerli bir telefon numarası girin.";
  if(v.rangeUnderflow || v.rangeOverflow || v.stepMismatch || v.badInput)
    return "İzin verilen aralıkta geçerli bir değer girin.";
  if(v.tooLong || v.tooShort) return "Metin uzunluğunu kontrol edin.";
  return "Lütfen istenen biçimde bir değer girin.";
}

export function installValidation(){
  function localizeField(event: Event) {
    const field = event.target;

    if (
      !(field instanceof HTMLInputElement ||
        field instanceof HTMLTextAreaElement ||
        field instanceof HTMLSelectElement)
    ) return;

    field.setCustomValidity("");

    if (!field.validity.valid) {
      field.setCustomValidity(message(field));
    }
  }

  document.addEventListener("mouseover", localizeField, true);
  document.addEventListener("focusin", localizeField, true);
  document.addEventListener("input", localizeField, true);
  document.addEventListener("change", localizeField, true);

  const cleanup=new WeakMap<Element,()=>void>();
  let handling=false;
  document.addEventListener("invalid",event=>{
    const field=event.target;
    if(!(field instanceof HTMLInputElement || field instanceof HTMLTextAreaElement || field instanceof HTMLSelectElement))return;
    event.preventDefault();
    if(handling)return;
    handling=true;
    window.setTimeout(()=>{handling=false;},0);
    const old=document.getElementById("field-validation");
    if(old)cleanup.get(old)?.();
    cleanup.get(field)?.();
    const notice=document.createElement("p");
    notice.id="field-validation";
    notice.className="error span";
    notice.setAttribute("role","alert");
    notice.textContent=message(field);
    const before=field.getAttribute("aria-describedby");
    field.setAttribute("aria-describedby",[before,notice.id].filter(Boolean).join(" "));
    (field.closest("label")??field).after(notice);
    const done=()=>{
      notice.remove();
      if(before===null) field.removeAttribute("aria-describedby");
      else field.setAttribute("aria-describedby",before);
      field.removeEventListener("input",done);
      field.removeEventListener("change",done);
      cleanup.delete(field);
      cleanup.delete(notice);
    };
    cleanup.set(field,done);
    cleanup.set(notice,done);
    field.addEventListener("input",done);
    field.addEventListener("change",done);
    field.focus();
  },true);
}
