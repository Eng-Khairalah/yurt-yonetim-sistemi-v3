# Yurt Yönetim Sistemi · Teslim dizini

Önce ZIP'i açın. [Uygulama kılavuzu](Uygulama/README.md) ile `Uygulama` dizininde PowerShell 7'yi kullanın. Konu klasörleri inceleme içindir. Kodun çalışan bütünü ve bütün göreli belge bağlantıları Uygulama içindedir.

|Sıra|İçerik ve önerilen başlangıç|
|---|---|
|01-Proje-Raporu|[PDF rapor](01-Proje-Raporu/rapor.pdf) ve düzenlenebilir [HTML](01-Proje-Raporu/rapor.html)|
|02-ER-Diyagrami|[Büyütülebilir diyagram](02-ER-Diyagrami/er.svg), Mermaid, model ve sözlük|
|03-Veritabani-ve-Tablolar|Başlangıç, 17 iş tablosu, ilişkiler, kısıtlar, dizinler ve görünümler|
|04-Ornek-Veriler|Küçük ve geniş sentetik veri kümeleri|
|05-SQL-Sorgulari|Q01–Q12, dosya başında iş sorusu ve açıklama, [gerçek sonuçlar](05-SQL-Sorgulari/evidence/queries.txt)|
|06-Stored-Procedures|[Parametreler](06-Stored-Procedures/procedures-tr.md), tanımlar ve örnek çağrılar|
|07-Triggers|[Olaylar](07-Triggers/triggers-tr.md), tetikleyiciler ve TR01|
|08-Transactions|İşlem içeren gerçek yordamlar, [gösterim](08-Transactions/docs/demo-tr.md), TX01 ve çıktısı|
|09-Testler-ve-Sonuclar|[Sınama defteri](09-Testler-ve-Sonuclar/tests-tr.md), test kodu, sonuçlar ve on ekran görüntüsü|

## Gerçek kurulum sırası

1. Uygulama dizininde `./scripts/Setup.ps1` çalıştırın. Başlangıç ve şema sırası 00, 01, 02, 03, 04, 05, 06 şeklindedir. Ardından 08 altındaki küçük ve geniş veri ile kullanıcılar yüklenir.
2. `./scripts/Start.ps1` ile siteyi açın. Parolalar yerelde üretilir. 09 sorguları raporları besler. [Gösterim](Uygulama/docs/demo-tr.md) ile sitedeki işlemi ve SSMS karşılığını karşılaştırın.
3. `./scripts/Test.ps1 -Screenshots` ile 07 ve 10 altındaki sınamalar dahil denetimleri ayrı veritabanlarında çalıştırın. Sunucuyu `./scripts/Start.ps1 -Stop` ile durdurabilirsiniz.

[Sunum ve sorular](Uygulama/docs/defense-tr.md) · [Çalışma kılavuzu](Uygulama/docs/study-ar.md) · [Dosya özetleri](SHA256.txt)
