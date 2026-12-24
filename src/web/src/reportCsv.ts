export function reportCsv(headers:string[], rows:(string|number)[][]){
  function quote(v:string|number){
    const text=typeof v==="number" ? v.toLocaleString("tr-TR",{useGrouping:false,maximumFractionDigits:10})
      : /^[=+@-]/u.test(v.trimStart()) ? "'"+v : v;
    return '"'+text.replaceAll('"','""')+'"';
  }
  return "\uFEFF"+[headers,...rows].map(row=>row.map(quote).join(";")).join("\r\n")+"\r\n";
}

export function downloadReport(name:string,headers:string[],rows:(string|number)[][]){
  const link=document.createElement("a");
  const blob=new Blob([reportCsv(headers,rows)],{type:"text/csv;charset=utf-8"});
  const url=URL.createObjectURL(blob);
  link.href=url;
  link.download=name.replace(/[^\p{L}\p{N}]+/gu,"-")+".csv";
  link.click();
  window.setTimeout(()=>URL.revokeObjectURL(url),10000);
}
