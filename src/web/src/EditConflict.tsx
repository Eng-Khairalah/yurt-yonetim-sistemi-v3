import type { VersionedName } from "./shared";

type Props = {
  latest?: VersionedName;
  load: (current: VersionedName) => void;
  retry: () => void;
};

export function EditConflict({ latest, load, retry }: Props) {
  return (
    <section
      className="wf-version"
      aria-label="Sunucudaki kayıt"
      aria-live="polite"
    >
      <strong>Sunucudaki kayıt</strong>
      {latest ? (
        <>
          <dl className="wf-review">
            {latest.code && (
              <div>
                <dt>Kod</dt>
                <dd>{latest.code}</dd>
              </div>
            )}
            <div>
              <dt>Ad</dt>
              <dd>{latest.name}</dd>
            </div>
          </dl>
          <p>
            Girdiğiniz değerler yukarıda duruyor. Güncel kaydı yükledikten sonra
            yapmak istediğiniz değişiklikleri yeniden girin.
          </p>
          <button
            type="button"
            className="btn"
            onClick={() => {
              if (
                window.confirm(
                  "Değişiklikleriniz silinsin ve güncel kayıt yüklensin mi?",
                )
              )
                load(latest);
            }}
          >
            Güncel kaydı yükle
          </button>
        </>
      ) : (
        <>
          <p>Son sürüm henüz alınamadı. Girdiğiniz değerler korunuyor.</p>
          <button type="button" className="btn" onClick={retry}>
            Güncel kaydı yeniden iste
          </button>
        </>
      )}
    </section>
  );
}
