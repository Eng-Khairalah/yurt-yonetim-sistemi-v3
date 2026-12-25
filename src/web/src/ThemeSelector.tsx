import { useEffect, useRef, useState } from "react";
import { Sun, Moon, Monitor, Check } from "lucide-react";
import { getThemePreference, setThemePreference, type ThemePreference } from "./theme";
import "./theme-selector.css";

const options = [
  { value: "light", label: "Açık Tema", Icon: Sun },
  { value: "dark", label: "Koyu Tema", Icon: Moon },
  { value: "system", label: "Sistem Teması", Icon: Monitor },
] as const;

export function ThemeSelector() {
  const [preference, setPreference] = useState<ThemePreference>(getThemePreference);
  const [open, setOpen] = useState(false);
  const root = useRef<HTMLDivElement>(null);
  const trigger = useRef<HTMLButtonElement>(null);
  useEffect(() => {
    const sync = () => setPreference(getThemePreference());
    window.addEventListener("storage", sync);
    window.addEventListener("yys-theme-change", sync);
    return () => {
      window.removeEventListener("storage", sync);
      window.removeEventListener("yys-theme-change", sync);
    };
  }, []);
  useEffect(() => {
    if (!open) return;
    const outside = (event: PointerEvent) => {
      if (!root.current?.contains(event.target as Node)) setOpen(false);
    };
    const escape = (event: KeyboardEvent) => {
      if (event.key === "Escape") { setOpen(false); trigger.current?.focus(); }
    };
    document.addEventListener("pointerdown", outside);
    document.addEventListener("keydown", escape);
    return () => {
      document.removeEventListener("pointerdown", outside);
      document.removeEventListener("keydown", escape);
    };
  }, [open]);
  const current = options.find(option => option.value === preference) ?? options[0];
  const Icon = current.Icon;
  return <div className="theme-selector" ref={root}>
    <button ref={trigger} type="button" className="icon-btn theme-trigger"
      aria-label={"Görünüm teması: " + current.label} title={current.label}
      aria-expanded={open} onClick={() => setOpen(value => !value)}>
      <Icon aria-hidden="true" />
    </button>
    {open && <div className="theme-options" role="group" aria-label="Görünüm teması">
      {options.map(({value,label,Icon: OptionIcon}) => <button key={value} type="button"
        aria-pressed={preference === value} onClick={() => {
          setThemePreference(value); setPreference(value); setOpen(false); trigger.current?.focus();
        }}>
        <OptionIcon aria-hidden="true" /><span>{label}</span>
        {preference === value && <Check aria-hidden="true" />}
      </button>)}
    </div>}
  </div>;
}
