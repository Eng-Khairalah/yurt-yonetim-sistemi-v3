import {
  createContext,
  useContext,
  useRef,
  useEffect,
  type ReactNode,
} from "react";
import { X, Inbox, AlertCircle, LoaderCircle } from "lucide-react";
import type { Reader } from "./freshness";
import { useLocation } from "react-router-dom";
import { currentPage } from "./Navigation";

export type Row = Record<string, any>;
export type Action =
  | "students"
  | "blocks"
  | "rooms"
  | "beds"
  | "staff"
  | "duties"
  | "assignments"
  | "check-in"
  | "transfer"
  | "check-out"
  | "charges"
  | "payments"
  | "reverse"
  | "leaves"
  | "decide"
  | "delete-draft"
  | "gate";
export type User = {
  id: number;
  username: string;
  role: string;
  name: string;
  roleLabel: string;
  home: "/" | "/bina" | "/ogrenci";
  blockName: string | null;
  canDecideLeave: boolean;
  canDecideMove: boolean;
};
export type VersionedName = {
  id: number;
  name: string;
  version: string;
  code?: string;
};
export type Common = {
  asOf: string;
  blocks: DashboardSummary["blocks"];
  feeTypes: Row[];
  staff: (VersionedName & { code: string })[];
  duties: VersionedName[];
  payments: { id: number; reversalId: number | null }[];
  leaves: { id: number; version: string }[];
};
type PreviewStudent = { id: number; studentId: number; studentName: string };
export type DashboardSummary = {
  asOf: string;
  capacity: number;
  occupied: number;
  available: number;
  overdue: number;
  overdueCount: number;
  pendingLeaves: number;
  activeLeaves: number;
  students: number;
  blocks: {
    id: number;
    code: string;
    name: string;
    physical: number;
    available: number;
    version: string;
    capacity: number;
    occupied: number;
  }[];
  leaves: (PreviewStudent & {
    status: string;
    startAt: string;
    endAt: string;
  })[];
  gates: (PreviewStudent & {
    studentNumber: string;
    direction: string;
    eventAt: string;
  })[];
};
export type Context = {
  user: User;
  open: (kind: Action, row?: Row) => void;
  can: (kind: Action) => boolean;
  refresh: () => void;
  revision: number;
  sync: { read: Reader; busy: boolean; stale: string };
  data: Common;
  beds: Row[];
  summary: DashboardSummary;
  toast: (text: string) => void;
  student?: Row;
  setStudent: (row?: Row) => void;
};
export const AppContext = createContext<Context | null>(null);
export function useApp() {
  const v = useContext(AppContext);
  if (!v) throw Error("Oturum yok");
  return v;
}
export const allowed: (role: string, kind: Action) => boolean = (role) =>
  role === "Yönetici";
export class ApiFailure extends Error {
  constructor(
    message: string,
    public status: number,
    public code: string,
  ) {
    super(message);
  }
}
let token: Promise<string> | undefined;
export function endSession() {
  token = undefined;
  window.dispatchEvent(new Event("sessionend"));
}
export async function api<T = Row>(
  path: string,
  body?: unknown,
  signal?: AbortSignal,
): Promise<T> {
  const init: RequestInit = { signal, credentials: "same-origin" };
  try {
    if (body !== undefined) {
      token ??= api<{ token: string }>("/csrf").then((r) => r.token);
      init.method = "POST";
      init.headers = {
        "Content-Type": "application/json",
        "X-CSRF-TOKEN": await token,
      };
      init.body = JSON.stringify(body);
    }
    const res = await fetch("/api" + path, init);
    signal?.throwIfAborted();
    if (
      ["/login", "/logout"].includes(path) ||
      res.status === 401 ||
      res.status === 403
    )
      token = undefined;
    if (!res.ok) {
      const problem = await res.json().catch(() => ({}));
      if (res.status === 401 && path !== "/login") endSession();
      throw new ApiFailure(
        problem.title || "İşlem gerçekleştirilemedi.",
        res.status,
        problem.code,
      );
    }
    return res.status === 204 ? (undefined as T) : await res.json();
  } catch (e) {
    if (e instanceof ApiFailure || signal?.aborted) throw e;
    token = undefined;
    throw new ApiFailure(
      "Sunucuya ulaşılamadı. Bağlantınızı kontrol edip tekrar deneyin.",
      0,
      "network",
    );
  }
}
export const money = (value: number) =>
  new Intl.NumberFormat("tr-TR-u-nu-latn", {
    style: "currency",
    currency: "TRY",
  }).format(value);
export function date(value?: string | null, time = false) {
  if (!value) return "—";
  const d = new Date(value.length === 10 ? value + "T00:00:00" : value);
  return isNaN(d.getTime())
    ? "—"
    : d.toLocaleString("tr-TR-u-nu-latn", {
        day: "2-digit",
        month: "2-digit",
        year: "numeric",
        ...(time ? { hour: "2-digit", minute: "2-digit" } : {}),
      });
}
export const digits = (str: string) =>
  str
    .replace(/[٠-٩۰-۹]/g, (d) => String(d.charCodeAt(0) & 15))
    .replace(/٫/g, ",");
export const initials = (name: string) =>
  name
    .trim()
    .split(/\s+/)
    .slice(0, 2)
    .map((n) => n[0])
    .join("")
    .toLocaleUpperCase("tr-TR");
export function Title({
  title,
  subtitle,
  children,
}: {
  title: string;
  subtitle?: ReactNode;
  children?: ReactNode;
}) {
  const page = currentPage(useLocation().pathname);
  return (
    <div className="title">
      <div>
        <h1>{title}</h1>
        {page && <div className="muted">{page.help}</div>}
        {subtitle && <div className="muted">{subtitle}</div>}
      </div>
      <div className="toolbar">{children}</div>
    </div>
  );
}
export function Status({ value }: { value: string }) {
  const tone = /İptal|Reddedildi|Gecik|Gecikmiş|Kapalı|Pasif|Borçlu/i.test(
    value,
  )
    ? "red"
    : /Taslak|Bakım|Bekli|Kısmi|Çıkış/i.test(value)
      ? "amber"
      : /Dolu|Ayrıldı|Kapandı/.test(value)
        ? "blue"
        : "mint";
  return <span className={"badge " + tone}>{value}</span>;
}
export const Avatar = ({ name }: { name: string }) => (
  <span aria-hidden className={"avatar tone" + (name.charCodeAt(0) % 4)}>
    {initials(name)}
  </span>
);
export const Empty = ({ text }: { text: string }) => (
  <div className="empty">
    <Inbox />
    {text}
  </div>
);
export const Loading = () => (
  <div className="empty" role="status">
    <LoaderCircle className="spin" />
    Yükleniyor…
  </div>
);
export const Failure = ({
  error,
  retry,
}: {
  error: string;
  retry: () => void;
}) => (
  <div className="empty error" role="alert">
    <AlertCircle />
    {error}
    <button type="button" className="btn" onClick={retry}>
      Tekrar dene
    </button>
  </div>
);
export function Modal({
  title,
  close,
  wide,
  children,
}: {
  title: string;
  close: () => void;
  wide?: boolean;
  children: ReactNode;
}) {
  const ref = useRef<HTMLDialogElement>(null);
  useEffect(() => {
    const d = ref.current!;
    const el = document.activeElement;
    d.showModal();
    const focus = d.querySelector<HTMLElement>(
      "[data-autofocus],input:not([type=hidden]):not([disabled])",
    );
    focus?.focus();
    return () => {
      d.close();
      if (el instanceof HTMLElement) el.focus({ preventScroll: true });
    };
  }, []);
  return (
    <dialog
      ref={ref}
      aria-label={title}
      className={wide ? "wide" : ""}
      onCancel={(e) => {
        e.preventDefault();
        close();
      }}
      onClick={(e) => {
        if (e.target === ref.current) {
          const b = e.currentTarget.getBoundingClientRect();
          if (
            e.clientX < b.left ||
            e.clientX > b.right ||
            e.clientY < b.top ||
            e.clientY > b.bottom
          )
            close();
        }
      }}
    >
      <div className="modal-head">
        <h2>{title}</h2>
        <button
          type="button"
          className="icon-btn"
          onClick={close}
          aria-label="Kapat"
        >
          <X />
        </button>
      </div>
      <div className="modal-body">{children}</div>
    </dialog>
  );
}
