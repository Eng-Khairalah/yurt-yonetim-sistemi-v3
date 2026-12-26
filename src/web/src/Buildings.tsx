import { RemoveRecord } from "./RemoveRecord";
import { Link } from "react-router-dom";
import { Building2, Plus } from "lucide-react";
import { Title, useApp } from "./shared";
import "./buildings.css";

export function Buildings() {
  const { data, open } = useApp();
  return (
    <div className="stack">
      <Title title="Binalar" subtitle="Doluluk, oda düzeni ve bina yönetimi">
        <button className="btn primary" onClick={() => open("blocks")}>
          <Plus size={18} />
          Yeni bina
        </button>
      </Title>
      {!data.blocks.length && <p>Oda eklemek için önce bir bina oluşturun.</p>}
      <div className="building-grid">
        {data.blocks.map((b) => (
          <article key={b.id} className="panel stack">
            <h2>
              <Building2 aria-hidden size={20} /> {b.code} · {b.name}
            </h2>
            <div>
              <strong>
                {b.occupied} / {b.capacity} dolu
              </strong>{" "}
              · {b.maintenance} bakımda
              <progress
                aria-label={b.name + " doluluk"}
                max={b.capacity || 1}
                value={b.occupied}
              />
            </div>
            <div className="toolbar">
              <Link className="btn" to={"/odalar?bina=" + b.id}>
                Odalar ve yataklar
              </Link>
              <Link
                className="btn"
                to={"/odalar?filter=available&bina=" + b.id}
              >
                {b.available} boş yatak
              </Link>
              <Link className="btn" to={"/kullanicilar?bina=" + b.id}>
                Bina müdürleri
              </Link>
              <Link className="btn" to={"/personel?bina=" + b.id}>
                Personel ve vardiyalar
              </Link>
            </div>
            <div className="toolbar">
              <button
                className="btn primary"
                onClick={() => open("rooms", { blockId: b.id })}
              >
                Oda ekle
              </button>
              <button className="btn" onClick={() => open("blocks", b)}>
                Binayı düzenle
              </button>
              <RemoveRecord kind="Block" record={b} label={b.code + " · " + b.name} />
            </div>
          </article>
        ))}
      </div>
    </div>
  );
}
