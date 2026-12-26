# Yurt Yönetim Sistemi · Akademik teslim · v3.0.2

111 geçiş sonunda 34 iş tablosu (yys) ve 2 teknik tablo (dbo) bulunur. [Güncel SQL Server kataloğu](catalog-current-tr.md) 36 tabloyu ayrı ayrı gösterir. ER diyagramı iş şemasını kapsar.

[Rapor](rapor.pdf) · [Veri sözlüğü](dictionary-tr.md) · [Kabul ve sınama sonuçları](tests-tr.md)

ZIP dosyasını bütünüyle çıkarın. `OKU.md` içindeki dokuz bölümden birini seçin veya ilgili klasörde `index.html` dosyasını tarayıcıda açın. Tüm bölümler `Uygulama` içindeki ortak kaynaklara bağlanır. Klasörleri birbirinden ayırmayın. [Kurulum kılavuzu](../README.md) gerekli araçları ve başka bir veritabanı adı seçmeyi açıklar.

Bu paket v3.0.1 raporunu ve SQL doğrulama kayıtlarını aynen taşır. Sunum dosyaları ZIP dışında tutulur.

|Sıra|İçerik ve önerilen başlangıç|
|---|---|
|01-Proje-Raporu|[PDF rapor](rapor.pdf) ve düzenlenebilir [HTML](rapor.html)|
|02-ER-Diyagrami|[Büyütülebilir diyagram](er.svg), Mermaid, model, sözlük ve [36 tablonun dökümü](catalog-current-tr.md)|
|03-Veritabani-ve-Tablolar|Başlangıç, 34 iş tablosu, ilişkiler, kısıtlar, dizinler ve görünümler|
|04-Ornek-Veriler|Küçük ve geniş sentetik veri kümeleri|
|05-SQL-Sorgulari|Q01–Q12, dosya başında iş sorusu ve açıklama, [gerçek sonuçlar](evidence/queries.txt)|
|06-Stored-Procedures|[Parametreler](procedures-tr.md), tanımlar ve örnek çağrılar|
|07-Triggers|[Olaylar](triggers-tr.md), tetikleyiciler ve TR01|
|08-Transactions|İşlem içeren gerçek yordamlar, [gösterim](demo-tr.md), TX01 ve çıktısı|
|09-Testler-ve-Sonuclar|[İlk inceleme](manual-review-progress.md), [ikinci inceleme](manual-review-phase-2-progress.md), [sınama defteri](tests-tr.md), [güncel katalog](evidence/catalog-current.txt), [şema özeti](evidence/schema-current.txt), tarihsel sınama kanıtları ve ekran görüntüleri|

## Gerçek kurulum sırası

1. PowerShell 7.4+ ile Uygulama dizininde bir defa `./scripts/Academic.ps1` çalıştırın. Bu komut yalnız boşta olan yeni bir adla Setup.ps1 betiğini çağırır. Başlangıç ve şema sırası 00, 01, 02, 03, 04, 05, 06 şeklindedir. Ardından `database/migrations.txt` sırasındaki ileri geçişler uygulanır. Son olarak 08 altındaki küçük ve geniş veri ile kullanıcılar yüklenir.
2. `./scripts/Start.ps1 -Database YYS_V3_Demo_Academic300 -Port 5510` ile siteyi açın. Beş hesabın parolaları yalnız `Uygulama/.local/YYS_V3_Demo_Academic300.json` dosyasındadır. Bu dosyayı paylaşmayın. 09 sorguları raporları besler. [Gösterim](demo-tr.md) ile sitedeki işlemi ve SSMS karşılığını karşılaştırın.
3. Durdurmak için aynı başlatma komutunun sonuna `-Stop` ekleyin. Sonraki açılışlarda yalnız ikinci adımı uygulayın. Teslim için yalnız `YYS-V3-v3.0.2-Akademik-Teslim.zip` dosyasını kullanın. Kurulu dizini yeniden paketlemeyin.

[Savunma ve sorular](defense-tr.md) · [Çalışma kılavuzu](study-ar.md) · Paket kökündeki `SHA256.txt` dosyası
