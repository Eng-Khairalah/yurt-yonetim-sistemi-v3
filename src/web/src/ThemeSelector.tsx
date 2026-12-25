import { useEffect, useState } from "react";
import { Sun, Moon, Monitor } from "lucide-react";
import { getThemePreference, setThemePreference, type ThemePreference } from "./theme";
import "./theme-selector.css";

export function ThemeSelector() {
  const [preference, setPreference] = useState<ThemePreference>(getThemePreference);
  useEffect(() => {
    const sync = () => setPreference(getThemePreference());
    window.addEventListener("storage", sync);
    window.addEventListener("yys-theme-change", sync);
    return () => {
      window.removeEventListener("storage", sync);
      window.removeEventListener("yys-theme-change", sync);
    };
  }, []);
  const Icon = preference === "dark" ? Moon : preference === "system" ? Monitor : Sun;
  return <div className="theme-selector">
    <Icon aria-hidden="true" />
    <select aria-label="Görünüm teması" title="Görünüm teması" value={preference}
      onChange={event => { const next = event.target.value as ThemePreference; setThemePreference(next); setPreference(next); }}>
      <option value="light">Açık Tema</option>
      <option value="dark">Koyu Tema</option>
      <option value="system">Sistem Teması</option>
    </select>
  </div>;
}
