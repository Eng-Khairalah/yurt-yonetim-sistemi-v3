# YYS V3 düzeltme ve kabul planı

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
- Ayrı gözlemde 1042 → 1043 değişiminde onay sorulmadan gerekçe ve başlangıç saati taşındı (H01). Geri ile onaylanan silmede adres ana sayfaya döndü, pencere açık kaldı (M01). İş verisi yazılmadı. H02 incelemesinde yordam yalnız konaklama ve borç onayı alıyor. H03 anahtarı bileşen belleğinde. H04 ortak okumalar yerel yenileme sayacına bağlı. Bu üç riskin davranış deneyleri ayrıca yapılacak.

## Uygulama sırası ve kanıt

Önce H01, M01 ve M07, sonra H02–H04. Ardından veri bütünlüğü, tarihsel sorgular, roller, kapsamlı erişim denetimi, hizmetler, erişilebilirlik ve teslim sınamaları gelir. Kodlar birer sınama kimliğidir. Durum yalnız yeni bir kanıtla değişir. Her adımın değişen dosyası, sonucu ve sonraki işi [ilerleme günlüğünde](PROGRESS.md) bulunur. Eski test sayıları bu koşuma ait değildir.

| Kod | Öncelik | Konu | Kabul sınaması | Durum | Sonuç ve kanıt |
| --- | --- | --- | --- | --- | --- |
| H01 | Yüksek | Öğrenci değişince formun temizlenmesi | İzin, ücret ve yatak işlemlerinde A → B geçişi, iptal ve gecikmiş yanıt | Doğrulandı | Önce onay sınaması başarısızdı. context.spec.ts 6/6 ve SM01 geçti. Gecikmeli yanıt, iki yön, iptal ve gerçek kayıtlar denetlendi. SQL ikinci öğrencide 18,25 TL tek makbuz ve 54,75 TL yeni tahakkuk gösterdi. |
| H02 | Yüksek | Ayrılış onayının güncel önizlemeye bağlanması | İki oturumda yatak, borç veya izin değişince 409 ve sıfır yan etki | Temel akış geçti | 0027, CheckOutTests ve departure.spec.ts ile yatak, borç, izin kimliği, durum ve sürüm değişikliğinde ret ve sabit SQL durumu doğrulandı. Yeni onay tek ayrılış verdi. Yerel müdür ve bildirim deneyi rol aşamasında. |
| H03 | Yüksek | Belirsiz tahsilatın yeniden açıldığında bulunması | SQL kaydından sonra yanıt kaybı, kapatma ve yenileme, tek makbuz | Personel doğrulandı | 0028–0029, H03.sql, PaymentIntentTests, retry.spec.ts ve payment-browser.sql geçti. Kapatma, yenileme ve yeniden girişte tek kayıt doğrulandı. Öğrenci denemesi rol aşamasında. |
| H04 | Yüksek | Oturumlar arasında veri tutarlılığı | Başka oturumda işlem, odak dönüşü, gecikmiş yanıt ve güncel bakiye | Mevcut roller geçti | freshness.spec.ts 6/6 ve SM01 geçti. İki oturumda geciken yanıt, devir, tahsilat, karar, çevrimdışı taslak ve ardışık odak olayları denetlendi. Atama değişimi rol aşamasında. |
| M01 | Orta | Vazgeçilen düzenlemenin kapanması | Geri, ileri, bağlantı, onay ve iptalde form ve adres uyumu | Doğrulandı | Önce Geri sonrası pencere açık kaldı. discard.spec.ts 2/2 ve SM01 geçti. İptal, onay, temiz form, ileri, bağlantı, Escape, bekleyen kayıt ve 409 sonrası denetlendi. |
| M02 | Orta | Bina, personel ve görev sürümleri | Aynı kaydı iki oturum düzenler, eski sürüm reddedilir | Doğrulandı | 0030, edit-versions.sql, CheckEditVersions ve versions.spec.ts ile üç kayıtta da ikinci oturum 409 aldı. İlk sürümün üzerine yazılmadı. Güncel değer karşılaştırıldı ve onayla yüklendi. |
| M03 | Orta | Oda ve yatak kodlarının ayrıştırılması | A / 101 / 02 ile A1 / 01 / 02 arama ve görünümde ayırt edilir | Doğrulandı | 0031, labels.sql, LocationTests, labels.spec.ts ve REP01 geçti. 1042 A / 101 / 02 iken 2173 A1 / 01 / 02 yatağına taşındı. Ayrı kimlikler, kaçışlar ve rapor sütunları doğrulandı. |
| M04 | Orta | Değişmeyen kayıtların korunması | Aynı değerler sürümü, işlem izini ve bildirim sayısını değiştirmez | Mevcut düzenleyiciler doğrulandı | 0032 ve skip-identical.sql ile altı düzenleyicide yedi özdeş kayıt sürüm veya iz üretmedi. Yedi gerçek değişiklik izlendi. Altı eski sürüm, pasif hesap ve eksik kayıt reddedildi. |
| M05 | Orta | Q07 ve Q09 tarihsel doğruluk | Sonradan iptal edilen izin ve gecikmeli tahakkukla geçmiş tarih kontrolü | Doğrulandı | 0035, historical-queries.sql, CheckHistoricalUpgrade.ps1 ve REP01 geçti. Q07 geç tahakkuk, ödeme ve ters kaydı sınırında hesaba kattı. Q09 sonraki iptalden ve ayrılıştan önceki kararı korudu. |
| M06 | Orta | Doluluk raporunda gün sınırı | İstanbul saatine göre yarın arayüz, API ve SQL katmanlarında reddedilir | Doğrulandı | 0036, M06.sql, ReportDay06 ve report-day.spec.ts geçti. Dün, bugün, boş parametre ve gece yarısı doğrulandı. Gelecek gün SQL 51026 ve HTTP 400 ile reddedildi. |
| M07 | Orta | Uygulanmış geçiş sırasının korunması | Eski kurulumdan yükseltme, temiz kurulum, tekrar ve bozuk sıra | Doğrulandı | CheckMigration.ps1 temiz, tekrar ve dolu yükseltme geçti. Değişmiş iki dosya, SQL günlüğüyle uyuşmayan plan, plan dışı dosya ve sıra boşluğu reddedildi. |
| M08 | Orta | Örnek verinin sürümle izlenmesi | Öğrenci numarası ve bina kodu değiştikten sonra kayıpsız kurulum tekrarı | Doğrulandı | CheckSeed.ps1 iki kurulumda değişen 1042, 2001 ve C kodlarını, hesap ve erişim dosyasını korudu. Geri alma, iki eşzamanlı kurulum, profil uyuşmazlığı ve Legacy sınamaları geçti. |
| M09 | Orta | Gerçek SQL nesnelerinin doğrulanması | Yalıtılmış kopyada kapalı tetikleyici ve değiştirilmiş tanım saptanır | Doğrulandı | CheckCatalog.ps1 ile 385 satır eşleşti. Tetikleyici, yordam, yetki, kısıt ve dizin sapmaları yakalandı. Geri alma sonrasında katalog tekrar eşleşti. |
| M10 | Orta | İhtiyaca ve yetkiye göre veri yükleme | Eşdeğer veride istek sayısı, boyut, süre ve sunucuda sayfalama | Doğrulanacak | — |
| M11 | Orta | Ödeme aramasında alan sınırı | Sadece ücret türündeki Yurt ifadesi öğrenci eşleşmesi üretmez | Doğrulanacak | — |
| M12 | Orta | Ödeme ve personel sekmeleri | Etkin durum, odak, klavye ve dar ekran görüntüsü | Doğrulanacak | — |
| M13 | Orta | TypeScript türleri ve form ayrımı | Alan türleri, derleme ve gerçek form davranışı | Doğrulanacak | — |
| M14 | Orta | Yazma işlemlerinin uçtan uca sınanması | SQL, API, tarayıcı, kayıt sonrası yenileme ve eski oturum | Doğrulanacak | — |
| M15 | Orta | Hatanın doğru katmanla ilişkilendirilmesi | Yordam, kısıt ve tetikleyici için bağımsız kanıt ve geri alma | SQL doğrulandı, belgeler bekliyor | M15.sql altı durumda usp_CheckIn 51002, üç filtreli dizin 2601, usp_Assign ve tr_StaffDuty ayrı ayrı 51007 verdi. İş kayıtları ve izler değişmedi. |
| L01 | Düşük | Dar ekranda etkin menü | 768 pikselde Ödemeler ve ayrıntı görünümünde erişilebilir etkin bağlantı | Doğrulanacak | — |
| L02 | Düşük | Escape sonrası odağın korunması | Kapanmış hızlı işlem menüsü başka bir alanın odağını almaz | Doğrulanacak | — |
| L03 | Düşük | Tıklama alanlarının boyutu | Ana sayfa ve öğrenci bağlantıları dahil 44 × 44 CSS piksel hedefi | Doğrulanacak | — |
| L04 | Düşük | Alan ipuçları ve sınırlarının karşıtlığı | İpucu metni en az 4,5 kat, anlamlı alan sınırı en az 3 kat | Doğrulanacak | — |
| L05 | Düşük | Öğrenci seçiminde etkin seçeneğin duyurulması | Klavye ile seçim, etkin seçenek kimliği ve boş sonuç | Doğrulanacak | — |
| L06 | Düşük | Teslim dizini bağlantıları | Depo, Uygulama ve teslim dizininde tüm bağlantılar ve ZIP denetimi | Doğrulanacak | — |
| L07 | Düşük | OpenAPI ve test keşfi | Yol ve HTTP yöntemi eşleşmesi, eksik veya yinelenen test grubu denetimi | Doğrulanacak | — |

## Gösterim ve teslim

- [ ] Başlangıç verileri ile güncel işletim verilerinin farkı açıklandı.
- [ ] Aktarım hedefi ve borç önceden kontrol edildi. Eski gösterim verileri korundu.
- [ ] Yalıtılmış senaryoda 1.000 TL tahakkuk, 300 TL ödeme, tek makbuz ve 700 TL bakiye doğrulandı.
- [ ] Üç rolün yetkileri, bina sınırları ve öğrencinin yalnızca kendi verilerine erişimi kontrol edildi.
- [ ] Son SQL, API ve tarayıcı sonuçları önceki çalışmalardan ayrıldı.
- [ ] Yeni teslim paketinin temiz kurulumu, bağlantıları ve dokuz bölümü doğrulandı.
