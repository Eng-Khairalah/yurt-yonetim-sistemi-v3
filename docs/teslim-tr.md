# Yurt Yönetim Sistemi · Teslim dizini

[Kurulum kılavuzu](../README.md) için PowerShell 7 kullanın. Aşağıdaki bağlantılar kaynak ağacına göredir. Açılan inceleme paketinin kökünde konu klasörlerine giden ayrı bir `OKU.md` bulunur.

|Sıra|İçerik ve önerilen başlangıç|
|---|---|
|01-Proje-Raporu|[PDF rapor](rapor.pdf) ve düzenlenebilir [HTML](rapor.html)|
|02-ER-Diyagrami|[Büyütülebilir diyagram](er.svg), Mermaid, model ve sözlük|
|03-Veritabani-ve-Tablolar|Başlangıç, 34 iş tablosu, ilişkiler, kısıtlar, dizinler ve görünümler|
|04-Ornek-Veriler|Küçük ve geniş sentetik veri kümeleri|
|05-SQL-Sorgulari|Q01–Q12, dosya başında iş sorusu ve açıklama, [gerçek sonuçlar](evidence/queries.txt)|
|06-Stored-Procedures|[Parametreler](procedures-tr.md), tanımlar ve örnek çağrılar|
|07-Triggers|[Olaylar](triggers-tr.md), tetikleyiciler ve TR01|
|08-Transactions|İşlem içeren gerçek yordamlar, [gösterim](demo-tr.md), TX01 ve çıktısı|
|09-Testler-ve-Sonuclar|[Son inceleme](manual-review-progress.md), [sınama defteri](tests-tr.md), test kodu, sonuçlar ve ekran görüntüleri|

## Gerçek kurulum sırası

1. Proje kökünde `./scripts/Setup.ps1` çalıştırın. Başlangıç ve şema sırası 00, 01, 02, 03, 04, 05, 06 şeklindedir. Ardından `database/migrations.txt` sırasındaki ileri geçişler uygulanır. Son olarak 08 altındaki küçük ve geniş veri ile kullanıcılar yüklenir.
2. `./scripts/Start.ps1` ile siteyi açın. Parolalar yerelde üretilir. 09 sorguları raporları besler. [Gösterim](demo-tr.md) ile sitedeki işlemi ve SSMS karşılığını karşılaştırın.
3. `./scripts/Test.ps1 -Screenshots` ile 07 ve 10 altındaki sınamalar dahil denetimleri ayrı veritabanlarında çalıştırın. Sunucuyu `./scripts/Start.ps1 -Stop` ile durdurabilirsiniz.

[Sunum ve sorular](defense-tr.md) · [Çalışma kılavuzu](study-ar.md) · Paket kökündeki `SHA256.txt` dosyası
