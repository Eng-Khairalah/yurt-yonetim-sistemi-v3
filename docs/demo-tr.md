# Beş dakikalık sınıf gösterimi

## Dersten önce

Proje kökünde PowerShell 7.4 veya üstünü açın. Aşağıdaki komutlar web, SQL ve geri alma gösterimleri için üç ayrı test kopyası hazırlar. Adları bilgisayarınıza kaydedin. Aynı klasörde çalışan bir gösterim varsa önce ./scripts/Start.ps1 -Stop ile durdurun. Önceki veriler korunur. Kurulumun varsayılan hedefi `YYS_V3_Demo` olduğundan her komutta hedefi açıkça belirtin.

```powershell
$id = [guid]::NewGuid().ToString('N').Substring(0, 12)
$web = "YYS_V3_Test_Web_$id"
$sql = "YYS_V3_Test_Sql_$id"
$tx = "YYS_V3_Test_Tx_$id"
./scripts/Setup.ps1 -Database $web
./scripts/Setup.ps1 -Database $sql -UseInstalledWeb
./scripts/Setup.ps1 -Database $tx -UseInstalledWeb
./scripts/Start.ps1 -Database $web
```

Çıktıdaki **Url** adresini açın. Ekranı paylaşmadan önce `.local/<web veritabanı adı>.json` dosyasındaki **admin** hesabıyla giriş yapın ve dosyayı kapatın. SSMS'de Windows kimlik doğrulamasıyla `.\SQLEXPRESS` sunucusuna bağlanın. SQL dosyaları `database/07-transactions` klasöründedir. Her sorgu sekmesinde veritabanı seçimini ayrıca kontrol edin.

## 1. Web üzerinden işlem, SSMS üzerinden doğrulama

SSMS'de `$web` değişkeninin gösterdiği veritabanını seçin. [Demo.sql](../database/07-transactions/Demo.sql) yalnızca okur. Her satırdaki adımdan sonra dosyanın tamamını **F5** ile çalıştırın.

| Web adımı | SSMS'de beklenen sonuç |
|---|---|
| **Ctrl+K** ile **1042** arayın. İpek Şahin'in profilini açın. | A101-02 dolu, B204-01 boş. Bir açık yerleştirme ve 1.000 TL borç var. Makbuz sayısı sıfır. |
| **Hızlı İşlemler → Oda değiştir** yolunu izleyin. 1042'yi kontrol edin, **B204-01 · Boş** seçeneğini seçip **Oda değiştir** düğmesine basın. | A101-02 boşalır. Aynı konaklamada eski yerleştirmenin bitişi yenisinin başlangıcına eşittir. İz tablosuna bir UPDATE ve bir INSERT eklenir. Borç değişmez. |
| **Hızlı İşlemler → Ödeme al** ile 1042 için **300** girin ve onaylayın. | Tek makbuz, 300 TL net ödeme ve 700 TL bakiye görülür. Payment için bir INSERT izi eklenir. |

Profili yenileyin. Güncel yatak **B204-01** ve bakiye **700 TL** olmalıdır. Yatak geçmişinde iki satır, konaklama geçmişinde tek satır vardır. Oda değişince yurtta kalanların sayısı değişmez.

## 2. Aynı sonucu yalnızca SQL ile üretme

Yeni SSMS sekmesinde `$sql` kopyasını seçip **Demo.sql** ile başlangıcı doğrulayın. [DemoWrite.sql](../database/07-transactions/DemoWrite.sql) dosyasını açın. Standart sorgu kipinde `@target` satırındaki `$(Db)` metnini bu kopyanın tam adıyla değiştirin. Tırnakları koruyun. Hedefi tekrar kontrol edip dosyanın tamamını bir kez çalıştırın.

`usp_TransferBed` ve `usp_Payment` kendi işlemlerini ayrı ayrı tamamlar. Birinin başarısı diğerinin başarısını garanti etmez. **Demo.sql** ile sonucu yukarıdaki son satırla karşılaştırın. Saatler ve kayıt numaraları kopyaya göre değişebilir. İkinci çalıştırma başlangıç koşulları değiştiği için 51951 hatasıyla durur. Yeni gösterimde yeni bir kopya kurun. [Önce ve sonra sonuçları](evidence/demo.txt) komut satırından alınmıştır.

## 3. Hata sonrası geri alma

Yeni SSMS sekmesinde yalnız `$tx` kopyasını seçin. Açık işlem yokken [TX01.sql](../database/07-transactions/TX01.sql) dosyasını tek parça çalıştırın. Bu deney kendi öğrencisini ve üç yatağını oluşturur. **01 → 02** kalıcıdır. **02 → 03** sırasında geçici tetikleyici, eski satırın kapandığını gördükten sonra **51941** hatasını üretir. Yordam iki yazmayı ve bunların izlerini geri alır.

**ROLLBACK öncesi** ve **ROLLBACK sonrası** satırlarını karşılaştırın. 02 aynı yerleştirmeyle dolu, 03 boş kalır. İz sayısı aynıdır. Son satırda açık işlem ve işlem durumu **0**, geçici tetikleyici **NULL** olmalıdır. Dolu yatağa atama denemesi ilk yazmadan önce reddedildiği için bu deneyi tek başına kanıtlamaz. [Deney çıktısı](evidence/transactions.txt)

Gösterim bitince uygulamayı `./scripts/Start.ps1 -Database $web -Stop` ile durdurun.
