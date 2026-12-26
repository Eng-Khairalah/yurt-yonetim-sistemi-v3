# YYS V3 düzeltme ve kabul planı

> Tarihsel kayıt. Sayılar ilgili aşamanın verileridir. Son teslim için [doğrulanmış kataloğa](catalog-current-tr.md) bakın.

## Başlangıç ve sınırlar

Çalışma dalı `feature/role-portals-and-navigation`. Başlangıç `00947fa8248fbae684c2d089c8e66bfe58e99880`. Her iki uzak dal aynı noktadaydı. Ana dal ve önceki teslim korunur. Mevcut iki veritabanında sahiplik, 26 sıra ve dosya özeti, 17 iş tablosu ve 15 FK okuma yoluyla eşleşti. Gösterimde 305 öğrenci vardı. İlk kurulumdaki 304 kişilik kurgu ile aynı durum varsayılmaz.

Yayın öncesinde iki dalın eriştiği 55 kayıt ve 230 benzersiz dosya sürümü incelendi. Bunlara 13 PNG, bir PDF ve düzenlenebilir rapor dahildir. Örnek kayıtlar kurgu verisiyle eşleşti. İncelenecek etiket, sürüm eki, iş akışı çalışması, yapı çıktısı, sorun, çekme isteği veya yorum bulunmadı. İki dalda koruma yoktu. Yayın sonrası GitHub görünürlüğü PUBLIC, anonim erişim HTTP 200, depo kimliği 1504867928 ve kural kümesi sayısı sıfır.

## Tekrarlanabilir başlangıç deneyi

İlk koşum Yönetici hesabıyla yapıldı. Operasyon ile Muhasebe eski modelin diğer rolleridir. Yeni roller için sonuç yazılmadı. Kökten, bağımlılıklar kurulduktan sonra aşağıdaki komutlar her defasında yeni bir deney hedefi seçer. Yazma senaryoları aynı hedefte ikinci kez çalıştırılmaz.

```powershell
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
. ./scripts/Site.ps1
$db = 'YYS_V3_Test_Smoke_' + [guid]::NewGuid().ToString('N').Substring(0,10)
dotnet build tests/ApiTests
npm --prefix src/web run build
Initialize-YysData $db
$site = Start-YysSite $db 5460
$env:YYS_TEST_URL = $site.Url
$env:YYS_TEST_DB = $db
$env:YYS_TEST_CREDENTIALS = "$PWD/.local/$db.json"
Push-Location src/web
try {
    node node_modules/@playwright/test/cli.js test classroom.spec.ts lifecycle.spec.ts navigation.spec.ts smoke.spec.ts -g 'SM01|UI01|UI04 · admin'
} finally {
    Pop-Location
    Stop-YysSite $site
}
```

- Yeni .NET ve TypeScript derlemesi geçti. Chrome ile dört senaryo doğrulandı. SM01 ilk denemede bina adı bekledi. Sorgu bina kodu döndürdüğünden seçicide adı, sonuçta kodu sınayarak tekrar çalıştırıldı ve geçti. Hazırlık, giriş, özet, bina filtresi, uygun yataklar, çıkış ve ardından 401 görüldü.
- UI04 arama, öğrenci ayrıntısı, kısayol ve gezinme geçti. UI01 ve UI06 gerçek yatak devrini ve 300 TL ödemeyi kaydetti. Yenileme ve bağımsız SQL okuması 1042 için B204-01, bir makbuz ve 700 TL bakiye gösterdi. LV01 ve OUT01 yeni kayıt, kapı, izin, tahakkuk, ayrılış ve tekrar girişten sonra geçmişi korudu.
- Ayrı gözlemde 1042 → 1043 değişiminde onay sorulmadan gerekçe ve başlangıç saati taşındı (H01). Geri ile onaylanan silmede adres ana sayfaya döndü, pencere açık kaldı (M01). İş verisi yazılmadı. H02 incelemesinde yordam yalnız konaklama ve borç onayı alıyor. H03 anahtarı bileşen belleğinde. H04 ortak okumalar yerel yenileme sayacına bağlı. Bu başlangıç gözlemlerinin sonraki deneyleri H02–H04 satırlarında yer alır.

## Uygulama sırası ve kanıt

Önce H01, M01 ve M07, sonra H02–H04. Ardından veri bütünlüğü, tarihsel sorgular, roller, kapsamlı erişim denetimi, hizmetler, erişilebilirlik ve teslim sınamaları gelir. Kodlar birer sınama kimliğidir. Durum yalnız yeni bir kanıtla değişir. Her adımın değişen dosyası, sonucu ve sonraki işi depodaki `docs/PROGRESS.md` dosyasında bulunur. Eski test sayıları bu koşuma ait değildir.

| Kod | Öncelik | Konu | Kabul sınaması | Durum | Sonuç ve kanıt |
| --- | --- | --- | --- | --- | --- |
| H01 | Yüksek | Öğrenci değişince formun temizlenmesi | İzin, ücret ve yatak işlemlerinde A → B geçişi, iptal ve gecikmiş yanıt | Doğrulandı | Önce onay sınaması başarısızdı. context.spec.ts 6/6 ve SM01 geçti. Gecikmeli yanıt, iki yön, iptal ve gerçek kayıtlar denetlendi. SQL ikinci öğrencide 18,25 TL tek makbuz ve 54,75 TL yeni tahakkuk gösterdi. |
| H02 | Yüksek | Ayrılış onayının güncel önizlemeye bağlanması | İki oturumda yatak, borç veya izin değişince 409 ve sıfır yan etki | Mevcut akış doğrulandı | 0027, 0043–44 ve 0049. Yerel borç yönlendirmesi, güncel onay ve bakiye koruması. CheckOutTests 11 ret durumunda bildirim dahil kalıcı durumu karşılaştırır. API 18/18. |
| H03 | Yüksek | Belirsiz tahsilatın yeniden açıldığında bulunması | SQL kaydından sonra yanıt kaybı, kapatma ve yenileme, tek makbuz | Öğrenci ve personel doğrulandı | 0028–29 ve 0045. PAY1, retry ve öğrenci yanıt kaybı sınamaları geçti. Tek makbuz, 700 TL bakiye ve otomatik tekrar olmaması doğrulandı. |
| H04 | Yüksek | Oturumlar arasında veri tutarlılığı | Başka oturumda işlem, odak dönüşü, gecikmiş yanıt ve güncel bakiye | Rol devri doğrulandı | freshness.spec.ts 6/6 ve reassignment.spec.ts geçti. Açık form varken devir, odak dönüşünde oturum sonu ve yeniden girişte yalnız yeni bina doğrulandı. |
| M01 | Orta | Vazgeçilen düzenlemenin kapanması | Geri, ileri, bağlantı, onay ve iptalde form ve adres uyumu | Doğrulandı | Önce Geri sonrası pencere açık kaldı. discard.spec.ts 2/2 ve SM01 geçti. İptal, onay, temiz form, ileri, bağlantı, Escape, bekleyen kayıt ve 409 sonrası denetlendi. |
| M02 | Orta | Bina, personel ve görev sürümleri | Aynı kaydı iki oturum düzenler, eski sürüm reddedilir | Doğrulandı | 0030, edit-versions.sql, CheckEditVersions ve versions.spec.ts ile üç kayıtta da ikinci oturum 409 aldı. İlk sürümün üzerine yazılmadı. Güncel değer karşılaştırıldı ve onayla yüklendi. |
| M03 | Orta | Oda ve yatak kodlarının ayrıştırılması | A / 101 / 02 ile A1 / 01 / 02 arama ve görünümde ayırt edilir | Doğrulandı | 0031, labels.sql, LocationTests, labels.spec.ts ve REP01 geçti. 1042 A / 101 / 02 iken 2173 A1 / 01 / 02 yatağına taşındı. Ayrı kimlikler, kaçışlar ve rapor sütunları doğrulandı. |
| M04 | Orta | Değişmeyen kayıtların korunması | Aynı değerler sürümü, işlem izini ve bildirim sayısını değiştirmez | Mevcut düzenleyiciler doğrulandı | 0032, 0049 ve skip-identical.sql. Altı düzenleyicide yedi özdeş kayıt sürüm, iz veya bildirim üretmedi. Yedi gerçek güncelleme ve iki hesap olayı doğrulandı. |
| M05 | Orta | Q07 ve Q09 tarihsel doğruluk | Sonradan iptal edilen izin ve gecikmeli tahakkukla geçmiş tarih kontrolü | Doğrulandı | 0035, historical-queries.sql, CheckHistoricalUpgrade.ps1 ve REP01 geçti. Q07 geç tahakkuk, ödeme ve ters kaydı sınırında hesaba kattı. Q09 sonraki iptalden ve ayrılıştan önceki kararı korudu. |
| M06 | Orta | Doluluk raporunda gün sınırı | İstanbul saatine göre yarın arayüz, API ve SQL katmanlarında reddedilir | Doğrulandı | 0036, M06.sql, ReportDay06 ve report-day.spec.ts geçti. Dün, bugün, boş parametre ve gece yarısı doğrulandı. Gelecek gün SQL 51026 ve HTTP 400 ile reddedildi. |
| M07 | Orta | Uygulanmış geçiş sırasının korunması | Eski kurulumdan yükseltme, temiz kurulum, tekrar ve bozuk sıra | Doğrulandı | CheckMigration.ps1 temiz, tekrar ve dolu yükseltme geçti. Değişmiş iki dosya, SQL günlüğüyle uyuşmayan plan, plan dışı dosya ve sıra boşluğu reddedildi. |
| M08 | Orta | Örnek verinin sürümle izlenmesi | Öğrenci numarası ve bina kodu değiştikten sonra kayıpsız kurulum tekrarı | Doğrulandı | CheckSeed.ps1 iki kurulumda değişen 1042, 2001 ve C kodlarını, hesap ve erişim dosyasını korudu. Geri alma, iki eşzamanlı kurulum, profil uyuşmazlığı ve Legacy sınamaları geçti. |
| M09 | Orta | Gerçek SQL nesnelerinin doğrulanması | Yalıtılmış kopyada kapalı tetikleyici ve değiştirilmiş tanım saptanır | Doğrulandı | İlk CheckCatalog.ps1 ile 385 satır eşleşti. Tetikleyici, yordam, yetki, kısıt ve dizin sapmaları yakalandı. Geri alma sonrasında katalog tekrar eşleşti. |
| M10 | Orta | İhtiyaca ve yetkiye göre veri yükleme | Eşdeğer veride istek sayısı, boyut, süre ve sunucuda sayfalama | Sayfa yüklemesi doğrulandı | Sekiz işlem listesi sunucuda sayfalanıyor. Chrome başlangıç, kapsam, liste karşılaştırması, gezinme ve H04 testleri 18/18 geçti. Ölçümler docs/startup-tr.md içinde. |
| M11 | Orta | Ödeme aramasında alan sınırı | Sadece ücret türündeki Yurt ifadesi öğrenci eşleşmesi üretmez | Doğrulandı | Üç Chrome arama sınaması ve sekiz liste karşılaştırması geçti. Türkçe ad, Arapça rakam, 24 kayıt, filtreler ve Yurt olumsuz örneği doğrulandı. |
| M12 | Orta | Ödeme ve personel sekmeleri | Etkin durum, odak, klavye ve dar ekran görüntüsü | Doğrulandı | 360 ve 1366 pikselde odak, seçim, yön tuşları, Home, End, taşma ve etkin panel denetlendi. Arama ile birlikte 5/5 geçti. |
| M13 | Orta | TypeScript türleri ve form ayrımı | Alan türleri, derleme ve gerçek form davranışı | Doğrulandı | Row ve Record<string, any> kaldırıldı. Katı TypeScript, lint, derleme, işlem listeleri, üç arama, iki sekme ve yönetim paleti sınamaları geçti. |
| M14 | Orta | Yazma işlemlerinin uçtan uca sınanması | SQL, API, tarayıcı, kayıt sonrası yenileme ve eski oturum | Hedefli kapsam doğrulandı | 39 yazma yolu OpenAPI ile eşleşti. Bina, oda, yatak, bakım, görev, personel, iptal, izin ve oturum kurtarma hedefli sınamaları geçti. |
| M15 | Orta | Hatanın doğru katmanla ilişkilendirilmesi | Yordam, kısıt ve tetikleyici için bağımsız kanıt ve geri alma | Doğrulandı | M15.sql altı ret, HTML ve PDF hata kaynağı eşleşmesi, dokuz sayfa ve taşma denetimi geçti. |
| L01 | Düşük | Dar ekranda etkin menü | 768 pikselde Ödemeler ve ayrıntı görünümünde erişilebilir etkin bağlantı | Doğrulandı | Chrome rail ve navigation 8/8. 768 pikselde açık çekmecede Ödemeler ve öğrenci ayrıntısının üst bağlantısı etkin. Harita, 72 piksel tercih ve geçmiş doğrulandı. |
| L02 | Düşük | Escape sonrası odağın korunması | Kapanmış hızlı işlem menüsü başka bir alanın odağını almaz | Doğrulandı | Chrome menu-focus.spec.ts 1/1, açık ve kapalı menü, arama ve işlem penceresinden dönüş. |
| L03 | Düşük | Tıklama alanlarının boyutu | Ana sayfa ve öğrenci bağlantıları dahil 44 × 44 CSS piksel hedefi | Ölçülen bağlantılar doğrulandı | Chrome targets 1/1. 320, 360, 768, 1024, 1366 ve 1920 pikselde marka, gösterge ve yan menü bağlantıları en az 44 × 44, çakışma yok. |
| L04 | Düşük | Alan ipuçları ve sınırlarının karşıtlığı | İpucu metni en az 4,5 kat, anlamlı alan sınırı en az 3 kat | Doğrulandı | Chrome contrast ve targets 2/2. #70838a sınır beyazda 3,96 ve #f5f8f9 üzerinde 3,71. #526872 ipucu beyazda 5,86. |
| L05 | Düşük | Öğrenci seçiminde etkin seçeneğin duyurulması | Klavye ile seçim, etkin seçenek kimliği ve boş sonuç | Doğrulandı | Chrome workflow-combo ve menu-focus 2/2. Oklar, Enter, boş sonuç, seçim ve iki aşamalı Escape doğrulandı. |
| L06 | Düşük | Teslim dizini bağlantıları | Depo, Uygulama ve teslim dizininde tüm bağlantılar ve ZIP denetimi | Doğrulandı | Ara pakette depoda 74, çıkarılan pakette 112, Uygulama içinde 74 bağlantı geçti. ZIP içindeki 562 dosyanın özeti eşleşti. Önceki teslim korundu. |
| L07 | Düşük | OpenAPI ve test keşfi | Yol ve HTTP yöntemi eşleşmesi, eksik veya yinelenen test grubu denetimi | Doğrulandı | İlk sürümde canlı OpenAPI 38 yolda 39 işlemle eşleşti. Beş olumsuz denetim ve otomatik ekleme geçti. Playwright 16 dosyada 41 testi tekil topladı. |

## Gösterim ve teslim

Başlangıçtaki 305 öğrenci ile yeni örnekteki 304 öğrenci farklı veri durumlarıdır. Eski teslim ve gösterim hedefleri korunur. [Gösterim adımları](demo-tr.md) yeni bir örnek üzerinde uygulanır. Yatak devrinden önce boş hedefi, ayrılıştan önce güncel borcu kontrol edin. UI06 deneyinde 1.000 TL tahakkuk, 300 TL ödeme, tek makbuz ve 700 TL bakiye SQL ile karşılaştırıldı. Ödeme ve internet etkinleştirmesi sınıf içi benzetimdir.

## Devam aşamaları ve kabul kanıtları

Tablodaki bulgu sonuçları ilgili değişikliğin sınandığı zamana aittir. Güncel koşum sayıları [doğrulama defterinde](tests-tr.md) tutulur. R0 değerleri ilk karşılaştırma için saklandı.

| Aşama | Alan | Kanıt |
|---|---|---|
| R0 | Git ve SchemaMigration | cf0d31a aşamasında 37 geçiş, 19 iş tablosu, 19 FK, 385 katalog satırı ve 38 HTTP yolu. |
| R1 | Sözleşme ve hata kaynağı | L07 yöntem ve yol eşliği, grup keşfi, M15 altı ayrı ret, rapor ve savunma. |
| R2 | Yetki geçmişi ve oturum | AUTH1–3, account-bindings ve session-authority. Görev devri, eski sürümün reddi, bina ve öğrenci sınırları. |
| R3 | Gezinme ve tarih | Dört tarayıcı dili, farklı saat dilimleri, dokunma ve klavye. L01–05 ve M12 odak, karşıtlık ve seçim. |
| R4 | Yönetim | ADM1 ile bina, oda, iki müdür ve görevli. M14 yazma yolları, değişiklik sonrası yeniden okuma ve oturum kurtarma. |
| R5 | Bina | REG1 kabul, TX1 geri alma, H02 borçlu ayrılış, H04 görev devri. |
| R6 | Öğrenci | AUTH2 kişisel kayıt sınırı. PAY1 ve H03 kaybolan yanıttan sonra tek makbuz. |
| R7 | İstek ve karar | İzin, taşıma, ödeme, özel ileti, internet, program ve bildirimler. review-queue ile süzme, geçmiş ve sayfalama. |
| R8 | Veri yükü | M10–13 sayfalama, arama alanı, sekme tuşları ve katı tür denetimi. [Ölçüm sonuçları](startup-tr.md). |
| R9 | Bütünleşik koşum | Test.ps1 -Screenshots ile beş ayrı ana hedef. Sonuçların kaynağı doğrulama defteridir. |
| R10 | Akademik içerik | 74 geçiş, 55 yordam, 12 açıklamalı sorgu, ER çizimi ve 10 sayfalık rapor. |
| R11 | Dağıtım | Package.ps1 dokuz konu ve Uygulama dizinini ayrı doğrular. Çıkarılan sürümün temiz kurulum sonucu ve ZIP özeti paket oluşturulduktan sonra depodaki docs/PROGRESS.md dosyasına kaydedilir. |
