# Kalite güvencesi · Yerel senaryolar ve dil denetimi

## TestSprite için bağımsız kabul deneyi

TestSprite çalıştırılmadı. Dış erişim açılmadı. Paketi yeni bir dizine çıkarın ve PowerShell 7 ile Uygulama dizinine girin. İlk kurulumda daha önce kullanılmamış bir YYS_V3_Test_ adı seçin. Kurulmuş deneme hedefinde yalnız başlatma komutunu kullanın.

```powershell
./scripts/Setup.ps1 -Database YYS_V3_Test_Acceptance111 -SamplePrograms
./scripts/Start.ps1 -Database YYS_V3_Test_Acceptance111 -Port 5511
./scripts/Start.ps1 -Database YYS_V3_Test_Acceptance111 -Port 5511 -Stop
```

Başlatma çıktısındaki adresi kontrol edin. Beklenen adres http://127.0.0.1:5511 olup port doluysa değişebilir. Parolalar yalnız yerel .local/YYS_V3_Test_Acceptance111.json dosyasındadır. Dosyayı yerel metin düzenleyicide açın. Parolaları senaryo metnine, kayda veya ekran görüntüsüne koymayın. Her rol için ayrı tarayıcı oturumu kullanın.

| Kimlik | Hesap ve önkoşul | Eylem ve beklenen sonuç |
|---|---|---|
| TS01 | admin, açık tarihler ve iki deneme afişi | Tüm yurda ve tek binaya program açın. Afişi değiştirip yeniden başlatın. Hedef kitle ve son görsel korunur. |
| TS02 | ogrenci, ogrenci2 ve açık program | Ana Sayfa üzerinden başvurun. İkinci gönderim engellenir. Başvurularım sonucu gösterir. Hedef dışındaki programa doğrudan gönderim başarısız olur. |
| TS03 | admin ve yeni sentetik öğrenci | Bağı olmayan kayıtta silmeyi, geçmişi olanda arşivi kontrol edin. Etkin konaklamada silme yapılamaz. |
| TS04 | admin iki öğrenciyi aynı binaya yönlendirir | bina-a kendi yönlendirmesini açar, birine yatak verir ve diğerini gerekçeyle reddeder. bina-b aynı ayrıntıya erişemez. |
| TS05 | bina-a, boş ve dolu yataklar | Oda seçin, yatak ekleyin, bakım durumunu değiştirin. Dolu yatak korunur. Yeni oda yalnız admin tarafından açılır. |
| TS06 | ogrenci ve bina-a | İzin gönderin. Müdür tarih ve durumla arasın, reddetsin. Gerekçe ve geçmiş kalır. Müdür öğrenci satırından taslak veya doğrudan gönderim seçebilir. |
| TS07 | bina-a, atanmış personel ve etkin sakin | Görev ekleyin, geçiş girin, ödeme ve makbuzu okuyun. Tahakkuk ve iptal engellenir. Raporun CSV dosyasında yabancı bina bulunmaz. |
| TS08 | ogrenci ve bina-a | Paylaşımlı şikâyeti yanıtlayın. Özel başvuru müdüre görünmez. İnternet talebini etkinleştirin. Gerçek bağlantı sağlanmaz. |
| TS09 | ogrenci, boş iç yatak | Bina İçi seçin, oda ve yatak seçip gerekçeyle gönderin. bina-a onaylar. Yerleşim değişir, borç korunur. |
| TS10 | iki öğrenci, aynı boş dış yatak | Binalar Arası taleplerini gönderin. bina-a son karar veremez. admin eşzamanlı onayladığında bir işlem başarılı, diğeri çakışmalıdır. |
| TS11 | admin ve yeni bina müdürü | Atama değişiminden sonra eski oturum kapanır. Yeni oturum yalnız yeni binaya erişir. Yetki geri alındığında ilgili API reddeder. |
| TS12 | Her rol, açık ve koyu tema | 390, 768, 1366 ve 1920 pikselde menü, logo, Hesabım ve takvimi inceleyin. Tarayıcı dili Arapça ve İngilizce iken kontroller Türkçe kalır. |

## İkinci inceleme için ek senaryolar

Manuel kabulden önce dış sınama çalıştırmayın veya tünel açmayın. TS01–12 kontrollerini koruyun.

| Kimlik | Önkoşul | Eylem ve beklenen sonuç |
|---|---|---|
| TS13 · REV-031/032/034 | İki bina müdürü | Binam kapasitesini yataklarla karşılaştırın. Öğrenciler arama ve ayrıntıyı, Yerleştirmeler yatak ve ayrılma işlemlerini açar. Diğer bina reddedilir. |
| TS14 · REV-033/035/036/037 | Bir yıllık görevlendirme | Türkçe, Arapça ve İngilizce tarayıcıda Türkçe takvim ve 0–9 rakamlarıyla dört saatlik vardiya, bitişik vardiya ve ertesi gün deneyin. Ters sıra, dönem dışı ve çakışma ayrı hata verir. Eşzamanlı aynı vardiyadan biri yazılır. Yeniden başlatın. |
| TS15 · REV-038/044 | Yeni bina, müdürler ve öğrenci | Yeni binada özet, dizin, yerleşim ve görevleri sınayın. Atamayı değiştirin. Eski oturum kapanır. Yeni yurt müdürü program yönetir, yeni öğrenci yalnız kendi kaydını açar. |
| TS16 · REV-039/040 | İki tema, mobil ve geniş ekran | Uzun başlık ve afişsiz programda düğmeler hizalıdır. Yakında, kapalı, dolu ve başvurulmuş programlar yeniden başvuru almaz. İzin penceresinde ayarlı süre kalır. |
| TS17 · REV-041/042 | 20 üzerinde başvuru | Liste adayları taşımaz. Programı açıp ad, numara, sayfa ve duruma göre süzün. Bildirim ilgili adayı vurgular. Son yer için iki onaydan biri başarılıdır. Ret ve onay öğrenciye ulaşır. Başarısız tekrar ikinci bildirim oluşturmaz. |
| TS18 · REV-043/044 | Her rol ve iki ayrı oturum | Tekli, bağlantılı ve toplu okumada sayacı karşılaştırın. Paneli kapatıp açın, yenileyin ve yeniden oturum açın. Okunanlar geçmişte kalır. Başka hesabın bildirimi değişmez. Kaydetme başarısızsa bildirim okunmuş sayılmaz. |

[Koşum sonuçları](qa-results-tr.md) · [Bulgu ve yetki matrisi](qa-tr.md) · [Akademik veritabanı eki](qa-schema-tr.md)

## Dış senaryoların yerel karşılıkları

Aşağıdaki eşleme dış hizmette bir koşum sonucu değildir. Dosyalar src/web/e2e dizinindeki .spec.ts dosyalarıdır.

| Senaryo | Yerel kapsam | Dosya |
|---|---|---|
| ROOM-MANAGEMENT-004 | Yönetici oda ekler | buildings |
| ROOM-MANAGEMENT-005 | Yinelenen oda + pencere kapanır | duplicate-close |
| ROOM-MANAGEMENT-001 | Yatak ekleme, kapasite | buildings |
| ROOM-MANAGEMENT-002 | Yinelenen yatak + pencere | duplicate-close |
| ROOM-MANAGEMENT-003 | Bina ekleme | buildings |
| LOCALIZATION-002 | Boş zorunlu alan Türkçe mesaj | validation-tr |
| LOCALIZATION-001 | Yönetici sayfaları Türkçe | session-history |
| STUDENTS-001 | Öğrenci kaydı | admission-ui |
| STUDENTS-002 | Telefon doğrulama | phone |
| ACCOMMODATION-001 | Yerleştirme | lifecycle, admission-ui |
| PAYMENTS-001 | Ücret + kısmi ödeme bakiyesi | decisions, classroom |
| PAYMENTS-002 | 0 / negatif tutar | amount-errors |
| STUDENT-PORTAL-001 | Öğrenci makbuz görüntüler | receipts |
| ACCESS-CONTROL-001 | Öğrenci yönetici sayfalarına erişemez | portal-home |
| LEAVE-003 | İzin talebi + geri çekme | portal-leave-ui |
| LEAVE-001 | Çakışan izin talebi reddedilir | leave-policy |
| LEAVE-002 | Geçmiş tarihli izin | portal-leave-ui |
| SESSION-001 | Çıkış + geri tuşu | session-history |
| ADMIN-AUTO-ACCOMMODATION-CHARGE | Konaklamada otomatik ücret, mükerrer yok | admission |
| ADMIN-FUTURE-PERIOD-CHARGE | Gelecek dönem ücreti | context |
| ADMIN-LEAVE-MAX-DURATION | Azami izin süresi ayarı ve uygulanması | leave-policy |
| ADMIN-LEAVE-REJECT-REASON | İzin reddinde gerekçe | portal-leaves |
| ADMIN-PAYMENT-CANCEL-BALANCE | Ödeme iptali bakiyeyi geri yükler | decisions |
| ADMIN-TRANSFER-SAME-BUILDING | Transfer ve geçmiş | block-transfer |
| MANAGER-A-BUILDING-SCOPE | Müdür A kapsamı | block-operations |
| MANAGER-B-BUILDING-SCOPE | Müdür B kapsamı | block-internet, block-tickets |

### Yetki kapsamını genişleten yerel sınamalar

- local-beds ve admission, merkezi tanımların korunmasını ve A ile B arasında kabul kapsamını denetler.
- block-operations, block-shifts ve block-transfer mali okuma, rapor, geçiş, vardiya ve oda değişimini ayrı haklarla sınar. Yetki verme ve kaldırma işlemlerinde önceki oturumun geçerliliği kontrol edilir.
- block-internet ve block-tickets, iki binada devredilen hakların birbirinin kayıtlarını açmadığını denetler. Öğrencinin yurt müdürüne özel şikâyetleri paylaşım kapsamına girmez.
- session-history çıkış sonrası geri dönüşte oturumu ve korumalı içeriği denetler. Ödeme iptalinde decisions aynı borcu yeniden okur ve makbuzun silinmediğini kontrol eder.

## Dil ve görünüm

Chrome üzerinde tr-TR, en-US ve ar-SA bağlamlarının her birinde iki zorunlu giriş alanı, Türkçe hata açıklaması, odak ve düzeltme davranışı doğrulandı. Aynı üç bağlamda Odalar, Öğrenciler, Ödemeler ve Raporlar başlıkları ile 0–9 rakamları denetlendi. Bunlar tarayıcı ayarından bağımsız görünümü örnekleyen 6 testtir. İşletim sisteminin yazdırma iletişim kutusu tarayıcıya aittir.

Türkçe tutarlar, virgüllü CSV, geçerli saatlerin İstanbul takviminde gösterimi ve gece yarısı değerlerinin tarih olarak sunulması ayrı sınamalara bağlıdır. Eski kaydın gerçekten gece yarısında oluşup oluşmadığı belirlenemez. Chrome ile öğrenci ve yönetici için yazdırma görünümünde ana ekranın gizlendiği ve PDF üretilebildiği denetlendi. Fiziksel yazıcı kullanılmadı.

390×844 ve 768×1024 ekranlarda liste alanlarının görünürlüğü ve hesap düğmesi, geniş ekranda menü ipuçları sınandı. person-empty testinde hesapsız personel bulunmaması, consistency testinde kapalı program ve aynı aramaya dönen oda ile öğrenci denetimli HTTP örnekleridir. Diğer kişisel veriler gerçek kullanıcı verisi içermeyen test veritabanlarından gelir.

## Harici TestSprite koşumunu yeniden başlatma

1. Geliştirme dalının sınanacak sürümünü sabitleyin. Bu tablodaki adları yerel denetim paketindeki 26 senaryoyla eşleştirin. Başvuru paylaşımını, izin süresini ve bina yetkilerini güncel matrise göre değerlendirin.
2. PowerShell 7 ile proje kökünde benzersiz bir sınama hedefi hazırlayın. Aşağıdaki komutlar mevcut gösterim hedefini kullanmaz. Aynı klasörde çalışan Release sunucusu varsa ayrı çalışma kopyası kullanın.

```powershell
$hedef = "YYS_V3_Test_TS_" + [guid]::NewGuid().ToString("N").Substring(0,10)
./scripts/Setup.ps1 -Database $hedef
./scripts/Start.ps1 -Database $hedef -Port 5495
```

3. TestSprite projesinde başlangıç adresini betiğin döndürdüğü yerel adrese ayarlayın. Erişim için yalnız onaylı test bağlantısını kullanın. Test hesaplarını gizli değişkenlere bağlayın. Parolaları, bağlantı dizelerini veya yerel hesap dosyasını rapora eklemeyin.
4. Yurt müdürü, öğrenci ve A/B bina müdürleri için ayrı oturumlar kullanın. Yeni atamanın haklarını önce açık, ardından geri alınmış ve yeniden verilmiş durumda kontrol edin. Önceki oturumun reddini ve yeni giriş sonrası kapsamı ayrı kaydedin. Bağımsız veri gerektiren senaryolarda yeni bir hedef kullanın.
5. Sonuçları senaryo anahtarı, sürüm, tarih, rol ve gözlenen sonuçla yerelde saklayın. Ekran görüntülerini yayımlamadan önce kişisel veriler açısından inceleyin. İş bitince `./scripts/Start.ps1 -Database $hedef -Stop` ile yalnız bu sunucuyu durdurun.

Harici TestSprite koşumu yapılmadı. Yerel Playwright sınamaları dış hizmetin sonucu olarak sayılamaz.
