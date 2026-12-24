# Kalite güvencesi · Yerel senaryolar ve dil denetimi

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
4. Yurt müdürü, öğrenci ve A/B bina müdürleri için ayrı oturumlar kullanın. Müdür haklarını önce kapalı, ardından tek tek açık, sonra geri alınmış durumda kontrol edin. Önceki oturumun reddini ve yeni giriş sonrası kapsamı ayrı kaydedin. Bağımsız veri gerektiren senaryolarda yeni bir hedef kullanın.
5. Sonuçları senaryo anahtarı, sürüm, tarih, rol ve gözlenen sonuçla yerelde saklayın. Ekran görüntülerini yayımlamadan önce kişisel veriler açısından inceleyin. İş bitince `./scripts/Start.ps1 -Database $hedef -Stop` ile yalnız bu sunucuyu durdurun.

Harici TestSprite koşumu yapılmadı. Yerel Playwright sınamaları dış hizmetin sonucu olarak sayılamaz.
