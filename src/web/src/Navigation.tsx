import { useEffect, useRef, useState } from "react";
import { NavLink, useLocation } from "react-router-dom";
import {
  ArrowLeftRight,
  BedDouble,
  Building2,
  CalendarPlus,
  ChartColumn,
  ChevronDown,
  DoorOpen,
  House,
  Info,
  Map,
  PanelLeft,
  ShieldCheck,
  Settings,
  Users,
  UserRoundPlus,
  Wallet,
  Wifi,
  Briefcase,
  type LucideIcon,
} from "lucide-react";
import type { Action } from "./shared";
import "./navigation.css";

type Quick = [Action, string, LucideIcon];
type Destination = {
  to: string;
  label: string;
  icon: LucideIcon;
  help: string;
  actions?: Quick[];
  needsLeave?: boolean;
  needsMove?: boolean;
  capability?: string;
};
type Section = {
  label: string;
  help: string;
  role: "Yönetici" | "Bina Müdürü" | "Öğrenci";
  children: Destination[];
};
const personal = (home: string): Destination => ({
  to: home + "/hesabim",
  label: "Hesabım",
  icon: ShieldCheck,
  help: "Hesap bilgilerinizi inceleyin ve parolanızı değiştirin.",
});
export function HomeLink({ home, children }: { home: string; children: React.ReactNode }) {
  return <NavLink to={home} className="home" aria-label="YYS ana sayfa">{children}</NavLink>;
}
export const sections: Section[] = [
  {
    label: "Binam",
    role: "Bina Müdürü",
    help: "Yalnız görevli olduğunuz bina",
    children: [
      {
        to: "/bina",
        label: "Binam",
        icon: House,
        help: "Bina kapasitesini kontrol edin ve sakinleri bulun.",
      },
      { to: "/bina/ogrenciler", label: "Öğrenciler", icon: Users, help: "Binanızdaki öğrencileri arayın ve bilgilerini inceleyin." },
      {
        to: "/bina/kabul",
        label: "Öğrenci Kabulü",
        icon: UserRoundPlus,
        help: "Binanıza yönlendirilen öğrenciye boş yatak atayın.",
      },
      {
        to: "/bina/odalar",
        label: "Odalar ve Yataklar",
        icon: BedDouble,
        help: "Binanızdaki oda ve yatak durumlarını inceleyin.",
      },
      { to: "/bina/yerlestirmeler", label: "Yerleştirmeler", icon: Map, help: "Etkin yerleşimleri yönetin. Yeni öğrenci için Öğrenci Kabulü sayfasını kullanın." },
      {
        to: "/bina/izinler",
        label: "İzinler",
        icon: CalendarPlus,
        help: "İzin geçmişini inceleyin ve bekleyen talepleri değerlendirin.",
        needsLeave: true,
      },
      {
        to: "/bina/tasima",
        label: "Taşıma Talepleri",
        icon: ArrowLeftRight,
        help: "Yalnız binanızdaki yatak değişikliklerini değerlendirin.",
        needsMove: true,
      },
      { to: "/bina/mali", label: "Ödemeler", icon: Wallet, capability: "Mali",
        help: "Binanızdaki öğrencilerin yerel tahakkuk ve ödemelerini görüntüleyin." },
      { to: "/bina/gecis", label: "Giriş Çıkış", icon: DoorOpen, capability: "Geçiş",
        help: "Binanızdaki öğrencilerin geçişlerini kaydedin." },
      { to: "/bina/internet", label: "İnternet Yönetimi", icon: Wifi, capability: "İnternet",
        help: "Binanızdaki internet başvurularını ve etkin erişimleri yönetin." },
      { to: "/bina/basvuru", label: "Şikâyet ve Öneriler", icon: ShieldCheck, capability: "Başvuru",
        help: "Öğrencilerin binanızla paylaştığı başvuruları yanıtlayın." },
      { to: "/bina/personel", label: "Personel", icon: Users, capability: "Personel",
        help: "Binanızda görevi olan personeli inceleyin." },
      { to: "/bina/vardiya", label: "Görevler", icon: Briefcase, capability: "Personel",
        help: "Binanıza atanan personelin vardiyalarını yönetin." },
      { to: "/bina/rapor", label: "Raporlar", icon: ChartColumn, capability: "Rapor",
        help: "Doluluk, öğrenci ve personel durumunu inceleyin." },
      personal("/bina"),
    ],
  },
  {
    label: "Yurt Yaşamı",
    role: "Öğrenci",
    help: "Kişisel konaklama ve işlemler",
    children: [
      {
        to: "/ogrenci",
        label: "Ana Sayfa",
        icon: House,
        help: "Güncel yerleşiminizi, borcunuzu ve bekleyen izinleri inceleyin.",
      },
      {
        to: "/ogrenci/konaklama",
        label: "Konaklamam",
        icon: BedDouble,
        help: "Kaldığınız binayı, odanızı ve yatağınızı kontrol edin.",
      },
      {
        to: "/ogrenci/izinler",
        label: "İzinlerim",
        icon: CalendarPlus,
        help: "İzin talebi oluşturun ve sonucunu buradan takip edin.",
      },
      {
        to: "/ogrenci/programlar",
        label: "Programlar",
        icon: CalendarPlus,
        help: "Yurt etkinliklerini inceleyin ve açık programlara başvurun.",
      },
      {
        to: "/ogrenci/basvurularim",
        label: "Başvurularım",
        icon: CalendarPlus,
        help: "Program başvurularınızın sonucunu takip edin.",
      },
      {
        to: "/ogrenci/internet",
        label: "İnternet",
        icon: Wifi,
        help: "Demo erişimine başvurun ve bağlantı yönergesini inceleyin.",
      },
      {
        to: "/ogrenci/basvuru",
        label: "Şikâyet ve Önerilerim",
        icon: ShieldCheck,
        help: "Özel başvurunuzu doğrudan yurt müdürüne iletin ve yanıtları okuyun.",
      },
      {
        to: "/ogrenci/tasima",
        label: "Oda / Yatak Değişikliği",
        icon: ArrowLeftRight,
        help: "Boş yataklardan birini seçin ve talebinizin sonucunu izleyin.",
      },
      {
        to: "/ogrenci/ucretler",
        label: "Ücretlerim",
        icon: Wallet,
        help: "Tahakkuklarınızı inceleyin, deneme ödemesi yapın ve makbuzlarınızı görüntüleyin.",
      },
      personal("/ogrenci"),
    ],
  },
  {
    label: "Yurt",
    role: "Yönetici",
    help: "Günlük durum ve barınma işlemleri",
    children: [
      {
        to: "/",
        label: "Genel Bakış",
        icon: House,
        help: "Günlük doluluk, tahsilat ve açık işleri inceleyin.",
      },
      {
        to: "/ogrenciler",
        label: "Öğrenciler",
        icon: Users,
        help: "Öğrenci bilgilerini ve kişisel kayıt geçmişini inceleyin.",
        actions: [["students", "Yeni öğrenci", UserRoundPlus]],
      },
      {
        to: "/binalar",
        label: "Binalar",
        icon: Building2,
        help: "Bina doluluğunu inceleyin, odaları ve müdürleri yönetin.",
        actions: [["blocks", "Yeni bina", Building2]],
      },
      {
        to: "/odalar",
        label: "Odalar",
        icon: BedDouble,
        help: "Binalara göre odaları, boş yatakları ve bakım durumunu inceleyin.",
      },
      {
        to: "/yerlestirmeler",
        label: "Yerleştirmeler",
        icon: ArrowLeftRight,
        help: "Öğrencilerin yatak atamalarını ve oda değişikliklerini takip edin.",
        actions: [
          ["check-in", "Yatak ata", BedDouble],
          ["transfer", "Oda değiştir", ArrowLeftRight],
        ],
      },
    ],
  },
  {
    label: "İşlemler",
    role: "Yönetici",
    help: "Ödemeler, izinler ve hareketler",
    children: [
      {
        to: "/inceleme",
        label: "İnceleme Sırası",
        icon: ShieldCheck,
        help: "Bekleyen işleri türüne göre süzün ve sonuçlanan kararları inceleyin.",
      },
      {
        to: "/odemeler",
        label: "Ödemeler",
        icon: Wallet,
        help: "Ücretleri, kalan borcu ve tahsilat makbuzlarını kontrol edin.",
        actions: [["payments", "Ödeme al", Wallet]],
      },
      {
        to: "/programlar",
        label: "Programlar",
        icon: CalendarPlus,
        help: "Etkinlikleri ve katılım taleplerini yönetin.",
      },
      {
        to: "/internet",
        label: "İnternet Yönetimi",
        icon: Wifi,
        help: "Başvuruları değerlendirin ve erişim durumunu yönetin.",
      },
      {
        to: "/basvuru",
        label: "Özel Başvurular",
        icon: ShieldCheck,
        help: "Öğrenciye yanıt verin ve çözüm sürecini kaydedin.",
      },
      {
        to: "/tasima",
        label: "Taşıma Talepleri",
        icon: ArrowLeftRight,
        help: "Yerel ve binalar arası talepleri inceleyin.",
      },
      {
        to: "/izinler",
        label: "İzinler",
        icon: CalendarPlus,
        help: "İzin taleplerini inceleyin ve bekleyen başvuruları karara bağlayın.",
        actions: [["leaves", "İzin talebi oluştur", CalendarPlus]],
      },
      {
        to: "/giris-cikis",
        label: "Giriş Çıkış",
        icon: DoorOpen,
        help: "Yurt giriş ve çıkış hareketlerini kaydedin.",
      },
    ],
  },
  {
    label: "Yönetim",
    role: "Yönetici",
    help: "Ekip, raporlar ve hesap erişimi",
    children: [
      {
        to: "/personel",
        label: "Personel ve Görevler",
        icon: Briefcase,
        help: "Personel, görev ve çalışma kayıtlarını düzenleyin.",
      },
      {
        to: "/raporlar",
        label: "Raporlar",
        icon: ChartColumn,
        help: "Seçili gün ve bina için raporları inceleyin.",
      },
      {
        to: "/kullanicilar",
        label: "Kullanıcılar",
        icon: ShieldCheck,
        help: "Hesapların erişimini, bina kapsamını ve karar yetkilerini yönetin.",
      },
      {
        to: "/ayarlar",
        label: "Yurt Ayarları",
        icon: Settings,
        help: "Kabul ücretini, vadeyi ve azami izin süresini ayarlayın.",
      },
      personal(""),
    ],
  },
];
export const destinations = (role: string, leave = false, move = false, rights: string[] = []) =>
  sections
    .filter((s) => s.role === role)
    .flatMap((s) => s.children)
    .filter((p) => (!p.needsLeave || leave) && (!p.needsMove || move)
      && (!p.capability || rights.includes(p.capability)));
export function currentPage(path: string) {
  const root = "/" + path.split("/")[1];
  return destinations("Yönetici").find((p) => p.to === root);
}
function Item({ item, compact }: { item: Destination; compact: boolean }) {
  const pop = useRef<HTMLDivElement>(null);
  const trigger = useRef<HTMLButtonElement>(null);
  const Icon = item.icon;
  return (
    <div className="rail-item">
      <NavLink
        to={item.to}
        end={["/", "/ogrenci", "/bina"].includes(item.to)}
        aria-label={item.label}
        data-tip={item.label + " · " + item.help}
      >
        <Icon size={19} aria-hidden />
        {!compact && item.label}
      </NavLink>
      {!compact && (
        <>
          <button
            ref={trigger}
            className="icon-btn"
            aria-label={item.label + " hakkında"}
            data-tip={item.help}
            onClick={() => {
              const el = pop.current!,
                rect = trigger.current!.getBoundingClientRect();
              el.style.left =
                Math.max(8, Math.min(innerWidth - 296, rect.right + 5)) + "px";
              el.style.top =
                Math.max(8, Math.min(innerHeight - 140, rect.top)) + "px";
              el.togglePopover();
            }}
          >
            <Info size={16} />
          </button>
          <div popover="auto" className="rail-info" ref={pop}>
            {item.help}
          </div>
        </>
      )}
    </div>
  );
}
export function Navigation({
  role,
  leave = false,
  move = false,
  rights = [],
  compact = false,
  resize,
  map,
}: {
  role: string;
  leave?: boolean;
  move?: boolean;
  rights?: string[];
  compact?: boolean;
  resize?: () => void;
  map?: () => void;
}) {
  const { pathname } = useLocation();
  const [hidden, toggle] = useState<string[]>([]);
  const active =
    role === "Yönetici"
      ? currentPage(pathname)
      : destinations(role, leave, move, rights).find((p) => p.to === pathname);
  useEffect(() => {
    toggle((h) =>
      h.filter(
        (key) =>
          !sections.find((s) => s.label === key)?.children.includes(active!),
      ),
    );
  }, [active]);
  return (
    <div className="rail-content">
      {resize && (
        <button
          className="rail-resize"
          onClick={resize}
          aria-label={compact ? "Menüyü genişlet" : "Menüyü daralt"}
          aria-expanded={!compact}
        >
          <PanelLeft size={21} />
          {!compact && "Menüyü daralt"}
        </button>
      )}
      <div role="navigation" className="rail-nav" aria-label="Ana menü">
        {sections
          .filter((s) => s.role === role)
          .map((group) => {
            const expanded = compact || !hidden.includes(group.label);
            const selected = active && group.children.includes(active);
            return (
              <section key={group.label}>
                {!compact && (
                  <button
                    className="rail-group"
                    aria-expanded={expanded}
                    onClick={() =>
                      toggle((h) =>
                        expanded
                          ? [...h, group.label]
                          : h.filter((k) => k !== group.label),
                      )
                    }
                  >
                    {group.label}
                    {selected && !expanded && " · " + active.label}
                    <ChevronDown size={16} />
                  </button>
                )}
                {expanded && (
                  <>
                    {!compact && <small>{group.help}</small>}
                    {group.children
                      .filter(
                        (item) =>
                          (!item.needsLeave || leave) &&
                          (!item.needsMove || move) &&
                          (!item.capability || rights.includes(item.capability)),
                      )
                      .map((item) => (
                        <div key={item.to}>
                          <Item item={item} compact={compact} />

                        </div>
                      ))}
                  </>
                )}
              </section>
            );
          })}
      </div>
      {map && (
        <button className="rail-map" onClick={map} aria-label="Menü haritası">
          <Map size={20} />
          {!compact && "Menü haritası"}
        </button>
      )}
    </div>
  );
}
