import { useState, type FormEvent } from "react";
import { api, endSession, type User, useApp, Title } from "./shared";
import "./accounts.css";

export function AccountSettings() {
  const { user } = useApp();
  return (
    <div className="stack">
      <Title title="Hesabım" />
      <OwnPassword user={user} />
    </div>
  );
}

export function OwnPassword({ user }: { user: User }) {
  const [busy, wait] = useState(false);
  const [error, fail] = useState("");
  async function submit(e: FormEvent<HTMLFormElement>) {
    e.preventDefault();
    if (busy) return;
    const form = e.currentTarget;
    const fields = new FormData(form);
    const currentPassword = fields.get("currentPassword"),
      newPassword = fields.get("newPassword");
    if (newPassword !== fields.get("confirm"))
      return fail("Yeni parolalar eşleşmiyor.");
    if (newPassword === currentPassword)
      return fail("Yeni parola mevcut paroladan farklı olmalıdır.");
    wait(true);
    fail("");
    try {
      await api("/account/password", { currentPassword, newPassword });
      form.reset();
      endSession();
    } catch (err) {
      fail((err as Error).message);
      wait(false);
    }
  }
  return (
    <section className="panel account-panel stack">
      <h2>Parola değiştir</h2>
      <p>
        {user.name} · {user.username} · {user.roleLabel}
        {user.blockName && " · " + user.blockName}
      </p>
      <p>
        Yeni parolanız 12–256 karakter olmalıdır. Kaydettikten sonra tüm
        oturumlarınız kapanır. Yeni parolanızla tekrar giriş yapın.
      </p>
      <form className="stack" onSubmit={submit}>
        <label className="field">
          Mevcut parola
          <input
            type="password"
            name="currentPassword"
            autoComplete="current-password"
            required
            maxLength={256}
          />
        </label>
        <label className="field">
          Yeni parola
          <input
            type="password"
            name="newPassword"
            autoComplete="new-password"
            required
            minLength={12}
            maxLength={256}
          />
        </label>
        <label className="field">
          Yeni parola tekrarı
          <input
            type="password"
            name="confirm"
            autoComplete="new-password"
            required
            minLength={12}
            maxLength={256}
          />
        </label>
        {error && (
          <p role="alert" className="error">
            {error}
          </p>
        )}
        <div className="toolbar">
          <button className="btn primary" disabled={busy}>
            {busy ? "Kaydediliyor…" : "Parolayı değiştir ve çıkış yap"}
          </button>
        </div>
      </form>
    </section>
  );
}
