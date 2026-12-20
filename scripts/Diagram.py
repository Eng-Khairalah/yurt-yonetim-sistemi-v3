"""docs/model.json dosyasındaki mantıksal modeli düzenlenebilir SVG'ye aktarır."""
import json
from html import escape
from pathlib import Path
from xml.etree import ElementTree

docs = Path(__file__).resolve().parents[1] / "docs"
tables = {t["name"]: t for t in json.loads((docs / "model.json").read_text(encoding="utf-8-sig"))}
fk = {(c["ref"], name): c for name, t in tables.items() for c in t["columns"] if c["ref"]}
width, height = 1864, 2020
card = 350
ink, muted, paper = "#142d45", "#415970", "#f5f8fb"
groups = [
    ("Bina ve yatak düzeni", "#155e76", 156, 350, ["Block", "Room", "Bed", "Placement"]),
    ("Konaklama, izin ve geçiş", "#146356", 566, 760, ["Student", "Stay", "LeaveRequest", "GateEvent"]),
    ("Ücret ve ödeme", "#4f498f", 992, 1190, ["FeeType", "Charge", "Payment", "PaymentReversal"]),
    ("Görev, erişim ve denetim", "#84451e", 1376, 1570, ["StaffDuty", "Staff", "Account", "AuditEvent"]),
]
parts = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" viewBox="0 0 {width} {height}" role="img" aria-labelledby="title desc">',
         '<title id="title">Yurt Yönetim Sistemi • Varlık ve ilişki diyagramı</title>',
         '<desc id="desc">Birincil, yabancı ve alternatif anahtarları, alan türlerini ve çoklukları gösteren mantıksal veri modeli.</desc>',
         '<g font-family="Segoe UI, Arial, sans-serif">',
         f'<rect width="{width}" height="{height}" fill="{paper}"/>']
add = parts.append


def label(x, y, s, size=17, color=ink, weight=400, anchor="start"):
    add(f'<text x="{x}" y="{y}" font-size="{size}" fill="{color}" font-weight="{weight}" text-anchor="{anchor}">{escape(s)}</text>')


def rule(x, y, length, color="#d2dde8"):
    add(f'<path d="M{x} {y}h{length}" stroke="{color}"/>')


def entity(name, i, middle, color):
    t = tables[name]
    h = 86 + 26 * len(t["columns"]) + 26 * len(t["keys"]) + (10 if t["keys"] else 0)
    x, y = 52 + i * 470, middle - h // 2
    boxes[name] = x, y, x + card, y + h
    add(f'<g id="{name}" transform="translate({x},{y})">')
    add(f'<rect width="{card}" height="{h}" rx="10" fill="white" stroke="#b8c9d8" stroke-width="1.5"/>')
    add(f'<path d="M0 68V10Q0 0 10 0H340Q350 0 350 10V68Z" fill="{color}"/>')
    label(16, 28, name, 22, "white", 700)
    label(card - 16, 27, f'{t["index"]:02}', 16, "white", 600, "end")
    label(16, 53, t["tr"], 16, "white")
    yy = 68
    for c in t["columns"]:
        if yy > 68:
            rule(12, yy + 4, card - 24, "#edf1f6")
        yy += 26
        key = "PK" if c["n"] == "Id" else "FK" if c["ref"] else ""
        label(15, yy - 1, key, 14, color, 700)
        label(52, yy, c["n"] + (" ?" if c["nullable"] else ""), 17, ink, 600 if key else 400)
        label(card - 16, yy, c["type"], 16, muted, 400, "end")
    if t["keys"]:
        rule(14, yy + 12, card - 28)
        yy += 10
        for j, key in enumerate(t["keys"], 1):
            yy += 26
            label(15, yy, f"AK{j}", 14, color, 700)
            label(60, yy, " + ".join(key), 16, color, 600)
    add("</g>")


def relation(parent, child, via=None):
    col = fk.pop((parent, child))
    a = "0..1" if col["nullable"] else "1"
    b = "0..1" if [col["n"]] in tables[child]["keys"] else "0..*"
    l, t, r, d = boxes[parent]
    L, T, R, D = boxes[child]
    add(f'<g id="FK_{child}_{col["n"]}"><title>{child}.{col["n"]} → {parent}.Id</title>')
    if via:
        x, X, upwards = l + via[0], L + via[1], via[2] < t
        y, Y = (t if upwards else d), (T if via[2] < T else D)
        pts = [(x, y), (x, via[2]), (X, via[2]), (X, Y)]
        labels = [(x+10, y-10 if upwards else y+24, a, "start"),
                  (X+10, Y-10 if via[2] < T else Y+24, b, "start")]
    else:
        x, X = (r, L) if r < L else (l, R)
        y = (t + d) // 2
        pts = [(x, y), (X, y)]
        labels = [(x+11 if x < X else x-11, y-10, a, "start" if x < X else "end"),
                  (X-11 if x < X else X+11, y-10, b, "end" if x < X else "start")]
    for (x, y), (X, Y) in zip(pts, pts[1:]):
        for name, (left, top, right, bottom) in boxes.items():
            assert max(x, X) <= left or min(x, X) >= right or max(y, Y) <= top or min(y, Y) >= bottom, (parent, child, name)
    points = " ".join(f"{x},{y}" for x, y in pts)
    add(f'<polyline points="{points}" fill="none" stroke="#546f89" stroke-linejoin="round" stroke-width="2.4"/>')
    for x, y in [pts[0], pts[-1]]:
        add(f'<circle cx="{x}" cy="{y}" r="4" fill="#546f89" stroke="white" stroke-width="1"/>')
    for x, y, value, anchor in labels:
        label(x, y, value, 18, ink, 700, anchor)
    add("</g>")


boxes = {}
label(52, 47, "YURT YÖNETİM SİSTEMİ     /     MANTIKSAL VERİ MODELİ", 17, muted, 600)
label(52, 97, "Varlık ve ilişki diyagramı", 39, ink, 700)
label(1812, 94, f"{len(tables)} tablo     •     {len(fk)} ilişki     •     SQL Server", 21, muted, 600, "end")
rule(52, 119, 1760)
for j, (title, color, y, mid, names) in enumerate(groups, 1):
    label(52, y, f"{j:02}    {title}", 21, color, 700)
    for pos, name in enumerate(names):
        entity(name, pos, mid, color)
entity("Duty", 0, 1888, groups[-1][1])
assert set(boxes) == set(tables)
relation("Stay", "Placement", (170, 175, 552))
relation("Stay", "GateEvent", (275, 175, 961))
relation("Stay", "Charge", (105, 105, 961))
relation("Duty", "StaffDuty", (175, 175, 1750))
for parent, child in list(fk):
    relation(parent, child)

rule(522, 1775, 1290)
label(522, 1815, "Diyagram nasıl okunur?", 22, ink, 700)
for x, lines in [
    (522, [("PK", "Birincil anahtar"), ("FK", "Yabancı anahtar"), ("AK", "Alternatif aday anahtar"), ("?", "NULL olabilir")]),
    (866, [("1", "Tam bir kayıt"), ("0..1", "En çok bir kayıt"), ("0..*", "Sıfır veya daha çok kayıt"), ("+", "Birleşik anahtar alanları")]),
]:
    for j, (key, desc) in enumerate(lines):
        label(x, 1857 + 33*j, key, 18, ink, 700)
        label(x + 56, 1857 + 33*j, desc, 18, muted)
for j, line in enumerate(["Bir ödemenin en fazla bir iptal kaydı olabilir.",
                          "Her iptal kaydı tek bir ödemeye bağlıdır.",
                          "Bir kullanıcı hesabına bağlı olmayan işlemlerde",
                          "AuditEvent.AccountId boş kalabilir."]):
    label(1272, 1857 + 33*j, line, 18, muted)
add("</g></svg>")
svg = "\n".join(parts) + "\n"
ElementTree.fromstring(svg)
(docs / "er.svg").write_text(svg, encoding="utf-8", newline="\n")
