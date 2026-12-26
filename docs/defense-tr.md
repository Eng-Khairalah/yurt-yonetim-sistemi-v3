# Sözlü savunma ve canlı anlatım

111 geçiş sonunda 34 iş tablosu (yys) ve 2 teknik tablo (dbo) bulunur. [Güncel SQL Server kataloğu](catalog-current-tr.md) 36 tabloyu ayrı ayrı gösterir. ER diyagramı iş şemasını kapsar.

Ayrı tutulan akademik sunum YYS_V3_Demo_Academic300 üzerinde salt okunur adımlar içerir. [Teslim rehberinden](teslim-tr.md) rapor ve kurulum bilgilerine ulaşabilirsiniz. Aşağıdaki yazma deneyleri için ayrı bir deneme veritabanı kullanın.

## 0111 için canlı savunma

1. Binam ekranında fiziksel kapasiteyi dolu, boş ve bakımdaki yatakların toplamıyla karşılaştırın. Öğrenciler ve Yerleştirmeler yollarının farklı amaçlarını gösterin.
2. Aynı binada bir yıllık görevlendirme ve iki bitişik vardiya açın. Çakışan üçüncü vardiyanın neden reddedildiğini StaffDuty.AssignmentId ile açıklayın. Önceki satırların türü sonradan tahmin edilmedi.
3. Öğrenci başvurduğunda yurt müdürünün bildiriminden ilgili adaya gidin. Bekleyen başvurunun kontenjanı azaltmadığını, onayın azalttığını gösterin. Okunmuş bildirimi geçmişten açın. Başka bir hesabın okuma zamanına erişilemez.

## Tarihsel örnek · 0106 için canlı savunma

1. Öğrenci Kabulü ekranında gerekçeli ret gösterin. Admission satırı yönlendirme ile sonucu birlikte taşır. CK_Admission_Reason kapanmamış veya konaklama açılmış bir satıra ret gerekçesi yazılmasını engeller.
2. İzinler ekranını öğrenci numarası ve durumla süzün. Taslak sahibini LeaveStatusHistory belirler. Süre ResidencePolicy.MaxLeaveDays alanından gelir.
3. Bina İçi ve Binalar Arası seçeneklerini karşılaştırın. Oda kapasitesi fiziksel yatakları, uygun sayı yalnız boş yatakları gösterir. Talep rezervasyon yapmaz.
4. rev-race sırasında iki kararın birinin 409 döndüğünü gösterin. StayId sabit kalır. Placement kapanıp açılır. Finansal geçmiş aynı konaklamaya bağlıdır. Yetkiyi menüden bağımsız olarak SQL oturumu sınırlar.

## Altı dakikalık sunum

**Hazırlık.** PowerShell 7.4 veya üzeriyle proje kökünde önce `./scripts/Setup.ps1`, sonra `./scripts/Start.ps1` çalıştırın. Komutun yazdığı adresi açın. Yönetici oturumunu sunumdan önce açıp erişim bilgilerini ekrandan kaldırın. SSMS'de proje sunucusundaki `YYS_V3_Demo` veritabanını seçin. [ER diyagramını](er.svg), `database/05-procedures/02-housing.sql` dosyasını ve [işlem kanıtını](evidence/transactions.txt) hazır tutun.

Örnek öğrenci ve tutarlar başlangıç verisine aittir. Daha önce işlem yapılmışsa önce güncel durumu okuyun. Yeni bir gösterim için mevcut verileri silmeyin. Canlı geri alma deneyini aşağıdaki ayrı test bağlantısında hazırlayın.

### 00.00–00.45 · Problem ve tasarım

> Bir öğrenci yurda birkaç kez gelebilir ve aynı konaklama içinde oda değiştirebilir. Dün hangi yatakta kaldığını ve bugün ne kadar borcu olduğunu ayrı ayrı cevaplamak istiyorum. Bunun için öğrenci, konaklama ve yatak geçmişini üç ayrı tabloda tuttum.

Diyagramda `Student → Stay → Placement` yolunu izleyin. Ardından `Placement → Bed → Room → Block` ve `Stay → Charge → Payment` yollarını gösterin. Bir öğrencinin kaydı olduğu hâlde henüz konaklaması bulunmayabileceğini belirtin.

### 00.45–02.15 · Yatak değişikliğini kanıtlama

> Önce veritabanındaki mevcut durumu okuyorum. Beklentim, yerleştirme değişirken konaklama kimliğinin ve borcun aynı kalması.

Aşağıdaki sorguyu işlem öncesinde ve sonrasında çalıştırın. İlk iki sonuçta öğrencinin geçmişi ve yatakların bugünkü durumu, son sonuçta mali durum görünür.

```sql
SELECT s.[Number], h.Id AS StayId, p.Id AS PlacementId,
       b.Label, p.StartAt, p.EndAt
FROM yys.Student AS s
JOIN yys.Stay AS h ON h.StudentId = s.Id
JOIN yys.Placement AS p ON p.StayId = h.Id
JOIN yys.vBeds AS b ON b.BedId = p.BedId
WHERE s.[Number] = N'1042'
ORDER BY p.StartAt, p.Id;

SELECT Label, [State], PlacementId
FROM yys.vBeds
WHERE Label IN (N'A101-02', N'B204-01');

SELECT v.StayId, v.ChargeId, v.Amount, v.Paid, v.Balance
FROM yys.vBalances AS v
JOIN yys.Student AS s ON s.Id = v.StudentId
WHERE s.[Number] = N'1042';
```

`Ctrl+K` ile `1042` numaralı İpek Şahin'i açın. Başlangıç verisinde `A101-02` dolu, `B204-01` boştur. **Hızlı İşlemler → Oda değiştir** ile boş yatağı seçip işlemi tamamlayın. SSMS'de önceki satırın bitişini yeni satırın başlangıcıyla karşılaştırın.

> Tarayıcı mevcut yerleştirme kimliğini ve hedef yatak kimliğini gönderdi. API, `yys.usp_TransferBed` yordamını çağırdı. Yordam iki satır için aynı zamanı kullandı. Eski yatak boşaldı, yeni yatak doldu. Toplam dolu yatak sayısı sabit kaldı.

### 02.15–03.20 · Kısmi ödeme ve iptal

> Bir tahakkuka birden fazla makbuz bağlanabilir. Tahakkuk tutarını ödeme sayısıyla çarpmamak için önce geçerli ödemeleri tahakkuk başına topluyorum.

Başlangıç bakiyesi 1.000 TL ise **Ödeme al** ile önce 300 TL, sonra 200 TL tahsil edin. Son sorguda `Paid = 500` ve `Balance = 500` değerlerini gösterin. 200 TL'lik makbuzu gerekçe girerek iptal edin. Aynı sorguda `Paid = 300` ve `Balance = 700` beklenir. İlk makbuzun geçerli kaldığını ve ikinci makbuzun iptal kaydını göstermek için şu sorguyu kullanın.

```sql
SELECT p.Id AS Makbuz, p.Amount AS Tutar,
       r.ReversedAt AS IptalZamani, r.Reason AS Gerekce
FROM yys.Payment AS p
JOIN yys.vBalances AS v ON v.ChargeId = p.ChargeId
JOIN yys.Student AS s ON s.Id = v.StudentId
LEFT JOIN yys.PaymentReversal AS r ON r.PaymentId = p.Id
WHERE s.[Number] = N'1042'
ORDER BY p.Id;
```

### 03.20–04.50 · Başarısız işlem ve geri alma

Gösterimden önce ayrı bir PowerShell penceresinde şu komutlarla yeni bir test veritabanı oluşturun. SSMS'de yeni bir bağlantı açın ve yazdırılan adı seçin. `SELECT DB_NAME(), @@TRANCOUNT;` ile test adını ve açık işlem sayısının sıfır olduğunu doğrulayın.

```powershell
$test = 'YYS_V3_Test_Sozlu_' + [guid]::NewGuid().ToString('N')
./scripts/Migrate.ps1 -Database $test
$test
```

Bu bağlantıda `database/07-transactions/TX01.sql` dosyasının tamamını çalıştırın. Dosya kendi örneğini kurar. İlk devir 01'den 02'ye başarıyla tamamlanır. İkinci denemede 02'den 03'e geçiş sırasında geçici tetikleyici eski satırın kapandığını gördükten sonra `51941` hatasını üretir.

> Dolu yatağı seçmek daha yazma başlamadan reddedilebilir. Burada ilk değişikliğin gerçekten yapıldığını gördük. İkinci adımda oluşan hatadan sonra 02 hâlâ dolu, 03 hâlâ boş. Önceki satırların tamamı ve iz sayısı aynı. Açık işlem sayısı ve işlem durumu sıfır. Geçici tetikleyici kaldırıldı.

Son sonuçta `51941`, `0`, `0`, `NULL` değerlerini gösterin. Canlı deney için zaman yoksa [kayıtlı sonuçları](evidence/transactions.txt) açıp bunların önceki koşumdan geldiğini belirtin.

### 04.50–06.00 · Eşzamanlılık ve sınırlar

> Aynı son yatağı iki ayrı bağlantıdan istedik. Bir işlem tamamlandı, diğerine 51005 döndü. Ayrıca 100 TL borca aynı anda iki ayrı 70 TL ödeme gönderdik. Bir ödeme kabul edildi, diğeri 51008 ile reddedildi. Bakiye 30 TL kaldı.

Kanıtta `TX02` ve `FIN01` satırlarını gösterin. Yazma yordamlarının ortak kilidinin bekleme maliyetini açıklayın. [Test defterinden](tests-tr.md) bir senaryo seçip beklenen sonuçla gözlemi eşleştirin. Son cümlede temel çıkarımı vurgulayın.

> Aynı iş kuralını arayüzden gözlemleyebiliyor, veritabanında denetleyebiliyor ve ayrı bir testte hata üreterek sınayabiliyorum.

## Olası sorular ve kısa yanıtlar

### Veri modeli ve normalleştirme

**1. Neden öğrenci tablosuna güncel yatağı yazmadınız?**

Öğrenciye ait kimlik bilgileri kayıt boyunca sürer. Yatak atamasının ise başlangıcı ve bitişi vardır. `Stay` tekrar kabulü, `Placement` aynı konaklama içindeki değişiklikleri korur. Güncel yatak açık yerleştirmeden okunur.

**2. Birincil anahtar ile aday anahtar arasındaki fark nedir?**

Aday anahtar, satırı tekil belirleyen en küçük sütun kümesidir. Bunlardan biri birincil anahtar seçilir. `Student.Id` birincil anahtar, `Student.Number` tekil öğrenci numarasıdır. `Room` için `(BlockId, Number)` da aday anahtardır. Böylece iki blokta aynı oda numarası kullanılabilir.

**3. Üçüncü normal biçimi nasıl savunursunuz?**

Birinci normal biçimde her değer atomiktir. Örneğin her makbuz ayrı satırdır. İkinci normal biçimde anahtar dışı öznitelikler bileşik aday anahtarın tamamına bağlıdır. `Placement` içinde `(StayId, StartAt)` bir aday anahtardır. Öğrenci kimliğini buraya ekleseydik yalnızca `StayId` ile belirlenirdi. Üçüncü normal biçimde her önemsiz olmayan işlevsel bağımlılığın belirleyicisi süper anahtar olmalı veya bağımlı öznitelik bir aday anahtarın parçası olmalıdır. Odanın blok kimliği ve bloğun adı kendi tablolarında tutulur. Böylece bir blok adını değiştirmek için yatak satırlarını güncellemek gerekmez.

**4. Personel ile görev arasında neden ara tablo var?**

Bir kişi farklı zamanlarda farklı görevler üstlenebilir. Aynı görev farklı personele verilebilir. `StaffDuty` kişi, görev ve zaman aralığını birlikte kaydeder. `tr_StaffDuty` aynı kişinin çakışan görevlendirmelerini engeller.

**5. Boş yatak sayısını nasıl hesaplarsınız?**

`vBeds` önce oda ve yatak için kullanıma açıklığı kontrol eder. Bakımdakiler fiziksel kapasiteye girer, işletme kapasitesi dışında kalır. Kullanılabilir bir yatakta açık yerleştirme varsa yatak doludur. Yoksa boştur. Geçici kapı çıkışı doluluğu değiştirmez.

### SQL ve iş kuralları

**6. Hangi kuralı hangi SQL nesnesine verdiniz?**

Pozitif ödeme tutarını `CHECK`, geçerli tahakkuk bağlantısını `FOREIGN KEY`, tek iptali `UNIQUE` korur. `DEFAULT` değeri belirtilmeyen izni taslak başlatır. Farklı satırların zaman aralıklarını karşılaştırmak için tetikleyici kullanılır. Bir işin birden çok adımını yordam yönetir.

**7. Yordam, tetikleyici ve işlem arasındaki fark nedir?**

Yordam parametrelerle açıkça çağrılır. Tetikleyici ilgili veri değişikliğiyle otomatik çalışır. İşlem birden fazla değişikliğin birlikte kalıcı olmasını veya geri alınmasını sağlar. Örneğin `usp_CheckIn` aynı işlemde `Stay` ve `Placement` ekler. Yerleştirme denetimi başarısız olursa açıkta konaklama kalmaz.

**8. Bir tetikleyici birden çok satırda doğru çalışır mı?**

SQL Server DML tetikleyicisini ifade başına çalıştırır. `inserted` yeni, `deleted` eski satır kümesini taşır. Güncellemede iki küme birlikte kullanılır. `TR01` sınaması, birden çok satırdan biri geçersiz olduğunda bütün değişikliğin reddini ve etkisiz güncellemede gereksiz denetim izi üretilmediğini denetler.

**9. Gerçek bir DELETE örneği verebilir misiniz?**

`usp_DeleteLeaveDraft` yalnız taslak izin için fiziksel silmeye izin verir. `tr_LeaveRequest` durum denetimini veri katmanında da uygular. Tahsilat düzeltmesinde ise ayrı bir `PaymentReversal` satırı eklenir. Böylece önceki makbuzun izi korunur.

**10. Tekil indeks varken neden ayrıca zaman denetimi var?**

`UX_Stay_Open`, `UX_Placement_Stay` ve `UX_Placement_Bed` yalnız `EndAt IS NULL` satırlarını kapsar. İki kapalı tarih aralığı da çakışabilir. Tetikleyiciler bu durumu denetler. Bitiş anı aralığın dışında olduğundan 10.00'da biten bir atamayı tam 10.00'da başlayan bir başkası izleyebilir.

**11. LEFT JOIN ile INNER JOIN farkı nerede görünür?**

`Q01` güncel yerleştirmesi bulunan öğrencileri gösterir. `Q06` borcu bulunmayan öğrenciyi de listeler. Küçük örnekte 1045 numaralı öğrencinin tutarları sıfırdır. `vBalances` ödeme bulunmayan tahakkuku da korur ve ödenen tutarı sıfıra çevirir.

**12. WHERE ve HAVING ne zaman uygulanır?**

`WHERE` gruplamaya katılacak satırları seçer. `HAVING` toplama sonrasında oluşan grupları süzer. `database/09-queries/Q03.sql` dosyasında kapasitesi dolan odalar grup değerleriyle seçilir. Küçük örnekte A101 için iki kullanılabilir yatağın ikisi de doludur.

**13. İzin onayı öğrencinin yurttan çıktığını gösterir mi?**

İzin, belirli bir döneme ilişkin idari karardır. Fiilî hareket `GateEvent` kaydıyla izlenir. Öğrenci başlangıçta içeride kabul edilir. İlk hareket çıkıştır, sonraki yönler sırayla değişir. Ayrılışta `tr_Stay` taslakları, bekleyen talepleri ve bitişi ayrılıştan sonra olan onaylı izinleri iptal eder.

### Hata yönetimi ve güvenilirlik

**14. Aynı öğrencinin iki yatağı eşzamanlı almasını ne önler?**

Yazma yordamları işlem içinde `sp_getapplock` ile `yys:write` kaynağını özel kipte kilitler ve güncel durumu kontrol eder. Filtreli tekil indeksler açık kayıtların çokluğunu ayrıca sınırlar. İki bağlantı aynı öğrenciyi yerleştirmeye çalıştığında ikinci işlem `51002` ile reddedilir. Tek kilit, bağımsız yazma işlemlerini de bekletebilir.

**15. İşlem hata aldığında hangi adımlar izlenir?**

`SET XACT_ABORT ON` ile çalışan yordam `TRY` içinde işlemi başlatır ve başarıda `COMMIT` çalıştırır. `CATCH` içinde `XACT_STATE()` sıfırdan farklıysa `ROLLBACK` çalışır. `THROW` özgün hatayı iletir. Yazma yordamları kendi işlem sınırlarını yönettikleri için açık bir dış işlemle çağrıldıklarında `51011` üretir.

**16. Bağlantı ödeme sırasında kesilirse ikinci makbuzu nasıl önlersiniz?**

İstemci aynı ödeme denemesinde `RequestKey` değerini korur. `usp_Payment` daha önce aynı anahtar, tahakkuk ve tutar kaydedilmişse var olan makbuz kimliğini döndürür. Aynı anahtarla farklı bilgi gönderilirse `51012` üretir. Bağlantı kesilse de başlamış bir yanıt tarayıcıya ulaşabilir. Kanıt olarak ödeme sayısını ve bakiye farkını kontrol ederiz.

**17. Eski formdan kayıt gelirse ne olur?**

Sürüm denetimli kayıtlarda `rowversion` eşleşmesi aranır. Yatak devrinde istemcinin gönderdiği yerleştirmenin hâlâ açık olması gerekir. Güncelliğini yitirmiş kayda `51003`, başka birinin aldığı hedef yatağa `51005` döner. API her ikisini de `HTTP 409` ile, farklı açıklamalarla bildirir.

**18. Arayüzde düğmenin gizlenmesi yeterli mi?**

Yetki API'de de denetlenir. Bina müdürü kendi binasına yönlendirilen öğrencinin kabulünü yapabilir. Mali yönetim yollarına erişemez. Kimliği doğrulanmamış isteğe `401`, rolü yetersiz kullanıcıya `403` döner. Uygulamanın SQL kullanıcısı `YysApp` doğrudan tablo değişikliği yapamaz. Yazma çağrıları parametreli yordamlardan geçer.

**19. Sonuçları nasıl yeniden üretirsiniz?**

Proje kökünde `./scripts/Test.ps1 -Screenshots` komutunu çalıştırırım. SQL, küçük rapor örneği, API ve tarayıcı deneyleri ayrı veritabanları kullanır. On iki sorgunun küçük veri kümesindeki [beklenen çıktıları](evidence/queries.txt) ile geniş örneğin toplamlarını ayrı değerlendiririm. Kabul grubu sayısı kod kapsamı yüzdesi vermez.

**20. Bir geliştirme hakkınız olsa neyi ölçerdiniz?**

Önce eşzamanlı yazma sayısı arttığında kilit bekleme süresini ölçerdim. Gerektiğinde öğrenci, yatak ve tahakkuk bazında kilitlemeyi sabit bir edinme sırasıyla denerdim. Sonra aynı yarış ve geri alma sınamalarını yeniden çalıştırırdım. Bu, mevcut sürümün tek yazma kilidine ilişkin bir geliştirme önerisidir.

## M15 · Reddin kaynağı

[Altı ayrı SQL deneyi](../database/10-tests/M15.sql) hata numarasıyla birlikte yordam adını veya sunucu iletisindeki etkin dizin adını doğrular.

- İkinci açık konaklamayı usp_CheckIn eklemeden önce 51002 ile reddetti.
- Doğrudan ekleme denemelerinde UX_Stay_Open, UX_Placement_Bed ve UX_Placement_Stay ayrı ayrı 2601 verdi.
- Çakışan vardiyada usp_Assign ve doğrudan eklemede tr_StaffDuty ayrı ayrı 51007 verdi. Kaynak ERROR_PROCEDURE ile ayrıldı.

Yordamlar kendi işlemlerini geri aldı. Doğrudan denemeler geri alındıktan sonra konaklama, yerleştirme, vardiya, işlem izi ve yatak görünümü iki yönlü EXCEPT ile eşleşti. Açık işlem kalmadı.

## Portal genişletmesini savunma

**Bir oda değişikliği iki öğrenciye aynı yatağı verebilir mi?**

Yordam yazma kilidini aldıktan sonra yerleştirmeyi ve boş yatağı tekrar denetler. Açık yerleştirmeler için süzülmüş tekil dizin ikinci korumadır. TX02 iki ayrı bağlantıyı yarışa sokar. TX1 aktarımın ortasındaki hatada eski yerleşimin, talebin ve bildirimlerin birlikte korunduğunu sınar.

**Çerez geçerliyken bir müdürün görevi değişirse ne olur?**

Erişim kimliği ile hesap sürümü her korumalı istekte doğrulanır. Önceki değer yeni görevi devralmaz. Ayrılış önizlemesi de hesap sürümünü içerir. Yetki değişiminden sonra kullanıcı tekrar giriş yapıp güncel önizlemeyi almalıdır.

**Karttaki ücret ve kontenjan niçin değişebilir?**

Başka bir oturum aynı anda ödeme yapabilir veya son yeri onaylayabilir. Gösterilen değerler karar anında yeniden denetlenir. Ödeme numarası ile isteğin anahtarı farklıdır. Aynı isteğin tekrarı ikinci bir makbuz üretmez. İnternet ve ödeme hizmetleri yalnız sınıf gösterimidir.
