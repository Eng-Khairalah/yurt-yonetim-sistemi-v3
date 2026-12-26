# Yurt Yönetim Sistemi

Bir yurdun öğrenci kaydını, yatak ve konaklama geçmişini, tahakkuk ve ödemelerini, izinlerini, geçişlerini ve personel vardiyalarını yönetir. Veritabanı önce T-SQL ile kurulur. ASP.NET Core 10 aynı yerel adreste React uygulamasını ve HTTP hizmetini sunar. Tarayıcı SQL Server'a doğrudan bağlanmaz.

**Hızlı erişim** · [Proje raporu](docs/rapor.pdf) · [ER diyagramı](docs/er.svg) · [Uygulamalı gösterim](docs/demo-tr.md) · [Sınama sonuçları](docs/tests-tr.md) · [Savunma](docs/defense-tr.md)

[İşlevsel yükseltme ve yetkiler](docs/functional-upgrade-tr.md) · [28 gereksinimin izlenmesi](docs/functional-upgrade-progress.md)

[REV-001–030](docs/manual-review-progress.md) · [REV-031–044](docs/manual-review-phase-2-progress.md) · [Bağımsız sınama](docs/qa-verification-tr.md)

## Akademik teslim · v3.0.2

111 geçiş sonunda 34 iş tablosu (yys) ve 2 teknik tablo (dbo) bulunur. [Güncel SQL Server kataloğu](docs/catalog-current-tr.md) 36 tabloyu ayrı ayrı gösterir. ER diyagramı iş şemasını kapsar.

[Dokuz bölümün rehberi](docs/teslim-tr.md) · [Kabul kaydı](docs/tests-tr.md) · [Arapça çalışma kılavuzu](docs/study-ar.md)

REV-001–044 için son kullanıcı kabulü tamamlandı. Uygulama kaynağı a5d1b9c ile aynıdır. Kurulum için Windows, PowerShell 7.4+, yerel SQL Server Express (`.\SQLEXPRESS`), ODBC sqlcmd, .NET 10 SDK ve Node.js ile npm gerekir. İlk kurulum paket indirmek için ağ bağlantısı ister. Ayrıntılar aşağıdaki Kurulum bölümündedir.

ZIP'i tamamen çıkarın. PowerShell'i `Uygulama` dizininde açın. İlk komut yeni bir gösterim veritabanı oluşturur. Sonraki açılışlarda yalnız ikinci komutu çalıştırın.

```powershell
./scripts/Academic.ps1
./scripts/Start.ps1 -Database YYS_V3_Demo_Academic300 -Port 5510
```

Yazdırılan yerel adresi açın. 5510 doluysa başlatıcı başka bir boş port seçer. Beş hesabın ayrı üretilen parolaları `.local/YYS_V3_Demo_Academic300.json` dosyasındadır. Dosyayı yansıtmayın veya göndermeyin. Durdurmak için başlatma komutunun sonuna `-Stop` ekleyin.

Academic.ps1 dolu hedefi reddeder. Farklı bir kurulum için ilk komuta örneğin `-Database YYS_V3_Demo_Academic302` ekleyin. Başlatma ve durdurmada da aynı adı kullanın. Program tarihleri kurulum gününe göre belirlenir. Standart kurulum ve sınama senaryoları aşağıda ayrıca açıklanmıştır.

## Üç portal

Ödevin on iki SQL sorgusu ve dokuz teslim başlığı korunur. Portal yetkileri, karar geçmişi, uygulama içi bildirimler, özel başvurular, etkinlikler ve deneme hizmetleri proje genişletmeleridir. Ödeme ve internet etkinleştirmesi simülasyondur. Para aktarılmaz, ağ hesabı açılmaz.

Yeni bir inceleme hedefi için aşağıdaki komutlar kurgusal programları da yükler. Yerel parola dosyası `.local/YYS_V3_Demo_Review.json` olur. Başka bir denemede dolu hedef yerine yeni bir son ek kullanın.

```powershell
./scripts/Setup.ps1 -Database YYS_V3_Demo_Review -SamplePrograms
./scripts/Start.ps1 -Database YYS_V3_Demo_Review
```

| Hesap | İlk durak | Kapsam |
|---|---|---|
| admin | Binalar → Bina müdürleri | Yurt yönetimi, yetki ve mali işlemler |
| bina-a, bina-b | Binam → Odalar ve Yataklar | Atandığı binada kabul, yatak, izin, taşıma, geçiş, görev, internet, paylaşılan başvuru, mali okuma ve rapor |
| ogrenci, ogrenci2 | Konaklamam → Ücretlerim | Kendi kayıtları, talepleri ve makbuzları |

## Kurulum

Windows'ta ZIP'i tamamen çıkarın. Teslim paketindeyseniz `Uygulama` klasöründe, depodaysanız kök dizinde PowerShell 7.4 veya üzerini açın. Boşluk ve Türkçe harf içeren yollar kullanılabilir. Projenin içindeki dosya adlarını ve dizin yapısını koruyun.

- Yerel `.\SQLEXPRESS` örneği çalışmalıdır. Windows hesabının proje veritabanı oluşturma ve bu veritabanında şema, kullanıcı ve rol yönetme yetkisi olmalıdır. ODBC 18 araçlarındaki Microsoft `sqlcmd.exe` kullanılır. Bu bilgisayarda Go istemcisiyle bağlantı zaman aşımına uğradı.
- .NET 10 SDK, Node.js ve npm gerekir. Doğrulama ortamı PowerShell 7.7, SDK 10.0.402, Node 26.15, npm 11.21 ve SQL Server Express 17.0.1165.4'tür. İlk bağımlılık indirmesi için NuGet ve npm erişimi gerekir. Sürümler kilit dosyalarındadır.
- Tarayıcı testleri ve rapor üretimi kurulu Google Chrome kullanır. SSMS 22, SQL gösterimi içindir. Çalıştırmak için GitHub hesabı gerekmez.

```powershell
./scripts/Setup.ps1
./scripts/Start.ps1
```

Kurulum API'yi Release kipinde derler, paketlerin kurulum betiklerini çalıştırmadan npm ci ile web bağımlılıklarını kurar, TypeScript denetimi ve Vite derlemesi yapar. Ardından veritabanını kurar ve doğrular. Aynı çalışma dizininde bağımlılıklar zaten kuruluysa `./scripts/Setup.ps1 -UseInstalledWeb` seçeneği npm ls ile mevcut kurulumu denetler. Tekrar derlemeden önce aynı dizindeki gösterim sunucusunu durdurun.

Başlatıcı hazır olan sunucunun adresini, sürecini ve veritabanını yazar. Tarayıcıda bu adresi açın. İlk tercih [127.0.0.1 bağlantısı](http://127.0.0.1:5273/), doluysa bir sonraki boş bağlantı noktasıdır. Aynı hedefin ikinci başlatma isteği doğrulanmış sunucuyu kullanır. Durdurma komutu `./scripts/Start.ps1 -Stop` yalnız bu dizindeki doğrulanmış süreci hedefler.

**Giriş** için `.local/YYS_V3_Demo.json` dosyasını yerel bir metin düzenleyicide açın. Kurulum her hesap için ayrı rastgele parola üretir. Yeni kurulumdaki beş hesabın kapsamı yukarıdaki tabloda verilmiştir. Ayrıntılar [yetki ve eylem tablosundadır](docs/ui-actions-tr.md). Parola dosyasını paylaşmayın. SQL'de tuzlu parola özeti saklanır. Yerel dosya kayıpsa hesapları sıfırlamak yerine aşağıdaki gibi yeni hedef seçin.

```powershell
$db = 'YYS_V3_Demo_' + [guid]::NewGuid().ToString('N').Substring(0,8)
./scripts/Setup.ps1 -Database $db
./scripts/Start.ps1 -Database $db
# Gösterim bittiğinde
./scripts/Start.ps1 -Database $db -Stop
```

Her hedefin erişim dosyası `.local/<veritabanı>.json` adını taşır. `YYS_V3_Dev` geliştirme şeması, `YYS_V3_Demo` gösterim, `YYS_V3_Test_*` yalıtılmış testler içindir. Eski veritabanları silinmez. Yeni bir bilgisayarda varsayılan ad başka bir projeye aitse yeni son ek kullanın.

## SQL çalışma sırası

1. `scripts/Migrate.ps1` sunucu adını ve hedefi denetler. `database/00-bootstrap/000-init.sql` veritabanını oluşturur, sahiplik işaretini, yys şemasını ve dbo.SchemaMigration günlüğünü hazırlar. Kurulum SQLCMD değişkenlerini kendisi doldurur.
2. Sıra `01-tables → 02-relations → 03-constraints → 04-views → 05-procedures → 06-triggers → 11-upgrades` biçimindedir. 111 geçişin her biri işlemle kaydedilir. Değişen bir dosya özeti yüklemeyi durdurur. Uygulanmış SQL dosyalarını düzenlemeyin.
3. `Verify.ps1` tablo ve ilişki modelini denetler. `08-seed/01-small.sql` ve ardından `02-demo.sql` kurgusal veriyi yükler. Yordamlar ve tetikleyiciler bu aşamada hazırdır. Hesaplar yerel olarak üretilir. Tekrar kurulum kaydedilmiş işlemleri geri almaz.
4. `09-queries` raporları hazır veride çalışır. `07-transactions` gösterim, `10-tests` doğrulama içindir. Bu iki klasörü sürüm geçişi olarak çalıştırmayın. [SSMS adımları](docs/demo-tr.md) doğru hedefi seçmeyi ve işlem geri almayı gösterir.

## Çalışan örnek

Yeni geniş veri kümesinde Genel Bakış'tan **Ara** veya Ctrl+K ile 1042'yi açın. İpek Şahin'i A101-02'den B204-01'e taşıyın. Ardından 1.000 TL tahakkuka 300 TL ödeme girin. Profilde kalan 700 TL'yi ve iki yerleşim dönemini inceleyin. Aynı veritabanında `database/07-transactions/Demo.sql` ile değişiklikleri okuyun. Güncel özet ile 15 Ekim 2026 gibi sabit örnek tarihlerini kullanan raporları ayırın.

## Denetim ve teslim

```powershell
./scripts/Test.ps1 -Screenshots
node ./scripts/Report.cjs
./scripts/Package.ps1 -Academic
```

SQL, rapor, API, tarayıcı ve regresyon ayrı hedeflerde çalışır. Geçiş ve örnek veri kontrolleri de yeni test veritabanları kullanır. İkinci bir test koşumunu aynı anda başlatmayın. Tarayıcı görselleri için `-Screenshots` isteğe bağlıdır. Test verileri ve tanı kayıtları yerelde kalır. Sonuçların açıklaması [test defterinde](docs/tests-tr.md), izlenebilirliği [kabul matrisindedir](docs/requirements-tr.md).

`-Academic` seçeneği `.local/akademik-v3.0.2-<sürüm>` altında teslim ZIP’ini oluşturur. Kaynakta varsa sunum dosyaları ZIP dışında `Sunum` klasörüne ayrılır. Betik yinelenen içeriği reddeder, ZIP’i açar ve SHA-256 özetleri ile yerel bağlantıları doğrular. `OKU.md` ve dokuz bölümün `index.html` dosyaları aynı `Uygulama` ağacına bağlanır. Rapor ve katalog v3.0.1 belge sürümünü korur.

## Tasarım ve sınırlar

- [İş kuralları](docs/business-rules-tr.md), [veri sözlüğü](docs/dictionary-tr.md), [yordamlar](docs/procedures-tr.md) ve [tetikleyiciler](docs/triggers-tr.md) SQL ile birlikte okunabilir.
- API sözleşmeleri [okuma](docs/reads-tr.md) ve [yazma](docs/writes-tr.md) belgelerindedir. Çalışan adreste `/openapi/v1.json` uçları, `/api/ready` SQL erişimini gösterir. Kimlik doğrulama çerezi ve CSRF denetimi uygulanır.
- Bu sürüm yerel sınıf gösterimi içindir. HTTP yalnız geri döngü adresinde dinler. Gerçek öğrenci verileri, dış ağ yayını, üretim güvenliği, yüksek erişilebilirlik ve yedekten dönüş doğrulanmadı. Personel hesapları gösterim içindir.
- [Arapça çalışma kılavuzu](docs/study-ar.md) kavramları ve kodun izleneceği yerleri açıklar.

## Kalite incelemesi ve 0091 sürümü

İlk teslimdeki rapor ve tarihsel kanıtlar kendi sürümünü açıklar. Güncel teknik ekler aşağıdadır.

- [22 bulgunun çözüm durumu ve rol matrisi](docs/qa-tr.md)
- [Akademik şema ve geçiş eki](docs/qa-schema-tr.md)
- [26 senaryo eşlemesi ve yerelleştirme kontrolü](docs/qa-verification-tr.md)

Yurt Müdürü, Kullanıcılar ekranında Yetki ile izin ve taşımayı, Bina erişimi ile diğer bina haklarını değiştirir. Değişiklikten sonra ilgili kullanıcı yeniden giriş yapar. Öğrenci, Ücretlerim ekranında makbuz numarasından yazdırma görünümünü açar. Ödemeler sekmesinde aynı işlem yöneticiye açıktır. Raporlarda CSV indir, arama ve sıralamayı koruyarak bütün eşleşmeleri indirir.
