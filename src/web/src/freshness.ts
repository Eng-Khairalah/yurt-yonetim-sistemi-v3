import { useCallback, useEffect, useMemo, useState } from "react";
import { useLocation } from "react-router-dom";
import { api, endSession, type User } from "./shared";

// Ad düzeltmesi yetkiyi değiştirmez. Hesap, rol ve oturumdaki diğer kapsam
// alanları değiştiğinde eski önbellek ve açık formlar kullanılamaz.
function scope(user: User) {
  return JSON.stringify(
    Object.entries(user)
      .filter(([key]) => key !== "name" && key !== "unread")
      .sort(([a], [b]) => a.localeCompare(b)),
  );
}

export type Reader = <T>(path: string, signal?: AbortSignal) => Promise<T>;

function createCycle(user: User) {
  const controller = new AbortController();
  const { signal } = controller;
  const pending = new Map<string, Promise<unknown>>();
  let identity: Promise<User> | undefined;
  async function check() {
    const session = await api<User>("/session", undefined, signal);
    signal.throwIfAborted();
    if (scope(user) !== scope(session)) {
      endSession();
      throw Error("Oturum yetkileri değişti. Yeniden giriş yapın.");
    }
    return session;
  }

  // Yalnız aynı kullanıcı, sayfa ve yenileme içindeki eşzamanlı GET'ler paylaşılır.
  // Sonuç önbelleğe alınmaz. Aynı kayıt yeniden açıldığında yeni istek gerekir.
  async function read<T>(path: string, subscriber?: AbortSignal): Promise<T> {
    signal.throwIfAborted();
    subscriber?.throwIfAborted();
    identity ??= check();
    const session = await identity;
    signal.throwIfAborted();
    subscriber?.throwIfAborted();
    if (path === "/session") return session as T;
    let task = pending.get(path);
    if (!task) {
      task = api<T>(path, undefined, signal).finally(() =>
        pending.delete(path),
      );
      pending.set(path, task);
    }
    const value = await task;
    signal.throwIfAborted();
    subscriber?.throwIfAborted();
    return value as T;
  }
  return { read, cancel: () => controller.abort() };
}

export function useWorkspaceRefresh(user: User) {
  const { pathname } = useLocation();
  const [online, setOnline] = useState(navigator.onLine);
  const [revision, advance] = useState(0);
  const refresh = useCallback(() => advance((n) => n + 1), []);
  const cycle = useMemo(() => createCycle(user), [user, revision, pathname]);
  useEffect(() => cycle.cancel, [cycle]);

  useEffect(() => {
    let timer: number | undefined;
    // Tek bir sekme değişimi art arda focus ve visibilitychange üretebilir.
    function focus() {
      if (document.hidden || !navigator.onLine) return;
      window.clearTimeout(timer);
      timer = window.setTimeout(refresh, 35);
    }
    function offline() {
      window.clearTimeout(timer);
      setOnline(false);
    }
    function reconnect() {
      window.clearTimeout(timer);
      setOnline(true);
      refresh();
    }
    window.addEventListener("focus", focus);
    window.addEventListener("offline", offline);
    window.addEventListener("online", reconnect);
    document.addEventListener("visibilitychange", focus);
    return () => {
      window.clearTimeout(timer);
      window.removeEventListener("focus", focus);
      window.removeEventListener("offline", offline);
      window.removeEventListener("online", reconnect);
      document.removeEventListener("visibilitychange", focus);
    };
  }, [refresh]);

  return { revision, refresh, online, read: cycle.read };
}
