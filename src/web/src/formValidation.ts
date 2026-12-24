type Control = HTMLInputElement | HTMLTextAreaElement | HTMLSelectElement;

function message(control: Control) {
  const v = control.validity;

  if (v.valueMissing) {
    if (control instanceof HTMLSelectElement)
      return "Lütfen bir seçenek seçin.";

    if (control.type === "checkbox")
      return "Devam etmek için bu kutuyu işaretleyin.";

    if (control.type === "radio")
      return "Lütfen bir seçim yapın.";

    return "Lütfen bu alanı doldurun.";
  }

  if (v.typeMismatch && control.type === "email")
    return "Geçerli bir e-posta adresi girin.";

  if (v.typeMismatch && control.type === "url")
    return "Geçerli bir internet adresi girin.";

  if (control.type === "tel")
    return "Geçerli bir telefon numarası girin.";

  if (v.badInput)
    return "Geçerli bir sayı girin.";

  if (v.rangeUnderflow)
    return "Girilen değer izin verilen alt sınırın altında.";

  if (v.rangeOverflow)
    return "Girilen değer izin verilen üst sınırın üzerinde.";

  if (v.stepMismatch)
    return "İzin verilen aralıkta geçerli bir değer girin.";

  if (v.tooShort)
    return "Girilen metin çok kısa.";

  if (v.tooLong)
    return "Girilen metin çok uzun.";

  return "Lütfen istenen biçimde bir değer girin.";
}

function localizeRequiredTooltip(event: Event) {
  const field = event.target;

  if (!(field instanceof HTMLInputElement ||
        field instanceof HTMLTextAreaElement ||
        field instanceof HTMLSelectElement)) return;

  const marker = "data-yys-required-tooltip";

  if (field.willValidate && field.validity.valueMissing) {
    if (!field.hasAttribute("title") ||
        field.hasAttribute(marker)) {
      field.setAttribute("title", message(field));
      field.setAttribute(marker, "");
    }
  } else if (field.hasAttribute(marker)) {
    field.removeAttribute("title");
    field.removeAttribute(marker);
  }
}
export function installValidation(){
  const cleanup=new WeakMap<Element,()=>void>();
  let handling=false;

  document.addEventListener(
    "pointerover", localizeRequiredTooltip, true
  );
  document.addEventListener(
    "focusin", localizeRequiredTooltip, true
  );
  document.addEventListener(
    "input", localizeRequiredTooltip, true
  );
  document.addEventListener(
    "change", localizeRequiredTooltip, true
  );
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
