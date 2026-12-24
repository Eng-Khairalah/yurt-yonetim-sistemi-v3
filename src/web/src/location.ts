import { digits } from "./shared";

const escapeCode = (code: string) => code.replace(/[\\/]/g, "\\$&");

export const roomLabel = (block: string, room: string) =>
  escapeCode(block) + " / " + escapeCode(room);

// SQL'deki yys.LocationLabel ile aynı kaçış düzeni. Açık adresler tam
// bileşenlerle, kısa metinler ise birden çok eşleşmeye izin vererek aranır.
export function locationSearch(input: string) {
  const term = digits(input).trim().toLocaleLowerCase("tr-TR");
  const parts = [""];
  for (let i = 0; i < term.length; i++) {
    if (term[i] === "/") parts.push("");
    else {
      if (term[i] === "\\" && /[\\/]/.test(term[i + 1] ?? "")) i++;
      parts[parts.length - 1] += term[i];
    }
  }
  const exact = parts.length > 1;
  const [building, number, code] = parts.map((part) => part.trim());
  function matches(block?: string, room?: string, bed?: string) {
    if (!block || !room) return false;
    if (!term) return true;
    if (exact)
      return (
        parts.length <= 3 &&
        building === block.toLocaleLowerCase("tr-TR") &&
        number === room.toLocaleLowerCase("tr-TR") &&
        (code === undefined || code === bed?.toLocaleLowerCase("tr-TR"))
      );
    const compact = block + room + (bed ? "-" + bed : "");
    return compact.toLocaleLowerCase("tr-TR").includes(building);
  }
  return { exact, matches, term };
}
