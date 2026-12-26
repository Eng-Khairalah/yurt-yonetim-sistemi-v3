# Bağımsız kalite incelemesi

[Sonuçlar ve yeniden sınamalar](qa-results-tr.md) · [Şema eki](qa-schema-tr.md) · [Yerel ve dış senaryolar](qa-verification-tr.md)

Başlangıç 0accfdc. İkinci incelemenin düzeltmeleri esas alındı. İzin çakışması onayda engellenir. Ödeme geçmişi düz metin olarak vardır. Dış TestSprite senaryoları çalıştırılmadı. Yerel testler ayrıca kaydedilir. Eski 26 bulgu bu 22 kayıttan ayrıdır.

| Kimlik | Önem | Bileşen | Sınama | Durum |
|---|---|---|---|---|
| BUG-01 | Yüksek | Workflow, Buildings | 409 sonrası üç kapatma yolu ve yeniden kayıt | Doğrulandı. duplicate-close.spec.ts Chrome 1/1 geçti. Oda ve yatak için 409 sonrasında Vazgeç, Kapat ve Escape ile çıkıldı. Yeni kayıtlar yenileme sonrası okundu. TypeScript ve ESLint geçti. |
| BUG-02 | Orta | PortalLeaves, tr_LeavePolicy | Taslak, gönderim ve onayda çakışma | Doğrulandı. 0079, procedures.sql ve leave-policy.spec.ts. Çakışma 409, bitişik süre kabul edilir. |
| BUG-03 | Orta | StudentLedger, Operations | Öğrenci ve yönetim için makbuz açma ve yazdırma | Doğrulandı. BUG-03 ve BUG-21 için receipts.spec.ts 3/3 geçti. Öğrenci ve yönetici makbuzları, yalnız makbuzu içeren baskı görünümü, Chrome PDF üretimi ve İstanbul zamanı doğrulandı. TypeScript ve ESLint geçti. |
| BUG-04 | Orta | main, shared | Tarayıcı dilinden bağımsız Türkçe doğrulama | Doğrulandı. validation-tr.spec.ts Chrome 3/3 geçti. en-US, ar-SA ve tr-TR oturum açma alanlarında ilk hataya odak, erişilebilir Türkçe açıklama ve düzeltme sonrası uyarının kalkması sınandı. Ortak doğrulama tüm formlarda kullanılır. |
| BUG-05 | Orta | Workflow, Writes, Student | Telefon biçimi ve isteğe bağlı boş değer | Doğrulandı. 0091, phone.spec.ts ve geri alınan SQL güncellemesi. Boş telefon isteğe bağlı. Ulusal 10 hane, ön sıfırlı 11 hane ve + ile uluslararası 8–15 hane kabul edilir. |
| BUG-06 | Orta | PortalLeaves, Workflow, usp_Decide | Ret gerekçesini saklama ve gösterme | Doğrulandı. 0080 ile eski kayıtlar korunur. Yeni retlerde boş açıklama reddedildi, öğrenci ekranında ve yönetim listesinde gerekçe görüldü. |
| BUG-07 | Düşük | ReviewQueue, PortalLeaves | Süresi geçen bekleyen izinleri ayırma | Doğrulandı. 0081 ve review-queue.spec.ts. İstanbul saatinde bitiş geçince durum korunur, inceleme ve izin listesinde Süresi doldu uyarısı görünür. |
| BUG-08 | Düşük | CalendarField, Workflow | Geçmiş gün ve ters tarih açıklaması | Doğrulandı. portal-leave-ui.spec.ts ile geri ok, yazılı geçmiş gün ve ters saat. |
| BUG-09 | Düşük | Workflow, StudentLedger | Geçersiz tutar için açıklama | Doğrulandı. amount-errors.spec.ts Chrome 2/2 geçti. Sıfır, negatif, metin, fazla ondalık ve bakiyeyi aşan tutarlar engellendi. Düzeltince erişilebilir hata kayboldu. |
| BUG-10 | Düşük | Accounts | Hesaba uygun kişi bulunamadığında yönlendirme | Doğrulandı. person-empty.spec.ts Chrome 1/1 geçti. Boş personel yanıtı kontrollü örnekle, eşleşmeyen arama gerçek API ile sınandı. Onay için kişi seçme gereği düğmeye bağlandı. |
| BUG-11 | Düşük | Operations | On iki raporu dışa aktarma | Doğrulandı. report-export.spec.ts 2/2 geçti. On iki sorguda satır sayısı, CSV başlıkları, Türkçe ondalık gösterimi, tırnak ve formül başlangıcı sınandı. TypeScript ve ESLint geçti. |
| BUG-12 | Düşük | Navigation, Directory | 390 ve 768 pikselde sütunlara ve hesaba erişim | Doğrulandı. responsive-lists.spec.ts Chrome 2/2 geçti. 390×844 ve 768×1024 ekranlarda Oda ve Öğrenci kartları, alan başlıkları, taşma, işlemler ve hesap menüsü doğrulandı. |
| BUG-13 | Düşük | Navigation, shared | Fare ve klavye ipuçları | Doğrulandı. tooltips.spec.ts Chrome 1/1 geçti. Bilgi simgesinde fare, tıklama, hesap odağı, Escape ve dar menüde ekran sınırları doğrulandı. |
| BUG-14 | Düşük | Directory, RoomInfo | Doluluk sayı ve göstergesi | Doğrulandı. room-fill.spec.ts Chrome 1/1 geçti. Odaların kapasitesi, dolu yatak sayısı, görünür yüzde ve çubuk değerleri karşılaştırıldı. TypeScript ve ESLint geçti. |
| BUG-15 | Düşük | Workflow, shared | Uzunluk sınırını görünür kılma | Doğrulandı. length-hint.spec.ts Chrome 2/2 geçti. 12 ve 240 karaktere ulaşma uyarısı ve kısaltma sonrası güncel sayaç doğrulandı. Boş değer tipi düzeltildikten sonra TypeScript ve ESLint geçti. |
| BUG-16 | Düşük | Workflow, Programs, Accounts, Navigation | Geçiş metni, vazgeçme, kapalı program, arama ve sütun başlıkları | Doğrulandı. consistency.spec.ts Chrome 1/1 geçti. Geçiş eylemi, hesap başlıkları ve izin iptali gerçek sayfalarda, kapanmış kayıt ve çakışan arama kontrollü yanıtlarla doğrulandı. Takvim odağı kaybolunca kayan Vazgeç düğmesi düzeltildi. 22 bulgunun hedefli kontrolleri bitti. |
| BUG-17 | Yüksek | usp_CheckIn, Admissions | Ayarlanabilir tarife ve tek işlemde tek tahakkuk | Doğrulandı. 0076–78, policy.spec.ts, admission.spec.ts, admission-rollback.sql ve iki TX02 yarışı. |
| BUG-18 | Yüksek | tr_LeavePolicy, PortalLeaves | Ayarlanabilir izin üst sınırı | Doğrulandı. leave-policy.spec.ts iki ve üç günlük sınırları taslak, gönderim ve onayda değiştirdi. |
| BUG-19 | Orta | usp_Charge, tr_Charge, tr_Stay, Workflow | Açık konaklamada gelecek ay ve erken ayrılış | Doğrulandı. 0075, procedures.sql ve context.spec.ts. İleri ay, vade, 409, yeniden okuma ve borçlu ayrılış. |
| BUG-20 | Orta | Portal, BuildingRooms, Admissions, Program | Bina yetki sınırları ve yazma yasakları | Doğrulandı. 0082–0090, local-beds ve block-* testleri. Yetki verme, geri alma, eski oturum reddi ve bina sınırı yerel Chrome ve API ile sınandı. |
| BUG-21 | Düşük | StudentLedger | Ödeme zamanının doğru gösterimi | Doğrulandı. receipts.spec.ts ile tarih, gece yarısı ve saat dilimli İstanbul zamanı doğrulandı. |
| BUG-22 | Düşük | PortalLeaves | Geri çekme onayı | Doğrulandı. portal-leave-ui.spec.ts ile vazgeçme ve onay sonrası yenileme, zaman çizelgesi ve bildirim. |

## Rol ve yetki matrisi

| İşlem | Yurt Müdürü | Bina Müdürü | Öğrenci |
|---|---|---|---|
| Bina, oda, yatak tanımı ve kullanıcı yetkisi | Yönetir | Değiştiremez | Yok |
| Kabul, ayrılış, giriş çıkış | Yönetir | Kendi binası | Kendi kaydını görür |
| Taşıma | Binalar arası dahil | Yalnız bina içinde | Başvurur |
| İzin, şikâyet, öneri ve internet | Yönetir | Kendi binasında yönetir | Kendi başvurusu |
| Personel ve görev dağıtımı | Yönetir | Atanan personel | Yok |
| Doluluk, öğrenci ve personel raporları | Tüm binalar | Kendi binası | Yok |
| Tahakkuk ve ödeme | Yönetir | Kendi binasında salt okunur | Kendi bakiyesi ve deneme ödemesi |
| Tarife ve izin sınırı | Ayarlar | Değiştiremez | Değiştiremez |

Bina müdürünün kapsamı etkin atamasına ve aşağıda açıklanan devredilmiş haklara bağlıdır. Yetki verme veya geri alma yalnız yurt müdüründedir.

## Kabul tarifesi

Yurt Müdürü, Yönetim menüsünde Yurt ayarları sayfasından ücreti ve vadeyi günceller. İlk değerler 1.000 TL ve 7 gündür. Vade, giriş gününe eklenir. Her iki kabul yordamı da aynı işlem içinde giriş ayına bir Yurt tahakkuku yazar. Aynı öğrenci tekrar kabul edildiğinde yeni konaklama ayrı ücret doğurur. Geçmiş tutarlar ve eski teslim verileri değişmez.

GET ve POST /api/residence-policy yalnız Yurt Müdürü içindir. Aynı değerler sürümü değiştirmez. Eski sürümle kayıt 409 döndürür. İzin sınırı ilk kurulumda 15 gündür. Süre denetimi BUG-18 satırında ayrıca izlenir.

GET /api/leave-policy oturum açan kişiye yalnız gün sınırını ve İstanbul tarihini döndürür. Bir gün 24 saattir. Sınıra tam eşit süre geçerlidir. Yeni taslaklar, gönderimler ve onaylar diğer taslak, bekleyen ve onaylı kayıtlarla karşılaştırılır. Önceki kayıtlar değiştirilmez. Çakışan eski talepler geri çekilebilir veya reddedilebilir.

## BUG-20 uygulama sınırları

Yurt Müdürü hesap ekranında Yetki ile izin ve taşımayı, Bina erişimi ile altı ek hakkı ayrı ayrı açıp kapatır. Değişiklik oturumu geçersiz kılar. Yeni atama eski binadaki hakları devralmaz. Menü, rol denetimi ve SQL oturum kapsamı birlikte çalışır.

- Mali yalnız yerel okuma sağlar. Geçiş ve Rapor ayrı yetkilerdir. Yerel son karar için kaynak ve hedef aynı binada olmalıdır. Kaynak müdürü binalar arası talep açabilir.
- Personel, binada devam eden veya yaklaşan görevi olan personeli kapsar. İlk görevlendirme, hesap ve oda oluşturma merkezdedir. Müdür kendi odasına yatak ekleyebilir.
- Başvuru, yalnız öğrencinin oluştururken paylaştığı ve aynı binada kaldığı başvurulara yanıt verir. Geçmiş kayıtlar, paylaşılmayan başvurular ve bina müdürü hakkındaki şikâyetler özeldir.
- İnternet yalnız binanın etkin konaklamalarındaki açık hizmetleri kapsar. Önceki yerleşime ait olay açıklamaları gösterilmez. Öğrenci onayı, durum geçişleri ve sürüm denetimi korunur.
