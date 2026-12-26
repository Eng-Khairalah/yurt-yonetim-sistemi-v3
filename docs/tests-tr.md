# Doğrulama defteri

## v3.0.1 · Belge doğrulaması

111 geçiş sonunda 34 iş tablosu (yys) ve 2 teknik tablo (dbo) bulunur. [Güncel SQL Server kataloğu](catalog-current-tr.md) 36 tabloyu ayrı ayrı gösterir. ER diyagramı iş şemasını kapsar. Bu sürümde uygulama değişmedi. Kabul sonuçları önceki koşumdan aktarıldı.

## v3.0.0 · Son kabul

Kullanıcı REV-001–044 kapsamındaki son manuel incelemeyi onayladı. [Onaylanan kaynak](https://github.com/Eng-Khairalah/yurt-yonetim-sistemi-v3/commit/a5d1b9cd72c9c551712e00956e92921063f33453) ve [birleştirme kaydı](https://github.com/Eng-Khairalah/yurt-yonetim-sistemi-v3/pull/5) temel alındı. Uygulama, şema ve önceki geçişler korunur. Aşağıdaki 227 sonuç onaylı koşuma aittir. Akademik kurulum ve sunum denetimleri ayrıca değerlendirilir.

Deneme kurulumunda 6 bina, 99 oda, 389 yatak, 304 öğrenci, 5 personel, 83 izin, 483 tahakkuk, 403 makbuz, 4 program, 2 katılım kaydı, 15 bildirim, 2 hizmet talebi ve 1 internet başvurusu doğrulandı. Q05 iki yerleşim dönemi, Q06 örneği 700 TL bakiye verdi. DBCC ve 916 katalog satırı denetlendi.

## 0111 · İkinci inceleme

[Uygulama a687a94](https://github.com/Eng-Khairalah/yurt-yonetim-sistemi-v3/commit/a687a949454cb5169a0c7471937415e98e8a5c8d) için git archive kopyasında scripts/Test.ps1 bir kez çalıştı. Koşum 75f70a568baf. [Seçilmiş koşum satırları](evidence/phase2-tests.txt) · [REV-031–044](manual-review-phase-2-progress.md)

| Grup | Başarılı | Hata | Atlanan |
|---|---:|---:|---:|
| Vitest | 52 | 0 | 0 |
| ASP.NET Core API | 18 | 0 | 0 |
| Rapor | 1 | 0 | 0 |
| Chrome tarayıcı | 21 | 0 | 0 |
| Regresyon | 135 | 0 | 0 |
| Toplam | 227 | 0 | 0 |

225 sınama korundu. event-cards ve phase2-notices eklendi. Ek deneyler toplama katılmadı. 111 geçiş, 916 başvuru satırı, 100 OpenAPI işlemi, temiz kurulum, tekrar, 26 geçişten yükseltme, tarihsel mali veriler, sapma reddi, eşzamanlı yazma, işlem geri alma ve yabancı anahtarlar doğrulandı. Son TX1 deneyinde yerleşim, talep, işlem izi ve bildirim sayısı korundu.

Edge üzerinde yeni bina ve yeni müdürle tr-TR, ar-SA, ar-YE ve en-US ayarlarında Türkçe takvim sınandı. SQL Server aynı yıllık görevlendirmeye bağlı 1–4 Haziran 2097 tarihli dört 10.00–14.00 vardiyasını doğruladı. Playwright Firefox ve WebKit kurulu olmadığı için bu iki tarayıcıda koşum yapılmadı. TestSprite çalıştırılmadı.

### Değişen beklentiler

- portal-home, rev-manager ve authority özetin ayrı olduğunu, doluluğu ve sınırları denetler. block-transfer, local-departure-ui, reassignment ve manager-workflows ilgili işlemi yeni yerleşim veya öğrenci sayfasında arar. Yeniden girişte oda görünümüne açıkça geçilir.
- block-shifts artık yıllık görevlendirmeyi vardiya olarak saymaz. Gerçek çakışma, kapsam, sınır ve eşzamanlı istekleri denetler.
- program-ui kararı program ayrıntısında arar. portal-leave-ui gereksiz yönergenin kaldırıldığını ve okunan bildirimin yalnız geçmişte kaldığını denetler.

## Tarihsel sonuçlar · 0106 kabul sınamaları

Uygulama c526b39. PowerShell 7 ile scripts/Test.ps1 koşumu 0ae26afc93ff. Kaynak arşivi üzerinden yeni veritabanları kullanıldı. [REV-001–030 kanıtları](manual-review-progress.md) · [Bağımsız sınama yönergesi](qa-verification-tr.md)

| Grup | İlk geçiş | Düzeltme sonrası benzersiz başarılı |
|---|---:|---:|
| Vitest | 52 | 52 |
| ASP.NET Core API | 18 | 18 |
| Rapor | 1 | 1 |
| Chrome tarayıcı | 21 | 21 |
| Regresyon | 132 | 133 |
| Toplam | 224 | 225 |

İlk çalıştırmada tek hata SM01 oldu. Yeni üçüncü binanın sayısal kodu A kodundan önce sıralandı. smoke.spec.ts artık A · Akdeniz seçeneğinin tek olduğunu doğrulayıp etiketiyle seçiyor. Aynı regresyon veritabanında tekrar 1/1 geçti. Ardından 10-tests/move-rollback.sql yerleşim, talep, işlem izi ve bildirimin korunduğunu doğruladı. Bu sonuç tam koşum ile hedefli tekrarın birleşimidir. Uygulama kodu değişmedi. Açık hata ve atlanan test yok. Önceki 218 teste yedi yeni Playwright senaryosu eklendi. SQL, Edge ve ek rol kontrolleri toplama ikinci kez katılmadı.

Temiz kurulum, 26 geçişten yükseltme, tarihsel veri, tekrarlı kurulum, sapma reddi, eşzamanlı yazma, TX01 ve ilişkiler doğrulandı. SQL Server yys sayımı 34 tablo, 238 alan, 64 FK, 52 CHECK, 81 yordam, 33 tetikleyici, 4 görünüm ve 82 dizin verdi. dbo şemasında iki teknik tablo vardır. OpenAPI 99 yöntem ve yol içerir.

Yerel çalışma kaydı .local/qa-c526b397/all.log dosyasındadır. Ham günlükler pakete alınmaz. [İzin filtresi](evidence/ui/rev-izin.png) ve [hedef seçimi](evidence/ui/rev-hedef.png) yalnız sentetik örnekler içerir.

[0099 hedefli sınamalar ve sürümler](functional-upgrade-progress.md). Aşağıdaki önceki teslim sayıları tarihsel ölçümlerdir.

## Nasıl tekrarlanır?

Kurulumdan sonra kökte PowerShell 7 ile `./scripts/Test.ps1 -Screenshots` çalıştırın. Komut beş ana hedef oluşturur. Geçiş, katalog ve örnek veri deneyleri ek yalıtılmış hedefler kullanır. `_Sql` boş şemada başlar. `_Reports` dört öğrencili küçük örneği, `_Api`, `_Browser` ve `_Regression` geniş örneğin ayrı kopyalarını kullanır. SQL, HTTP ve Chrome aynı bilgisayardadır. Testlerin oluşturduğu veritabanları silinmez. Çıktı `.local/run-<kimlik>/test.txt`, görseller aynı dizindeki `ui` altındadır. Test kayıtları kişisel veri içermez. Erişim dosyalarını paylaşmayın.

## Tarihsel sonuçlar · Portal sürümü · 8a1ca5d3cf3d

23 Aralık 2026 tarihinde a0d98c0 kaynaklarıyla kökten tam koşum tamamlandı. Kilitli .NET bağımlılıkları, derleme, ESLint, TypeScript ve 76 HTTP yöntem–yol çifti doğrulandı. Test keşfi 61 dosyada 98 Playwright sınaması belirledi.

| Grup | Geçen | Denetim |
|---|---:|---|
| Vitest | 30/30 | Tarih, saat, rakamlar ve arayüz yardımcıları |
| .NET | 18/18 | API, yetki kapsamı, oturum ve iş kuralları |
| Reports | 1/1 | Q01–Q12 için SQL, API ve ekran karşılaştırması |
| Browser | 21/21 | Gezinme, öğrenci yaşam döngüsü, rapor günü, ödeme ve erişilebilirlik |
| Regression | 76/76 | Üç portal, bağımsız oturumlar, H01–H04, yetki devri, talepler, hizmetler ve programlar |

SQL deneyleri bu sayılara dahil değildir. 74 geçişin yeniden çalıştırılması, 788 katalog girdisi, tarihsel yükseltme, veri koruma, kısıtlar, yarışlar ve geri alma denetlendi. Bilinmeyen örnek veri geçmişinde kayıtlar korundu ve hesap açılmadı. Tarayıcı işleminden sonra SQL, 1042 için B / 204 / 01, 300 TL ödeme ve 700 TL bakiye gösterdi.

Önceki d9aca9e5066a koşumunda Browser 19/21 kaldı. Yinelenen düğme adı için seçici kapsamı daraltıldı, kaydırmadan önce verinin yüklenmesi beklendi. Tabloda yalnız son tam koşum yer alır. Masaüstü ve mobil ekranların on görüntüsü incelendi. [İnceleme sırası](evidence/ui/review-queue.png) ayrı Release gösteriminden alınmıştır. [Bulgu kanıtları](audit-remediation-tr.md) her düzeltmenin kapsamını açıklar.

## Önceki akademik teslim · 8aaa70b5d37d

Aşağıda SQL dosyaları için kök `database/10-tests`, tarayıcı için `src/web/e2e` ve kanıt için `docs/evidence` dizinidir. Her satır yukarıdaki komutun bir parçasıdır. SQL betikleri beklenmeyen başarıyı da THROW ile hata sayar. Kimlik sütunları koşuma göre değişebilir. 17 kimlik iş gereksinimi gruplarını sayar. Satır, dal veya kod kapsamı yüzdesi ölçülmedi.

8aaa70b5d37d koşumunda 24 Vitest, 14 .NET ve 18 Playwright testi geçti. Bunlara ek olarak doğrudan SQL sınamaları çalıştı. 17 kabul grubunda başarısız, engellenmiş veya çalıştırılmamış grup kalmadı. Derleme, TypeScript ve ESLint denetimleri geçti.

### Doğrudan SQL Server

|Kimlik ve durum|Hazırlık ve eylem|Beklenti|Gözlem ve kanıt|
|---|---|---|---|
|DB01 · Geçti|DB01.sql ile yinelenen kod, olmayan bina, NULL ad, ters tarih ve Enabled verilmemiş yatak|İlk dört satır reddedilir, yatak etkin olur|2627, 547, 515, 547 ve Enabled=1. schema.txt, son nesne sayıları catalog.txt|
|DB02 · Geçti|DB02.sql ile aynı yatak ve öğrenci için eşzamanlı açık kayıt, geçmişte kesişen ve bitişik aralıklar|Her anda tek yatak, tek sakin. Ortak sınır geçerli|51005, 51002 ve 51007. Bitişik dönem kabul edildi. transactions.txt|
|TX01 · Geçti|07-transactions/TX01.sql ile bir devir yap, sonraki devirde ilk yazıdan sonra kontrollü hata üret|İlk devir kalır. İkinci hedef boş, iz sayısı aynı, açık işlem yok|transactions.txt örneğinde 32 bittiği anda 33 başladı. 51941 sonrasında 33 açık, izler 98 → 98. @@TRANCOUNT ve XACT_STATE() sıfır, geçici tetikleyici kaldırıldı|
|TX02 · Geçti|scripts/Races.ps1 ile iki bağımsız oturumu son yatakta, sonra aynı öğrencide yarıştır|Her yarışta tek kazanan, bir konaklama ve bir açık atama|Kaybedenler 51005 ve 51002. Oturumlar ve zamanlar transactions.txt içinde|
|TR01 · Geçti|TR01.sql ile toplu izin ekle, değiştir ve sil. Değişmeyen güncelleme ile üç karma küme dene|Gerçek değişiklik başına iz, hatalı küme tümüyle geri döner|4 INSERT, 2 geçiş, 2 DELETE. Etkisiz UPDATE için ek iz yok. Üç ret 51009. TR01.txt|
|FIN01 · Geçti|procedures.sql ile 1.000 TL için 300 ve 200 öde, anahtarı tekrarla, ikinci makbuzu iki kez iptal etmeyi dene. Races.ps1 ile 100 TL için iki 70 TL yarıştır|Tek makbuz, tek iptal ve negatif olmayan bakiye|Kalan 500 sonra 700 TL. Anahtarın farklı tutarda kullanımı 51012, ikinci iptal 51002. Yarışta 51008 ve 30 TL bakiye. procedures.txt ve transactions.txt|
|LV01 · Geçti|procedures.sql ve lifecycle.spec.ts ile taslağı sil, onaylı izni silmeyi ve kesişen izni onaylamayı dene. Çıkış ve giriş yap|Yalnız taslak silinir, yatak tutulur|51009 ve 51007. Onay korundu, diğer istek bekliyor. Ardışık iki çıkış 51013. procedures.txt, browser.txt|
|HR01 · Geçti|Aynı çalışana çakışan ve bitişik iki görev ver, görevsizi listede ara. procedures.sql, lifecycle.spec.ts, Q11|Çakışma reddedilir, görevsiz için sıfır görünür|51007. SQL örneğinde atamalar 2 ve 0. Q11 küçük kümesinde 1, 2, 0. procedures.txt, queries.txt|
|OUT01 · Geçti|procedures.sql ve lifecycle.spec.ts ile borçlu ayrıl, eski kayda yatak eklemeyi dene ve yeniden al|Onay gerekir, eski yatak boşalır, borç ayrılan dönemde kalır|51006, sonra 51004. SQL örneğinde eski borç 700 TL. Chrome örneğinde 1045 için 25,50 TL ve yeni F124-02. procedures.txt ve browser.txt|

### Uygulama ve raporlar

|Kimlik ve durum|Hazırlık ve eylem|Beklenti|Gözlem ve kanıt|
|---|---|---|---|
|API01 · Geçti|tests/ApiTests ile oturumu ve rolü değiştir, CSRF başlığını çıkar, eski sürümü gönder. scripts/Offline.ps1 ile bulunmayan hedefe bağlan|401, 403, 409 ve 503. Yetkisiz veya eski satır yazılmaz|Kestrel ve denetimli saatte 39 dk 59 sn etkin oturum 200, 40 dk 1 sn boşta 401, yenilenen 200. Rol ve CSRF 403, eski sürüm 409. SQL kesintisinde tanı kimlikli 503. api.txt ve run.txt|
|UI01 · Geçti|classroom, lifecycle, signup, retry dosyalarında iki sekme, çift tıklama, Enter, geri, yenileme, kesinti ve tekrar|Tek kayıt, hata sonrası form korunur|Aynı numara 409. 95001, 29.02.2004 ve F123-03 doğrulandı. 1044 için 12,75 TL tek ödeme. browser.txt ve run.txt|
|UI02 · Geçti|navigation.spec.ts içinde tr-TR, ar-YE ve en-US ile 360, 768, 1366 ve 1920 px|Türkçe eşleme, Latin rakamı, doğru tutar ve tarih|12 birleşim geçti. İki Arap rakam dizisi ve ondalık ayraçlar ayrıca birim testlerinde sınandı. run.txt ve api.txt|
|UI03 · Geçti|navigation ve cards ile uzun sayfayı ve tabloyu kaydır, görünür kısayola bas, menüyü aç. Profil, geri, ileri ve yeniden yükleme|Üst çubuk ve etkin hedef görünür. Listeye dönüşte konum korunur|360 ve 1366 px genişlikte çubuk üst kenardan 1 pikselden az saptı. Oda ve öğrenci listelerine dönüşte durum korundu. run.txt|
|UI04 · Geçti|navigation ve classroom ile tıklama, Ctrl+K, hızlı arama, klavye seçimi, Escape ve üç rolde kısayol|Son arama geçerli, odak geri gelir, form açılışı yazmaz|Rol seçenekleri, öğrenci bağlamı, odak ve yazma istekleri denetlendi. run.txt ve ui/*-lookup.png, ui/*-quick.png|
|UI05 · Geçti|navigation ve zoom ile dört genişlik, azaltılmış hareket, klavye ve %200 Chrome yakınlaştırma|Metin ve menü kullanılabilir, sayfa yatay taşmaz|Yakınlaştırmada 683 × 384 CSS pikseli, taşma 0. Kaydırma sonrası Odalar açıldı. run.txt, ui/|
|UI06 · Geçti|cards ile dört kartı listeleriyle karşılaştır. classroom ile 1042 için devir ve ödeme yap, sayfalara dön. browser.sql ile bağımsız oku|Özet ve detay yenilenir. Tek devir ve tek tahsilat|Başlangıçta 242 sakin, 138 boş, 122.100 TL ve 21 bekleyen izin. Son durumda B204-01, 300 TL ödeme, 700 TL kalan. browser.txt ve ui/|
|REP01 · Geçti|scripts/Queries.ps1, reports.spec.ts ve ApiTests ile Q01–12 çalıştır|Küçük örneğin sabit sonuçları ve sıfırları SQL, API ve ekranda eşleşir|Satır sayıları 2, 3, 1, 2, 2, 4, 3, 1, 1, 2, 3, 1. Q06 net 700 ve kalan 2.100 TL. Geniş kümede ayrıca SQL ve HTTP sayıları karşılaştırıldı. queries.txt, reports.txt ve api.txt|

### Bulgular ve sınırlar

- İlk birleşik çağrıda PowerShell tek dosya adını harflere böldü. Küçük kümede yanlışlıkla 16 test koştu, 6 başarısız oldu. Dosya seçimi artık açıkça metin dizisidir. Ayrı bir derleme, önceki test sunucusu DLL kullanırken kilide takıldı. Test koşumlarını aynı klasörde üst üste başlatmayın.
- Test kopyasındaki ilk geçişe eklenen yorum 51000 ile reddedildi. 26 satırın özeti değişmedi. Uygulanan asıl dosyalar korunur. Şema denetimi ve kayıtlar run.txt içindedir.
- Arap rakamları aramadan önce dönüştürüldü. Escape ile odak geri gelirken sayfanın kayması giderildi. Ağ kapalıyken form korunuyor. İkinci denemede gönderim başladıktan sonra ağ kesildiğinde Chrome devam eden yanıtı teslim edebildi. Aynı anahtar yeniden gönderildi ve ikinci tahsilat oluşmadı. Her denemede yanıtın düşmesi garanti edilmiyor.
- SQL Server bağlantı havuzu, kimlik bağlamı sıfırlanırken görülen 596 sonrasında kapalı tutuldu. Rapor toplamında SQL Server boş değerleri atladığını bildirebilir. Sıfır ve NULL satırları ayrıca karşılaştırıldı.
- Chrome masaüstü ve dar görünüm kullanıldı. Fiziksel telefon, farklı tarayıcı motorları, çok makineli yük, uzun süreli dayanıklılık ve üretim dağıtımı sınanmadı. Bunlar kabul kimliklerinin dışındadır.

### Ölçüm

`./scripts/Measure.ps1 -Database YYS_V3_Demo` ile 304 öğrenci, 99 oda, 389 yatak, 243 konaklama, 244 yerleşim, 483 tahakkuk ve 403 makbuz üzerinde ilk tur hariç 30 tekrar yapıldı. SQL Server içinde geçici sonuç yazımı dahil, ağ ve HTTP hariç ortalama süreler boş yatak için 7,094 ms, İr araması için 19,615 ms, bakiye için 10,076 ms oldu. Satır sayıları ve uç değerler performance.txt içindedir. Yerel örnek hacmi üretim tahmini vermez.

PK ve aday anahtar dizinleri kimliği ve tekilliği korur. Üç süzülmüş tekil dizin öğrenci, konaklama ve yatak başına en fazla bir açık satır bırakır. IX_Student_Name soyada göre sıralamayı ve adla aramayı, IX_Payment_Charge tahakkuk başına toplamayı, IX_Leave_Period konaklama ve başlangıca göre kesişim kontrolünü destekler. Aranan sözcük metin ortasındaysa tarama gerekebilir. Bu ölçüm tek tek dizin kazancını ayırmaz.

## M15 · Reddin kaynağı

[Altı ayrı SQL deneyi](../database/10-tests/M15.sql) hata numarasıyla birlikte yordam adını veya sunucu iletisindeki etkin dizin adını doğrular.

- İkinci açık konaklamayı usp_CheckIn eklemeden önce 51002 ile reddetti.
- Doğrudan ekleme denemelerinde UX_Stay_Open, UX_Placement_Bed ve UX_Placement_Stay ayrı ayrı 2601 verdi.
- Çakışan vardiyada usp_Assign ve doğrudan eklemede tr_StaffDuty ayrı ayrı 51007 verdi. Kaynak ERROR_PROCEDURE ile ayrıldı.

Yordamlar kendi işlemlerini geri aldı. Doğrudan denemeler geri alındıktan sonra konaklama, yerleştirme, vardiya, işlem izi ve yatak görünümü iki yönlü EXCEPT ile eşleşti. Açık işlem kalmadı.

## İkinci kalite incelemesi

[22 bulgunun yerel kanıtları ve yetki matrisi](qa-tr.md), [26 senaryo eşlemesi, dil denetimi ve dış koşum](qa-verification-tr.md) ile [0091 şema eki](qa-schema-tr.md) ayrı tutulur. İlk teslimin sınama sonuçları bu değişikliklerin kanıtı sayılmaz.
