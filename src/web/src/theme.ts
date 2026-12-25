
export type ThemePreference = "light" | "dark" | "system";

export type ResolvedTheme = "light" | "dark";

let fallbackPreference: ThemePreference = "light";
const STORAGE_KEY = "yys.theme";

const SYSTEM_QUERY = "(prefers-color-scheme: dark)";

export function getThemePreference(): ThemePreference {
  try {
    const saved = localStorage.getItem(STORAGE_KEY);

    if (
      saved === "light" ||
      saved === "dark" ||
      saved === "system"
    ) {
      return saved;
    }
  } catch {
    // Storage may be unavailable.
  }

  return fallbackPreference;
}

export function resolveTheme(
  preference: ThemePreference,
): ResolvedTheme {
  if (preference === "system") {
    return window.matchMedia(SYSTEM_QUERY).matches
      ? "dark"
      : "light";
  }

  return preference;
}

export function applyTheme(
  preference: ThemePreference,
): ResolvedTheme {
  fallbackPreference = preference;
  const resolved = resolveTheme(preference);

  const root = document.documentElement;

  root.dataset.theme = resolved;
  root.dataset.themePreference = preference;
  root.style.colorScheme = resolved;

  window.dispatchEvent(new Event("yys-theme-change"));
  return resolved;
}

export function setThemePreference(
  preference: ThemePreference,
): ResolvedTheme {
  try {
    localStorage.setItem(STORAGE_KEY, preference);
  } catch {
    // The theme still works without persistent storage.
  }

  return applyTheme(preference);
}

export function initializeTheme(): () => void {
  applyTheme(getThemePreference());

  const media = window.matchMedia(SYSTEM_QUERY);

  const handleSystemChange = () => {
    const preference = getThemePreference();

    if (preference === "system") {
      applyTheme(preference);
    }
  };

  const handleStorageChange = (event: StorageEvent) => {
    if (
      event.key === STORAGE_KEY ||
      event.key === null
    ) {
      fallbackPreference = "light";
      applyTheme(getThemePreference());
    }
  };

  media.addEventListener("change", handleSystemChange);

  window.addEventListener(
    "storage",
    handleStorageChange,
  );

  return () => {
    media.removeEventListener(
      "change",
      handleSystemChange,
    );

    window.removeEventListener(
      "storage",
      handleStorageChange,
    );
  };
}
