import { useEffect, useState } from "react";
import { api } from "./shared";

type Limit = { today: string; maxLeaveDays: number };
export function useLeavePolicy(active: boolean, start?: string, end?: string) {
  const [limit, set] = useState<Limit>();
  const [error, fail] = useState("");
  useEffect(() => {
    if (!active) return;
    const c = new AbortController();
    api<Limit>("/leave-policy", undefined, c.signal).then(data => {
      if (!c.signal.aborted) { set(data); fail(""); }
    }).catch(e => { if (!c.signal.aborted) fail(e.message); });
    return () => c.abort();
  }, [active]);
  const min = limit && limit.today + "T00:00";
  const issue = !active ? "" :
    start && min && start < min ? "Geçmiş bir gün seçemezsiniz." :
    start && end && start >= end ? "Bitiş, başlangıçtan sonra olmalıdır." :
    start && end && limit && Date.parse(end+"Z") - Date.parse(start+"Z") > limit.maxLeaveDays*86400000
      ? "İzin süresi " + limit.maxLeaveDays + " günü aşamaz." : "";
  return { min, issue, hint: limit ? "Azami izin süresi " + limit.maxLeaveDays + " gün." : error };
}
