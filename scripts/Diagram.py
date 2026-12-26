"""Doğrulanmış modelden Türkçe veri sözlüğü ve iki ER görünümü oluşturur."""
import json
from html import escape
from pathlib import Path
from xml.etree import ElementTree

docs = Path(__file__).resolve().parents[1] / "docs"
tables = {t["name"]: t for t in json.loads((docs / "model.json").read_text(encoding="utf-8-sig"))}
groups = [
    ("Yerleşim", "Block Room Bed Placement"),
    ("Öğrenci ve konaklama", "Student Stay Admission DepartureRequest"),
    ("İzin ve hareket", "GateEvent LeaveRequest LeaveStatusHistory MoveRequest"),
    ("Ücretler", "FeeType Charge Payment PaymentReversal"),
    ("Personel ve kimlik", "Staff Duty StaffDuty Account"),
    ("İzleme", "AccountAssignmentHistory AuditEvent Notification PaymentIntent"),
    ("Başvurular", "ServiceTicket TicketReply InternetAccess InternetEvent"),
    ("Programlar", "Program ProgramAudience ProgramPoster ProgramApplication"),
    ("Yurt politikası ve bina yetkileri", "ResidencePolicy BlockDelegation"),
]
names = [n for _, row in groups for n in row.split()]
assert len(names) == len(set(names)) and set(names) == set(tables)
fields = [c for t in tables.values() for c in t["columns"]]
links = [c for c in fields if c["ref"]]
summary = f"{len(tables)} tablo · {len(fields)} alan · {len(links)} yabancı anahtar"
# Bu beş dizin yalnız NULL değerleri dışlar. Diğer filtreler geçmişte tekrara izin verir.
unique_when_present = {
    ("Account", "StudentId"), ("Account", "StaffId"), ("StaffDuty", "PreviousId"),
    ("Admission", "StayId"), ("MoveRequest", "NewPlacementId"),
}
def single_reference(table, column):
    return [column] in tables[table]["keys"] or (table, column) in unique_when_present

dictionary = [
    "# Mantıksal veri sözlüğü", "", summary, "",
    "Her tablonun birincil anahtarı Id alanıdır. ? boş bırakılabilen alanı gösterir. "
    "Okun sağındaki tabloya Id üzerinden başvurulur. Ek anahtarlar tüm satırlarda geçerlidir. "
    "Koşullu tekillik kuralları ayrıca açıklanır.", "",
    "|Tablo|Bir satır|Ek anahtarlar|Alanlar|", "|---|---|---|---|",
]
mmd, edges = ["erDiagram"], []
for name, t in tables.items():
    mmd.append(f"    {name} {{")
    descriptions = []
    for c in t["columns"]:
        col, ref = c["n"], c["ref"]
        marker = "?" if c["nullable"] else ""
        key = " PK" if col == "Id" else " FK" if ref else ""
        kind = c["type"].split("(")[0]
        mmd.append(f'        {kind} {col}{key} "{c["type"]}{marker}"')
        desc = f'{col} {c["type"]}{marker}'
        if ref:
            assert ref in tables
            desc += " → " + ref
            parent = "|o" if c["nullable"] else "||"
            single = single_reference(name, col)
            child = "o|" if single else "o{"
            edges.append(f"    {ref} {parent}..{child} {name} : {col}")
        descriptions.append(desc)
    mmd.append("    }")
    keys = " veya ".join(" + ".join(k) for k in t["keys"]) or "—"
    dictionary.append(f'|{name}|{t["tr"]}|{keys}|{"<br>".join(descriptions)}|')
dictionary += ["", "## Koşullu anahtarlar ve geçmiş", "",
    "- Bir öğrencinin aynı anda tek açık konaklaması vardır. Yerleştirmede hem yatak hem konaklama için tek açık aralık bulunabilir.",
    "- Kullanıcı adı tekildir. StaffId ve StudentId yalnız dolu olduklarında tekildir. Öğrenci hesabı personele bağlanmaz. Bina müdürünün kapsamı tek binadır.",
    "- StaffDuty.PreviousId, Admission.StayId ve MoveRequest.NewPlacementId doluysa tekildir. Bir önceki kayda, kabul edilen konaklamaya veya yeni yerleştirmeye en fazla bir satır bağlanır.",
    "- İptal edilen vardiya saklanır. Etkin vardiyada StaffId, StartAt ve AssignmentId birlikte tekildir. Aralık çakışması ayrıca denetlenir.",
    "- Aynı hesap için teslim edilmemiş ve iptal edilmemiş ödeme isteği en fazla bir tanedir. İptal ayrı kayıttır. Bakiye tahakkuk ve geçerli makbuzlardan türetilir.",
    "- AuditEvent.RecordId farklı varlıkları gösterdiğinden tek bir tabloya başvurmaz. Geçmişte silinmiş izin taslağının izi de korunur.",
    "- dbo.SchemaMigration ve dbo.SeedVersion teknik tablolardır. İş tablosu sayısına katılmaz.",
    "", "Kaynak model.json dosyasıdır. scripts/Verify.ps1 -Relations ile alan ve bağlantılar SQL Server kataloğuna karşı doğrulanır. scripts/Diagram.py bu sözlüğü ve iki diyagramı üretir."]
width = 2152
height = 156 + sum(128 + 26*max(len(tables[n]["columns"]) for n in row.split()) for _, row in groups)
svg = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {width} {height}" width="{width}" height="{height}" role="img" aria-labelledby="title">',
       '<title id="title">Yurt Yönetim Sistemi · İlişkisel veri modeli</title>',
       '<rect width="100%" height="100%" fill="#f3f7fa"/>',
       '<g font-family="Segoe UI, Arial, sans-serif">']
def label(x, y, text, size=16, color="#163447", bold=400):
    svg.append(f'<text x="{x}" y="{y}" fill="{color}" font-size="{size}" font-weight="{bold}">{escape(text)}</text>')

label(32, 52, "Yurt Yönetim Sistemi", 35, bold=700)
label(32, 94, summary, 22, "#075e58", 600)
label(630, 94, "PK  Birincil anahtar     ?  Boş olabilir     →  Üst tablonun Id alanı     Üzerine gelince alt kayıt sayısı görünür. Tıklayarak üst tabloya geçin.", 19)
y = 130
for i, (title, row) in enumerate(groups):
    color = ["#14546a", "#146157", "#414c85", "#824425"][i % 4]
    label(32, y+28, f"{i+1:02}   {title}", 23, color, 700)
    depth = max(len(tables[n]["columns"]) for n in row.split())
    for j, name in enumerate(row.split()):
        x = 32 + j*526
        svg.append(f'<g id="{name}"><rect x="{x}" y="{y+44}" width="508" height="{72+26*depth}" rx="12" fill="white" stroke="#c6d6df"/>')
        label(x+16, y+76, name, 21, color, 700)
        for k, c in enumerate(tables[name]["columns"]):
            line = y+108+26*k
            label(x+16, line, c["n"], 16, bold=600)
            label(x+212, line, c["type"]+("?" if c["nullable"] else ""), 15, "#425c70")
            if c["ref"]:
                ref = c["ref"]
                limit = "1" if single_reference(name, c["n"]) else "*"
                svg.append(f'<a href="#{ref}" data-max="{limit}"><title>{ref}.Id · 0..{limit}</title>')
                label(x+(310 if len(ref) > 19 else 351), line, "→ "+ref, 13 if len(ref) > 15 else 15, "#006760", 600)
                svg.append("</a>")
            elif c["n"] == "Id":
                label(x+351, line, "PK", 15, color, 700)
        svg.append("</g>")
    y += 128+26*depth
svg.append("</g></svg>")
ElementTree.fromstring("\n".join(svg))
assert len(edges) == len(links)
for filename, lines in [("dictionary-tr.md", dictionary), ("er.mmd", mmd+edges), ("er.svg", svg)]:
    (docs / filename).write_bytes(("\n".join(lines)+"\n").encode())
print(f"{len(tables)} tablo, {len(fields)} alan, {len(edges)} FK")
