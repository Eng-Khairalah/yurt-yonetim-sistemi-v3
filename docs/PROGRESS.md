# YYS V3 uygulama günlüğü

## v3.0.2 · Akademik paket düzeni

`./scripts/Package.ps1 -Academic` dokuz bölüm için çevrimdışı HTML dizinleri oluşturur. Sunum ZIP dışında Sunum klasöründedir. 840 dosya ve 349 ek kopya yerine 487 benzersiz dosya bulunur. SHA-256 listesi, 646 yerel bağlantı ve önceki konuların hedefleri doğrulandı. Ayrı klasöre açılan ZIP üzerinden Academic.ps1 ve Start.ps1 ile temiz kurulum ve HTTP 200 doğrulandı. 111 geçiş, 916 katalog girdisi, 34 iş tablosu ve 65 ilişki korundu. Uygulama ve sınama kaynakları değişmedi. 227 sınama yeniden çalıştırılmadı.

## v3.0.1 · Akademik belge düzeltmesi

YYS_V3_Demo_Academic300 salt okunur denetlendi. 111 geçiş ve 916 katalog girdisi doğrulandı. [Katalog](catalog-current-tr.md) 34 iş tablosunu ve 2 teknik tabloyu ayrı sayar. 239 iş alanı ve 65 bağlantı SQL, model, sözlük ve iki ER çıktısıyla karşılaştırıldı. Kapak düzeltildi. Raporun 10 ve sunumun 3 sayfası yeniden yazdırılıp metin ve görüntü olarak incelendi. Önceki 227 sınama sonucu korundu. Uygulama, geçişler ve veriler değiştirilmedi. Paket komutu `./scripts/Package.ps1 -Academic`.

## v3.0.0 · Akademik teslim

REV-001–044 kullanıcı kabulü tamamlandı. Onaylanan a5d1b9c üzerindeki uygulama ve 111 geçiş aynen korundu. 227/227 önceki kanıt yeniden kullanıldı. Ayrı dizinde Academic.ps1 ile temiz kurulum, 111 dosya özeti, 916 katalog satırı, DBCC, 100 OpenAPI işlemi ve Chrome üzerinde beş bağımsız hesap doğrulandı. B binasında 2 boş yatak ve 1 bakım yatağı olduğu SQL ile karşılaştırıldı. İki öğrenci yalnız kendi taleplerini ve programlarını gördü. Başka bilgisayarda kurulum sınanmadı.

YYS-V3-v3.0.0-Akademik-Teslim.zip · SHA256 6CC2AB1C6C4AC282F7B651BA21BD7CF7B3B68724B42432342AC3F4CC193F8B49 · 834 dosya, 474 kaynak. Kurulum ve sunum için [hızlı başlangıç](../README.md) ile [ders gösterimi](sunum-tr.pdf). Günlük ZIP kapsamı dışındadır.

0111 · feature/final-manual-review-phase-2 · [teslim kaynağı](https://github.com/Eng-Khairalah/yurt-yonetim-sistemi-v3/commit/5a18a1331e86c54be3d9de32dbd1bdc432f133f4) · [REV-031–044](manual-review-phase-2-progress.md). Önceki 225 sınama ile iki ek senaryo 75f70a568baf koşumunda 227/227 geçti. TestSprite çalıştırılmadı.

- .local/inceleme-20261226-125233-a2b442c9/YYS-V3-Inceleme-20261226-125233-a2b442c9.zip · SHA256 92791FA5258B8476AA9182CED424F6D7E9C91A45EFD8E2E0C99819CF14736A1C. 827 dosya ve 470 kaynak eşleşti. Bu günlük paket kapsamı dışındadır.
- acilan/Uygulama altında YYS_V3_Test_Review111_75f70a ile yeni Release kurulumu, 111 geçiş, DBCC, 304 öğrenci, 244 yerleşim, 403 ödeme ve 100 OpenAPI işlemi doğrulandı. Chrome ve Edge üzerinde beşer giriş ve koyu tema geçti. Playwright Firefox ve WebKit yok. Yalnız 5508 deneme süreci durduruldu.
- Yeniden açmak için bu kopyada ./scripts/Start.ps1 -Database YYS_V3_Test_Review111_75f70a -Port 5508 çalıştırın. Parolalar yalnız bu kopyanın .local dizinindedir.
- Devam noktası GitHub. Önce gh pr list --head feature/final-manual-review-phase-2 --state all ile denetleyin. Birleştirme için PR kaydı ile main üzerindeki iki üst kaydı, kaynak için Kaynaklar.txt ve SHA256.txt dosyalarını karşılaştırın.

0106 teslim kontrolü · feature/final-manual-review-corrections · [958a6ab](https://github.com/Eng-Khairalah/yurt-yonetim-sistemi-v3/commit/958a6ab55c037eb9911dd688c4911e14b3eeb333) sonrası paket dizini düzeltildi. 30/30 ve hedefli tekrar dahil 225/225. YYS-V3-Inceleme-20261226-082243-48989a0a.zip, SHA256 3B4BE3364525489EBDBDCDF6884B929258D4BF83352E55E1FF296F6B30998837. 806 dosya, 460 kaynak. YYS_V3_Test_Review106 temiz Release kurulumu, 304 öğrenci, 106 geçiş, DBCC ve 5497 üzerinde 99 OpenAPI işlemi doğrulandı. Deneme sunucusu durduruldu. Birleştirme durumu için GitHub üzerinde bu dalın PR kaydına bakın.

Son inceleme · 0106 · [30 düzeltme ve devam noktası](manual-review-progress.md) · [Önceki 28 gereksinim](functional-upgrade-progress.md). Özgün gösterim hedefini yükseltmeyin.

Kurtarma sırasında git log --oneline, git status -sb ve git ls-remote origin ile son kaydı ve eşitlemeyi kontrol et. Gönderim kesilirse yalnız doğrulanmış uzak hedefe eksik kayıtları sırayla gönder. Yerel çalışma bilgileri .local altında kalır.

## 0 — Ortam

Boş ve bağımsız kök doğrulandı. Ödevin üç sayfası ve geliştirme şartnamesi okundu. PowerShell 7.7, .NET 10.0.402, Node 26.15, npm 11.21, Git 2.56.1 ve gh 2.106 mevcut. Kişisel hesap ve yeni özel depo doğrulandı. Express 17.0.1165.4 üzerinde Windows kimliğiyle master sorgulandı, aynı ön ekli veritabanı yok. Go sqlcmd bağlantısı zaman aşımına uğradığından ODBC 18 sqlcmd kullanılacak. Henüz kurulum betiği ve iş nesnesi yok. Sırada gereksinim matrisi var.

- 1 — Üç sayfa, §3.1–5 ve ek arayüz koşulları test kimliklerine eşlendi. Henüz koşulmadı. Sırada mantıksal tasarım var.

- 2 — 17 tablo, aday anahtarlar, aralıklar, roller ve 3NF gerekçesi hazır. Düzenlenebilir ER ile sözlük aynı modelden üretildi. Sırada sahiplik korumalı geçişler var.

- 3 — Dev kimliği ve boş geçiş kaydı doğrulandı. Sırada tek tek tablo doğrulaması var.

- 3.1 — Block (Bina) uygulandı. Verify.ps1 ile 1 tablo, kolon türleri, zorunluluk ve PK eşleşti. Sırada Student var.

- 3.2 — Student (Kayıtlı öğrenci) uygulandı. Verify.ps1 ile 2 tablo, kolon türleri, zorunluluk ve PK eşleşti. Sırada Staff var.

- 3.3 — Staff (Personel) uygulandı. Verify.ps1 ile 3 tablo, kolon türleri, zorunluluk ve PK eşleşti. Sırada Duty var.

- 3.4 — Duty (Görev tanımı) uygulandı. Verify.ps1 ile 4 tablo, kolon türleri, zorunluluk ve PK eşleşti. Sırada FeeType var.

- 3.5 — FeeType (Ücret türü) uygulandı. Verify.ps1 ile 5 tablo, kolon türleri, zorunluluk ve PK eşleşti. Sırada Room var.

- 3.6 — Room (Binadaki oda) uygulandı. Verify.ps1 ile 6 tablo, kolon türleri, zorunluluk ve PK eşleşti. Sırada Bed var.

- 3.7 — Bed (Oda içindeki fiziksel yatak) uygulandı. Verify.ps1 ile 7 tablo, kolon türleri, zorunluluk ve PK eşleşti. Sırada Stay var.

- 3.8 — Stay (Öğrencinin kesintisiz konaklaması) uygulandı. Verify.ps1 ile 8 tablo, kolon türleri, zorunluluk ve PK eşleşti. Sırada Placement var.

- 3.9 — Placement (Konaklamada yatak kullanım aralığı) uygulandı. Verify.ps1 ile 9 tablo, kolon türleri, zorunluluk ve PK eşleşti. Sırada Charge var.

- 3.10 — Charge (Aylık tahakkuk) uygulandı. Verify.ps1 ile 10 tablo, kolon türleri, zorunluluk ve PK eşleşti. Sırada Payment var.

- 3.11 — Payment (Ödeme makbuzu) uygulandı. Verify.ps1 ile 11 tablo, kolon türleri, zorunluluk ve PK eşleşti. Sırada PaymentReversal var.

- 3.12 — PaymentReversal (Makbuzun tamamını iptal eden kayıt) uygulandı. Verify.ps1 ile 12 tablo, kolon türleri, zorunluluk ve PK eşleşti. Sırada LeaveRequest var.

- 3.13 — LeaveRequest (Tek izin aralığı ve güncel karar) uygulandı. Verify.ps1 ile 13 tablo, kolon türleri, zorunluluk ve PK eşleşti. Sırada GateEvent var.

- 3.14 — GateEvent (Fiziksel giriş veya çıkış) uygulandı. Verify.ps1 ile 14 tablo, kolon türleri, zorunluluk ve PK eşleşti. Sırada StaffDuty var.

- 3.15 — StaffDuty (Personelin tarihli görev ataması) uygulandı. Verify.ps1 ile 15 tablo, kolon türleri, zorunluluk ve PK eşleşti. Sırada Account var.

- 3.16 — Account (Personelin oturum yetkisi) uygulandı. Verify.ps1 ile 16 tablo, kolon türleri, zorunluluk ve PK eşleşti. Sırada AuditEvent var.

- 3.17 — AuditEvent (Değişiklik izi) uygulandı. Verify.ps1 ile 17 tablo, kolon türleri, zorunluluk ve PK eşleşti. Sırada ilişkiler var.

- 3 — Tüm başvurular NO ACTION ile kuruldu. Verify -Relations yön ve güven durumunu karşılaştırdı, yetim oda 547 verdi. Sırada tekillik ve sınırlar var.

- 3 — Ayrı test veritabanında iki geçiş, DB01, ER ile 17 PK ve 15 FK ve aday anahtar kontrolü tamamlandı. Kanıt docs/evidence/schema.txt. Sırada görünümler ve işlem yordamları var.

- 4 — vBeds, vBalances ve yerel saat Dev üzerinde sorgulandı. Sırada yordamlar var.

- 4 — Öğrenci, bina, oda, yatak ve görev yordamları kuruldu. Eski sürüm 51003 ve çakışma 51007 test edildi. Sırada yerleşim var.

- 4 — İlk giriş ve devir işlemi, dolu hedef reddi ve iki okuma yordamı çalıştı. Sırada mali işlemler var.

- 4 — 1000 TL tahakkukta tekrar istek dahil 300 + 200 sonrası 500, iptal sonrası 700 TL doğrulandı. İkinci iptal reddedildi. Sırada izinler var.

- 4 — İzin taslağı silindi. Ardışık çıkış 51013 ile reddedildi, dönüş kabul edildi. Sırada tetikleyiciler var.

- 4 — On tetikleyici kuruldu. TR01 toplu değişimler ve geçersiz küme denetlendi. Sırada işlem ve yarış testleri var.

- 4 — DB02, TX01, TX02 ve FIN01 yarışları çalıştı. Ayrıntılar docs/evidence/transactions.txt. Sırada erişim sınırı ve kapsamlı yordam örnekleri var.

- 4 — YysApp doğrudan yazma için 229 aldı, aynı kimlik yordamla ekleyebildi. Sırada iş akışı örnekleri var.

- 4 — TX01 sonuç satırında nesne sorgusundan önce işlem durumu alındı. 51941 sonrası işlem sayısı ve durum sıfır, denetim sayısı sabit. Sırada yordam örnekleri var.

- 4 — 19 iş yordamı örneklerle sınandı, hesap okuma ayrı teknik yordamdır. LV01 HR01 OUT01 FIN01 kanıtları procedures.txt içinde. Sırada küçük veri, gösterim ve 12 sorgu var.

- 5 — 01-small iki kez çalıştırıldı. 4 öğrenci, 2100 TL bakiye ve başlangıç yatakları sorgulandı. Sırada büyük veri ve Q01–Q12 var.

- 5 — Demo iki kez kuruldu, 304 öğrenci, 138 boş yatak ve 122100 TL açık bakiye doğrulandı. Sırada 12 sorgu var.

- 5 — Q01–12 sonuçlarının tüm satırları küçük örnekle eşleşti. docs/evidence/queries.txt. Sırada .NET 10 API var.

- 6 — .NET 10 derlemesi uyarısız. Pkcs 10.0.15 ile NuGet denetimi uyarı vermedi. OpenAPI 30 yol, SQL Server 26 geçiş. EXECUTE AS sonrası 596 hatası nedeniyle bağlantı havuzu kapatıldı. Sırada test kanıtları var.

- 6 — Yeni test veritabanında 13/13 geçti. 12 rapor SQL sayıları ve toplamları, CSRF, rol, eski sürüm, giriş, transfer ve tekrar ödeme doğrulandı. Tarayıcı akışları ve erişilemeyen SQL deneyi 7–8 aşamalarında. Sırada React istemcisi var.

- 7 — Oda ayrıntı bağlantısı için 31. OpenAPI yolu eklendi. B204 bağlantısı ve 13 test doğrulandı. Sırada React kabuğu var.

- 7 — Üretim derlemesi, TypeScript ve lint geçti. Chrome ile dokuz ana sayfa 360 pikselde taşmadan açıldı, 1366 ve 360 gösterge ekranları incelendi. İlk yüklemede 401 ve favicon 404 giderildi. Sırada UI01–06 tarayıcı ve bileşen testleri var.

- 8 — 24 Vitest durumu geçti. Var olmayan yalıtılmış hedef ile 503 ve tanı kodu doğrulandı. Üç SQL okuması 30 kez ölçüldü. Sırada tarayıcı ve bağımsız SQL karşılaştırması var.

- 8 — UI03 iki ekran genişliğinde geçti. Escape odak dönüşü kaydırmıyor. UI02 üç dil ve dört genişlikte, UI04 üç rolde, UI05 azaltılmış hareketle doğrulandı. Sırada tarayıcı yazmalarının SQL kanıtı var.

- 8 — Chrome ile UI01/06, LV01, HR01, OUT01 geçti. Bağımsız browser.sql teyidi ve on ekran görüntüsü kaydedildi. Sırada rapor ekranları ve kesinti deneyi var.

- 8 — Küçük örneğin 12 raporu SQL, HTTP ve ekranda denetlendi. Tekrar kayıt reddi, 29 Şubat, profil düzenleme ve F123-03 yerleşimi ile Chrome gerçek %200 yakınlaştırma geçti. Sırada kesinti ve test yürütücüsü var.

- 8 — 1044 için bağlantı kesikken alanlar korundu. İkinci gönderimde bağlantı tekrar kesildi, Chrome devam eden yanıtı teslim etti. Aynı anahtarla yeniden çağrı aynı makbuzu döndürdü. Sırada birleşik doğrulama var.

- 8 — API01 için gerçek Kestrel ve denetimli saat kullanıldı. Release sınamasında 39:59 etkin oturum 200, 40:01 boşta 401, yenilenmiş oturum 200 verdi. Sırada birleşik tarayıcı ve katalog sonuçları var.

- 8 — UI06 dört kartın tüm sonuç sayfalarını doğruladı. 242 sakin, 138 boş yatak, 122.100 TL ve 21 bekleyen izin eşleşti. UI03 oda ve profilden dönüşte liste konumu korundu. İki Chrome testi geçti. Sırada çalıştırıcı ve bağımsız SQL teyidi var.

- 8 — b3edbfaffa16 koşumunda derleme, lint, 24 Vitest, 13 .NET, 1 küçük ve 15 geniş Chrome testi geçti. SQL 1044 için tek ek ödeme, 95001 için F123-03 doğruladı. Önceki tek dosya seçim hatası düzeltildi. İki kart testi ve süre sınaması ayrıca geçti ve yürütücüye eklendi. Sırada kapsam belgesi var.

- 8 — 17 kabul grubu, kanıtlar, sınırlar ve dizin gerekçeleri tests-tr.md içinde. On masaüstü ve mobil görüntü denetlendi. Güncel arama ile devir görüntüleri kaydedildi. Sırada 9. aşama kurulum, rapor, savunma ve paket doğrulaması var.

- 9 — Tek birleşik koşum 8aaa70b5d37d içinde 24 Vitest, 14 .NET ve 18 Chrome testi ile doğrudan SQL sınamaları geçti. Setup mevcut 304 öğrenciyi değiştirmeden hesapları hazırladı. Start 5273 üzerinde iki çağrıda aynı süreci ve 32 OpenAPI yolunu doğruladı. Sırada gösterim ve rapor var.

- 9 — Demo.sql ve DemoWrite.sql yalıtılmış hedefte çalıştırıldı. 1042, B204-01, tek makbuz 300 TL ve kalan 700 TL doğrulandı. Yanlış ad ve ikinci çalıştırma 51951 ile reddedildi. Sırada rapor, çalışma kılavuzu ve paket var.

- 9 — Altı dakikalık sunum, 20 soru ve Arapça çalışma kılavuzu hazırlandı. Salt okunur SQL örnekleri gösterim hedefinde sınandı. Chrome girişinde dört gösterge ve Q01 için 242 satır doğrulandı. Sırada PDF görsel incelemesi ve paket var.

- 9 — Dört yerel görsel ve iki çizim içeren düzenlenebilir HTML kaynağından dokuz A4 sayfası üretildi. Tarayıcıda taşma yok. PDF sayfalarının tamamı görüntülenerek kontrol edildi. Sırada arşiv, temiz kurulum ve son karşılaştırma var.

- 9 — İlk ZIP açıldı. 9 konu, 276 girdi, 148 kaynak ve dizin bağlantıları denetlendi. Temiz Kurulum Öğrenci 2bc7ed51 altında yeni YYS_V3_Test_Clean_2bc7ed51 veritabanı kuruldu. 5273 doluyken 5274 seçildi. Chrome giriş, dört gösterge, Q01, Git olmadan yeniden paketleme ve durdurma geçti. SSMS üç demo sekmesini açtı. Sırada npm tarafından bildirilen ESLint kullanım dışı uyarısının giderilmesi ve son kontrol var.

- 9 — ESLint 10.17.0 ve @eslint/js 10.0.1 sabitlendi. Çalışma zamanı bağımlılıkları değişmedi. 24 Vitest, TypeScript ve lint geçti. Son Teslim Öğrenci fe7f1485 yolunda son ZIP açıldı. npm ci paket betikleri kapalıyken Vite derledi. YYS_V3_Test_Clean_fe7f1485 üzerinde 26 geçiş, 3 hesap, 304 öğrenci, port seçimi, Chrome, Q01, lint ve durdurma doğrulandı. Yeniden paketlenen 275 dosya özeti eşleşti. Teslim ZIP SHA-256 849C24D79373A914752A9FC81A9EB64DB2EAFB0EB849F218600BB7A403B3E1D8. Veritabanı listesi yerelde .local/Veritabanlari.txt içinde. 15 FK etkin ve güvenilir. Uygulama, rapor ve dokuz bölüm doğrulandı. Sırada özel uzak dalları tekrar kontrol edip yalnız ileri alma var. Son eşitleme durumu Git üzerinden okunur. Üniversiteye gönderim yapılmaz.

- 10.0 — docs/audit-remediation-tr.md ve e2e/smoke.spec.ts eklendi. 00947fa temelinde 26 geçiş, anonim depo okuması, Chrome ile dört senaryo ve SQL makbuz mutabakatı doğrulandı. H01 ve M01 tekrarlandı. Sırada Workflow öğrenci bağlamı ve ters yönlü testler var.

- H01 — Workflow ve main kişi değişimini onaya bağlar, seçimleri ve eski istekleri temizler. Lint, TypeScript, Vite, context.spec.ts ve SM01 geçti. SQL ile izin, kayıt, devir ve ücretler eşleşti. Sırada M01 gezinme var.

- M01 — Workflow ve main gezinme engelini aynı kapatma işlemiyle yönetiyor. Lint, TypeScript ve Chrome 3/3 geçti. Sırada M07 geçiş planı var.

- M07 — 01–26 sırası ile özetleri migrations.txt ve MigrationPlan.ps1 koruyor. Migrate ve CheckMigration gerçek SQL üzerinde doğrulandı. Dolu başlangıç hedefinde Verify 17 tablo ve 15 FK gösterdi. Yeni dosya için MigrationPlan.ps1 -Register kullanılır. Sırada ilişkiler ve H02 var.

- 10.1 — docs/upgrade-design-tr.md ilişkileri, bağımlılıkları, yetki sınırını ve kabul deneylerini tanımlar. Model ve bağlantılar karşılaştırıldı. Sonraki geçiş 0027 ayrılış önizlemesi.

- H02 — 0027-checkout, CheckOut.cs ve DepartureReview eklendi. İlk testte eksik boş izin listesi [] olarak düzeltildi. procedures.sql, .NET 15/15 ve Chrome 4/4 geçti. Dolu yükseltmede 27 özet eşleşti. Sırada H03 PaymentIntent tablosu var.

- H03.a — 0028-payment-intent ile PaymentIntent tablosu oluşturuldu. model.json ve Verify.ps1 tüm tabloları karşılaştırıyor. Dolu testte 18 tablo, 89 alan, 18 PK ve mevcut 15 FK doğrulandı. Uygulama doğrudan okuyamıyor ve yazamıyor. Sırada 0029 ilişkiler, tekillik ve kurtarma yordamları var.

- H03.b — 0029-payment-recovery hesabın tek açık isteğini korur, sonucu anahtarla döndürür. catalog.sql, H03.sql ve procedures.sql geçti. Son işlem durumunu veri okumasından önce ölçerek yanlış pozitif düzeltildi. 17 FK, 44 dizin ve 24 yordam doğrulandı. Sırada HTTP sözleşmesi ve kayıp yanıt var.

- H03.c — PaymentIntents, Writes ve ApiError ile hazırlama, okuma, iptal ve makbuz onayı eklendi. PaymentIntentTests ve CheckOutTests dahil 17/17 geçti. İki oturumun aynı anahtarla eşzamanlı tahsilatı tek makbuz verdi. Sırada Chrome yanıt kaybı var.

- H03 — PaymentRecovery oturum sahibinin açık isteğini bulur. Chrome yanıt kaybı ve tekrar sınamaları, SM01 ve bağımsız payment-browser.sql geçti. 1044 için tek 12,75 TL makbuz ve 387,25 TL bakiye, 2221 için iki 250 TL makbuz ve sıfır bakiye. Sırada H04 var.

- H04 — freshness, main, shared, Directory, Operations ve Workflow aynı okuma döngüsüne bağlandı. SQL 2168 E119-02, 2190 F119-01, 2171 bakiye 962,50, 2201 bakiye 800, 2183 Reddedildi ile eşleşti. Lint, TypeScript, Vite ve Chrome 7/7 geçti. Sırada 0030 ve M02 var.

- M02 — 0030-edit-versions ile Block, Staff, Duty sürümleri Reads, Writes ve Workflow üzerinden doğrulanıyor. Dolu yükseltmede 30 özet eşleşti. SQL katalog ve sürüm denetimi, API 17/17, lint, TypeScript, Vite, Chrome SM01 ve üç düzenleme 4/4 geçti. Sırada M03 var.

- M03 — 0031-labels, Reads, location, Workflow, Operations ve Q01–Q03, Q05 yenilendi. Queries.ps1 ve REP01 ile 12 sorgu, SQL, API 17/17, Vitest 26/26, lint ve derleme geçti. Chrome oda ayrıntısı ilk iki koşuda 12 saniyeyi aştı. Yeni hedeflerde normal ayarla ve ayrı AUTO_CLOSE OFF denemesinde M03 ve SM01 geçti. Süre sınırı değişmedi. Dalgalanmanın nedeni kesinleşmedi, M10 ölçümünde izlenecek. Sırada M04 var.

- M04 — 0032-skip-identical izin, kayıt ve sürümü karşılaştırmadan önce doğrular. Testler de hesapla çalışır. İlk denemede işlem durumu alt sorgu içinde ölçüldü. Ölçümü okumadan önce ayırınca SQL, edit-versions, procedures, API 17/17, Chrome 4/4 geçti. Bildirim modülünden sonra tekrar sınanacak. Sırada 0033 izin durum geçmişi var.

- M05.a — 0033-leave-status-history ve model.json ile LeaveStatusHistory eklendi. İki yalıtılmış hedefte uygulandı. Dolu yükseltmede 19 tablo, 98 alan, 19 PK, 17 mevcut FK ve YysApp izinleri doğrulandı. Sırada 0034 ilişkiler, zaman kayıtları ve yeni örneğin takvimi var.

- M05.b — 0034-record-history ile iki FK, durum dizini, geçmiş tetikleyicileri ve Charge.IssuedAt eklendi. 19 tablo, 99 alan, 19 FK doğrulandı. Geçişte 2.572 iz aynı kaldı. Özgün veride 84 izin gözlemi ve 402 tarihsiz tahakkuk var. İki örnek veri betiği yeni kurguyu sabit takvimle kaydeder. TR01 ve procedures geçti. Sırada 0035, Q07 ve Q09 var.

- M05 — 0035-historical-queries, Q07, Q09 ve Operations geçmişin kanıtlanabilir bölümünü kullanır. CheckHistoricalUpgrade ile 26 geçişten yükseltmede 7 özgün iz değişmedi. SQL zaman sınırları, 12 sorgu, SM01, lint ve yapı geçti. Kestrel sorgu dosyalarının özetleri eşleşti. REP01 ve API 17/17 geçti. Sırada tarihli raporların kanıtı ve M06 var.

- M05.c — docs/history-tr.md ile zaman sınırları, ilk gözlem, belirsiz tarihler ve örnek takvim açıklandı. Beş bağlantı ve on iki sorgu çıktısının evidence/queries.txt ile karşılaştırması geçti. Sırada 0036 ve M06 var.

- M06 — 0036-report-day, Reads, ApiError ve Operations gün sınırını İstanbul saatine göre uyguluyor. URL bina ve tarih seçimini koruyor. SQL gece yarısı, API 18/18, Chrome ar-SA / Los Angeles iki tarih deneyi ve SM01 3/3, lint ve derleme geçti. Görünür takvim yerelleştirmesi A adımında yapılacak. M07 önceden doğrulandı. Sırada 0037 ve M08 var.

- M08.a — 0037-seed-version ile dbo.SeedVersion eklendi. catalog.sql yeni teknik tablonun anahtarını, kısıtını ve varsayılanını doğruladı. Dolu hedefte Legacy 0, bilinmeyen kurulum zamanı ve uygulama yetki sınırı doğrulandı. Sırada tek işlemde örnek veriyi yükleme ve yeniden kurulum deneyi var.

- M08 — Seed.ps1, Site, Setup ve Db ile yükleme sürümle korunur. CheckMigration 37 geçiş ve beş ret geçti. Çalışan Release dosyası kilitli olduğundan aynı kaynakların ayrı kopyasında CheckSeed ve iki gerçek Setup çalıştırıldı. Mevcut süreç durdurulmadı. Sırada M09 katalog doğrulaması var.

- M09 — Catalog, VerifyCatalog ve Verify -Relations gerçek nesneleri denetler. ExportCatalog ile yeni hedefte 385 satır türetildi. Dolu yükseltme, beş olumsuz deney ve geri alma geçti. Yeni geçişlerde referansı temiz hedeften yeniden üret ve farkı incele. Sırada M15 kanıtları var.

- M15 — M15.sql dolu test kopyasında altı reddi ayrı ayrı doğruladı. Açık işlem kalmadı. Test.ps1 içinde DB02 sonrasında çalışır. Sırada rapor HTML ve PDF, savunma ve sınama kanıtlarının düzeltilmesi var.

- R0 — cf0d31a uzak dal ile eşleşti. İnceleme hedefinde 37 geçiş ve 385 katalog satırı doğrulandı. audit-remediation-tr.md R0–R11 eşlemesi eklendi. Sırada L07 grup keşfi ve yöntem sözleşmesi, ardından M15 belgeleri var.

- L07 — R1 — Test.ps1, Contracts, CheckContracts, Collection ve openapi.txt ile yöntem ve grup denetimi eklendi. Canlı sözleşme geçti. reports 1, browser 19, regression 21 test toplandı. Toplama tam koşum değildir. Sırada M15 belgeleri var.

- M15 — R1 — M15 hata kaynakları rapor ve savunmada düzeltildi. PDF 3 ve 5 görsel kontrolü geçti. R10 tüm rapor güncellemesi açık. Sırada gösterim ön denetimi ve M10 ölçümü var.

- M10 — Özet ekranında /data ve /beds isteği sıfır. Liste ve işlem kapsamları ile sunucu sayfalaması açık.

- M10 — Measure-Startup.ps1 ile aynı test verisinde beş tur ve ikinci doğrulama tamamlandı. Ölçüm yalnız yerel test sunucusunu kabul eder.

- M10 — docs/startup-tr.md içinde başlangıç karşılaştırması ve tekrar koşulları kaydedildi.

- M10 — POST /api/operations/{list}/search eklendi. SQL sıralama ve filtreleri izin listelidir. Türkçe Id eşlemesi düzeltildi. API derlemesi ve Chrome karşılaştırması geçti.

- M10 — React artık /data ve filtresiz /beds çağırmıyor. Yatak seçimi yalnız işlem açıldığında durum ve adres alıyor. Release 5273 hazır. Eski API erişimleri rol geçişinde sınırlandırılacak.

- AUTH — 0038 AccountAssignmentHistory ayrı oluşturuldu. Hesap sürümü binary(8) olarak saklanır. YysApp doğrudan okuyamaz. Dolu sınama hedefi ve temiz referans doğrulandı.

- AUTH — 0039 yalnız sınama hedeflerinde doğrulandı. Son müdür, tek öğrenci bağı, çift kimlik reddi ve geçmiş doğrulandı. Yeni kurulum için eski rol üretimi değiştirilecek.

- AUTH — 0040 etkin kimlik, oturum, yazma yetkisi ve hesap yönetimi yordamları. Yeniden oluşturma ve dolu hedef doğrulandı. İstemci ve API bağlantısı sırada.

- AUTH — YYS_V3_Test_Auth_f51c temiz kurulumu ve 6/6 test geçti. API veritabanı ve sürüm bağıyla oturumu yeniler. Genel yönetim uçları yalnız Yönetici rolüne açık. Portal kapsamları sırada.

- AUTH — 0041 bina ve öğrenci sorguları yalnız ActiveSession üzerinden hedef seçer. YYS_V3_Test_Auth_f51c üzerinde müdür ve öğrenci erişim sınırları doğrulandı.

- Portallar — Binam kapsamlı arama, öğrenci konaklama, bakiye, son izin ve ücret özeti eklendi. Doğrudan yönetim bağlantısı doğru ana sayfaya dönüyor. Ayrıntılı servis işlemleri henüz tamamlanmadı.

- AUTH — 0042 dizin ve hesap yönetimi 463 katalog satırı ve 5/5 test ile doğrulandı. 0041 Release gösterimi yeni YYS_V3_Demo_Portals_f51c hedefiyle 5273 üzerinde doğrulandı. Önceki veritabanları korunuyor.

- AUTH — Kullanıcılar sayfası kişi seçimi, güvenli başlangıç erişimi, rol, bina, bağımsız karar izinleri, askıya alma ve etkinleştirme içerir. Yalıtılmış Chrome sınamaları geçti.

- H02 — 0043 DepartureRequest, yerleştirme başına tek talep ve üç dış anahtar. Yeni referans ve dolu yalıtılmış örnek doğrulandı.

- H02 — Bina müdürü için süreli önizleme ve onay, yurt müdürü inceleme kuyruğu ile yerleştirme değiştiğinde talep kapatma eklendi. YYS_V3_Test_Dept_473a üzerinde 5/5 test geçti.

- H02 — Binam kaydı sonlandır ve Yerleştirmeler inceleme kuyruğu eklendi. Chrome ve API senaryolarında paylaşılan 1042/1043 yerine bağımsız kurgu yerleştirmeler kullanıldı. İki sınama geçti.

- H03 — 0045 öğrenci deneme ödemesi ve makbuz kaynağı eklendi. 496 katalog kaydı, PAY1 ve iki personel kesinti testi YYS_V3_Test_Pay_392e üzerinde geçti.

- H03 — Öğrenci ücretleri ve ödeme kurtarma ekranı eklendi. Yenilemede yeni ödeme göndermeden mevcut makbuz bulunuyor. Yönetim ödeme listesinde Demo ayrımı gösteriliyor.

- 0046 — Yerel yatak işlemleri için oda, bina, güncel sürüm ve boşluk denetimi doğrulandı. Kalıcı kaldırma gerekçesi ve sorumlu hesap saklanıyor.

- Binam — Odalar, yatak ekleme ve gerekçeli kaldırma eklendi. Kaldırılmış yatağın düzenlenmesi kapatıldı. 4/4 sınama geçti.

- M11 — Tutar, tarih, ücret türü ve açıklama öğrenci aramasından çıkarıldı. 4/4 test geçti.

- M12 — Erişilebilir sekmeler ve etkin panel ilişkileri eklendi. Web derleme ve lint geçti.

- H04 — YYS_V3_Test_Auth_f51c iki Chrome bağlamında bina devri doğrulandı. İlk bina sınama sonunda geri atandı.

- Rol geçişi — 0046 üzerinde RoleApi_411c 18/18 API testi, ayrı H03.sql üç makbuz ve sıfır bakiye doğrulandı. Eski rollerin yerine yetkili ve kısıtlı hesaplar kullanıldı.

- Rol geçişi — RoleWeb_cda5 üzerinde 10/10 Chrome testi geçti. 0046 Release sürümü 5273 üzerinde YYS_V3_Demo_Portals_f51c ile üç ana sayfada doğrulandı.

- 0047 — Öğrenci ve bina müdürü izin akışı güncel oturumla kilit altında doğrulandı. Başka öğrencinin taslağına erişim ve yetkisiz karar reddedildi.

- İzinler — öğrenci talebi ve bina karar arayüzü eklendi. YYS_V3_Test_Auth_f51c üzerinde Chrome ve API 4/4 geçti.

- L02 — ESLint, üretim derlemesi ve yalıtılmış Chrome testi geçti. Kapalı menü arama odağını almıyor. Sırada öğrenci seçimi var.

- L05 — Derleme ve ESLint geçti. İlk Escape seçenekleri kapatır, ikincisi pencereden çıkar. L02 testi bu iki odağı da denetler. Sırada kapsamlı bildirimler var.

- 0048 — Notification tablosu ve okuma zamanı denetimi eklendi. Verify -Relations geçti (22 tablo, 32 ilişki). Sonraki adım işlem içi üretim ve alıcı denetimi.

- 0049 — Alıcı, kişi, bina ve izin yetkisiyle filtrelenen bildirimler. Yalıtılmış portal-leaves testi, diğer öğrenci reddi ve tekrarlı okuma geçti. API 18/18. Sırada H02 ve M04 kanıtları var.

- H02 — Yeni test veritabanında API 18/18. M04 sonrasında da bildirim sayısı sabit, yedi gerçek güncelleme ile iki hesap olayı ayrı doğrulandı. Sırada bildirim ekranı var.

- Bildirimler — Üç rol için sayfalı gelen kutusu istek üzerine yükleniyor. Chrome 8/8, ESLint ve derleme geçti. Sonraki adım yerel Release ve menü doğrulaması.

- L01 — Yönetim yan menüsü, grup ve sayfa açıklamaları, dar görünüm ve harita eklendi. ESLint, üretim derlemesi ve Chrome 8/8 geçti. Bina ve öğrenci menüleri ile bağlamsal eylemler ayrıca geliştirilecek.

- L03 — Altı genişlikte DOM alanı ve kesişim kontrolü, üretim derlemesi ve ESLint geçti. Sonraki adım alan karşıtlığı.

- L04 — Öğrenci arama alanında hesaplanan renkler ölçüldü. Üretim derlemesi, ESLint ve Chrome 2/2 geçti. Sırada rol menüleri var.

- Rol menüleri — Öğrenci konaklama, izin ve ücret sayfaları, bina odaları ve yetkiye bağlı izin kararları ayrı adreslere taşındı. Altı Chrome senaryosu ve giriş bekleyicisi düzeltildikten sonra H04 geçti. Sırada bildirim bağlantıları ve sayaç var.

- 0050 — Okunmamış bildirim sayısı aynı oturum sorgusuyla alınır. İzin, ayrılış ve konaklama bağlantıları rol kapsamındaki sayfalara açılır. Katalog ve altı hedefli senaryo geçti. Sırada yerel Release ve bina kabul işlemleri var.

- 0051 — Admission tablosu, tek açık kabul ve tek konaklama bağı eklendi. Verify -Relations geçti. 0050 Release üç rol ile Chrome üzerinde açıldı. Sırada kilit altında aday ve yatak doğrulaması var.

- 0052 — Yeni öğrenci ve aday ataması tek işlemde. Müdürün kabulü konaklama ve yatak kaydıyla aynı işlemde kapanıyor. İki bağımsız oturumdan yalnız biri başarılı oldu. Sırada yönetim ve bina kabul ekranları var.

- Bina kabul ekranı — Öğrenci formundaki isteğe bağlı bina seçimi, profilden yeniden yönlendirme ve bina müdürünün Kayıt ekle sayfası bağlandı. Chrome admission-ui özel test yatağıyla geçti. Sırada yerel Release ve oda değişikliği talepleri var.

- 0053 — MoveRequest tablosu ve filtreli tekillik dizinleri oluşturuldu. Katalog ve ilişki kontrolü geçti. Sırada yetkili liste ve atomik karar var.

- 0054–56 — Taşıma talebi, yetki süzgeci, tek işlemde karar ve yerleştirme, bildirim ve iki ayrılış önizlemesi. Boş JSON sonucu ilk sınamada yanlış bekleyen talep gösterdi. 0056 ileri geçişi ile düzeltildi. moves ve local-departure 2/2. Sırada ekranlar ve hata enjeksiyonu var.

- Taşıma ekranları — Öğrenci için isimsiz boş yatak arama, kendi geçmişi ve geri çekme. Yönetim ve yetkili bina kararları ayrı menülerde. Chrome 390 pikselde öğrenci → yönetim → öğrenci senaryosunu geçti. Sırada TX1 geri alma testi var.

- TX1 — Kontrollü hata sonrası yerleşim, talep sürümü, işlem izi ve bildirim sayısı değişmedi. Yeni yalıtılmış örnekte üç SQL testi geçti. Test.ps1 kapsamına eklendi. Tam koşum henüz yapılmadı. Sırada özel başvurular var.

- 0057 — ServiceTicket tablosu, 25 tablo, 44 ilişki ve 637 katalog girdisi doğrulandı. Sırada başvuru yanıt geçmişi var.

- 0058 — TicketReply ile 26 tablo, 46 ilişki ve 651 katalog girdisi doğrulandı. Sırada yetkili listeleme ve yanıt var.

- 0059 — Başvuru ve yanıt işlemleri yetki ve sürüm denetimiyle kaydediliyor. Bildirim gövdesine konu ve açıklama yazılmıyor. Dört ayrı oturumda gizlilik ve işlem akışı geçti. Sırada Chrome sınaması var.

- Özel başvuru ekranları — Bina müdürü kategorisiyle yalnız yurt müdürüne gönderim, referans numarası ve dört aşamalı geçmiş Chrome üzerinden doğrulandı. Sırada demo internet erişimi var.

- 0060 — InternetAccess ile 27 tablo, 48 ilişki ve 672 katalog girdisi doğrulandı. Sırada erişim geçmişi var.

- 0061 — InternetEvent ile 28 tablo, 50 ilişki ve 686 katalog girdisi doğrulandı. Sırada konaklama ile eşzamanlı erişim sona erdirme var.

- 0062 — İnternet başvurusu ve durum geçişleri, bildirim, ayrılışta aynı işlemde süre sonu ve önizleme doğrulaması eklendi. internet ve local-departure 2/2 geçti. Gerçek ağ bağlantısı yok. Sırada ekranlar var.

- Demo erişimi — Öğrenci onayı, yönetim kararı ve arıza formu eklendi. Tür alanının erişilebilir adıyla düzeltildikten sonra Chrome testi yeni yalıtılmış veritabanında geçti. Ağ işlemi yapılmadı. Sırada program kayıtları var.

- 0063 — Program tablosu ile 29 tablo, 51 ilişki ve 718 katalog girdisi doğrulandı. Sırada program hedef kitlesi var.

- 0064 — ProgramAudience ile 30 tablo, 53 ilişki ve 727 katalog girdisi doğrulandı. 0063 Release üç rol ve mobil hizmet sayfalarında açıldı. Sırada görsel tablosu var.

- 0065 — ProgramPoster ve 512 KiB sınırı eklendi. Verify ilk çalışmada varbinary uzunluğunu atladı. Denetleyici düzeltilince 31 tablo ve 54 ilişki doğrulandı. Sırada katılım kayıtları var.

- 0066 — ProgramApplication ile 32 tablo, 58 ilişki ve 758 katalog girdisi doğrulandı. Sırada program işlemleri ve son kontenjan yarışı var.

- 0067 — Program yayınlama, hedef kitle, PNG, başvuru ve karar uçları eklendi. EVT1 eşzamanlı karar, izin dışı afiş, mükerrer başvuru, süre, geri çekme ve iptal senaryoları geçti. Sırada yönetim ve öğrenci ekranları var.

- Programlar — Afişli taslak önizleme, hedef kitle, etkinlik araması, kişisel başvurular ve yönetim kararları eklendi. Mobil → yönetim → bildirim bağlantısı Chrome sınaması geçti. Sırada örnek program verisi var.

- Program örnekleri — Testte iki uygulama sonunda dört kayıt kaldı. Lint ve derleme geçti. 5273 numaralı bağlantı noktasında ayrı gösterim kurulumu 0067 sürümüne yükseltildi. Chrome üç rolü, dört durumu ve Türkçe aramayı doğruladı. Sırada bina yönetimi var.

- 0068 — Hesap dizini bina müdürlerini sunucuda süzüyor. Katalog ve 58 ilişki doğrulandı. Yalıtılmış API sınamasında aynı binada iki müdür, eski oturumun reddi ve önceki binadan çıkış doğrulandı. Sırada Binalar sayfası var.

- Binalar — Lint, derleme ve Chrome sınaması geçti. Bina ve oda bağlamı, düzenleme, yatak kaydı, doluluk ve müdür seçimi doğrulandı. Sırada geçmişi koruyan bina görevleri var.

- 0069 — Bina ve görev geçmişi, gerekçeli iptal ve sürümlü değiştirme eklendi. 784 katalog satırı, 61 ilişki ve vardiya sınaması geçti. Yordam sınamasında iki hesap olayı ayrıca sayıldı ve boş kurulumda OUT01 geçti. Sırada API ve personel ekranı var.

- Vardiya API — Bina ve iptal filtreleri eklendi. Türkçe SQL parametre adı düzeltildi. Derleme, işlem listesi ve eşzamanlı güncelleme ile iptal testi geçti. Sırada bina üzerinden atama ekranı var.

- Bina görevleri — Yalıtılmış Chrome sınamasında hesapsız personel, Temizlik Görevlisi, düzenleme, iptal ve iki gerekçe doğrulandı. 5273 üzerinde 0069 Release kuruldu. Binalar, çizelge ve üç portal açıldı. Sırada Türkçe takvim ve saat alanları var.

- UI04 — Eski rol beklentileri ve başlık sınamasının yönlendirme bağlamı güncellendi. Ortak bileşenlerin 24 testi geçti.

- Takvim — Yerel gün ve saat dizgileri korunuyor, zaman dilimli anlar İstanbul'a çevriliyor. Hafta başlangıcı, artık yıl ve üç rakam kümesi doğrulandı. 28 hedefli sınama geçti. Sırada etkileşimli seçici var.

- 0070 — H04 sırasında tr_MoveNotice için RESOURCE_SEMAPHORE gözlendi. Boş kümede çıkış ve doğrudan oda bağlantısı eklendi. İki yalıtılmış veritabanında katalog eşleşti. Zaman aşımı değiştirilmeden çevrimdışı taslak ve taşıma kararı geçti.

- Türkçe tarih alanları — Rapor, izin, ücret, vardiya ve program seçimleri ortak takvime geçti. Mobil ar-SA, Los Angeles, dokunma, iç pencere, odak dönüşü ve klavye geçti. H01 izin ve ücret, H04 çevrimdışı, M06 gece yarısı, personel, program ve öğrenci izni geçti.

- L06 — Sürümlü paketin bağlantı ve özet denetimleri geçti. Bu ara paket son teslim değildir. 5273 üzerinde 0070 ve Türkçe takvim açıldı. Sırada M14 kayıt ve oturum kapsamı var.

- M14 — Chrome üzerinde oda kodu güncelleme, yatak düzenleme ve bakıma alma ile boş sayısının sıfıra düşmesi doğrulandı. Bina, personel ve görev iki oturumlu kayıt sınamalarıyla birlikte 4/4 geçti. Sırada oturum kaybı ve makbuz var.

- M14 ve H03 — Oturum çerezi tarayıcıdan kaldırıldığında gerçek 401 alındı. Yeniden girişte tek makbuz bulundu. İkinci hesap makbuzu göremedi. 1044 bakiyesi 400 TL'den 387,25 TL'ye indi. Sırada iptal ve ret sınamaları var.

- M14 — İptal ekranı sayısal makbuz tutarını metin gibi işliyordu. Giriş metni ile makbuz ayrıldı. Gerçek ters kayıt, makbuzun korunması, bakiyenin geri gelmesi, izin reddi ve iptali Chrome ile doğrulandı. Sırada M13 tür ayrımı var.

- M13 — Directory içinde genel Row kaldırıldı. Oda ayrıntısı ve öğrenci geçmişi türlendirildi. İlk test ortamında oda yükleme zaman aşımı görüldü. İkinci yalıtılmış ortamda aynı derlemeyle iki senaryo geçti. Sırada form bağlamı ve yatak seçimi var.

- M13 — Workflow, yatak seçenekleri ve öğrenci bağlamı açık türlere geçti. BedChooser ayrıldı. Üç Chrome akışı, katı derleme ve lint geçti. Sırada işlem listeleri ve genel arama var.

- M13 — İşlem türleri ayrı modüle taşındı. M11 örnek açıklaması tam metinle seçildi, UI04 bina kısayolunu kapsıyor. Yedi hedefli Chrome sınaması geçti. Sırada profil kısayolu ve kişisel hesap var.

- 0071 — Parola değişikliği oturum kimliğine bağlandı. İşlem kilidinde sürüm doğrulandı. Yeni test hesabında eşzamanlı iki istekten biri kaydedildi, iki oturum kapandı, yönetici oturumu korundu. Derleme hatasız. Sırada kişisel ayarlar ekranı var.

- Kısayol — Öğrenci profilindeki Yeni bina boş açılıyor. Oda değiştir seçili öğrenciyi koruyor. UI04, lint ve derleme geçti.

- Hesabım — Üç rolün kişisel ayarları eklendi. 360 piksel öğrenci ekranında uyuşmazlık, parola değişimi, yeniden giriş ve boş parola alanları doğrulandı. Sırada bütünleşik sınama var.

- M14 — İstek ve kalıcılık kanıtları docs/write-coverage-tr.md içinde. Süre aşımı eşdeğeri olarak çerez kaybı ve gerçek 401 sınandı. Bütünleşik kabul bekliyor.

- Bütünleşik 50b4e16bf28e koşumunda eski üç hesap beklentisi saptandı. Her iki profilde bir yönetici, iki müdür ve iki öğrenci doğrulandı. CheckSeed -OnlyData geçti.

- Test.ps1 -Stage historical, sql, reports, api, browser veya regression önceden derlenmiş çıktıları yeni sınama hedeflerinde kullanır. Varsayılan all tüm derlemeleri ve kontrolleri korur. M05 ve REP01 geçti.

- SQL a213887f2b97 geçti. Yalıtılmış hedefte son müdür korundu. M15 vardiya testi 51015 yerine beklenen 51007 çakışmasına ulaştı. API 13797c1470d3 koşumunda 18/18 geçti.

- Kaydet ve yeni ekle, aynı oda numarası reddi, alanların korunması, odak ve kayıt kalıcılığı Chrome buildings.spec.ts ile doğrulandı. Lint ve üretim derlemesi geçti.

- Tarayıcı 017deca46979 koşumunda 18/20 geçti. Sabit 26 adım ve kaydırma dışındaki alan ölçümü düzeltildi. UI05 ve hedef testi 2/2, aynı veritabanında browser ve payment-browser SQL doğrulamaları geçti.

- Bina ve oda seçimi, boş yatakla uygun öğrenci seçimi, bakımda atama yasağı ve tekrar ekleme sonrası odak Chrome'da art arda 2/2 geçti. Lint ve üretim derlemesi geçti.

- Girişte boş, oturumda negatif olmayan tam sayı biçimindeki bildirim sayacı ve diğer tüm kimlik alanları doğrulandı. Yönetici, iki bina müdürü ve öğrenci sınırları authority.spec.ts 4/4 geçti.

- Yönetim menüsü seçilen binanın odalarını sayfalar, seçili odanın yatak durumlarını yükler ve ayrıntıya bağlar. Chrome menü, yatak eşleşmesi, klavye ve hedefler 4/4 geçti.

- 0072 geçişi altı ana kayıt yordamını güncel yönetici oturumuna bağladı. Eski oturum etkinleştirmeden sonra da 51015 aldı. Katalog 786 satır, M02, M04 ve procedures geçti.

- 0073 sonrası yeniden etkinleştirme eski oturumu ve yeni oturumdan sunulan eski önizlemeyi sırasıyla 51015 ve 51003 ile reddetti. Katalog, geçmiş sorguları ve yordam sınaması geçti.

- M11 araması 10,50 TL ek ödeme bulunan 080c46e37f43 hedefinde sınandı. Kuruş toplamı, filtre öncesi ve sonrası satır, iptal ve öğrenci kapsamı 2/2 geçti.

- 080c46e37f43 ilk regresyon koşumu 59/66. Dört oturum sınaması, iki arama ve bina sürüm çakışması ayrı doğrulamalarda geçti. TX1 geri alma geçti. Birleşik son kabul bekliyor.

- UI2 üç oturumda menü bağlantıları, sayfa genişliği, etkin hedef, mobil klavye odağı ve konsol denetimi 3/3 geçti. 5273 Release 0073 üzerinde üç portal Chrome ile açıldı. Sekiz eski yordamı yalnız yönetime sınırlayan öneri otomatik denetimde reddedildi, uygulanmadı. Yerel görev ve öğrenci yolları ayrıca doğrulanıyor.

- ADM1 Chrome ile bina, oda, üç personel, görev ve iki müdür oluşturuldu. İki ayrı müdür oturumu yatak ekledi ve finans erişimi reddedildi. SQL iki yönetici, iki boş yatak ve hesabı olmayan bir görevli doğruladı.

- Model, sözlük, Mermaid ve etkileşimli SVG 32 tablo, 223 alan ve 61 FK içeriyor. SQL Verify -Relations geçti. Chrome 61 hedefi ve metin sınırlarını doğruladı.

- README ve iş kuralları güncel beş örnek hesabı, 73 geçişi, yetki sınırlarını ve normalleştirme kararlarını açıklıyor. 74 belge bağlantısı doğrulandı.

- d9aca9e5066a tarayıcı aşaması 19/21. Dönüş ana içerikte seçildi, ölçüm öncesi yükleme ve yazı tipleri beklendi. UI03 iki tekrarda 6/6 geçti. Aynı hedefte browser ve payment-browser SQL kontrolleri geçti.

- Okuma ve yazma sözleşmeleri, rol eylemleri ve genişletme matrisi güncellendi. Yönetim grubu Program.cs ve 39 yazma yolu eşlemesiyle karşılaştırıldı. 77 yerel bağlantı geçti.

- 0073 yys kataloğunda 54 yordam, 26 tetikleyici, 4 görünüm, 7 işlev ve 44 CHECK doğrulandı. Yordam ve tetikleyici notları genişletildi.

- Report.cjs ile 10 sayfa, 7 görsel ve sıfır taşma doğrulandı. PDF sayfaları Poppler ile incelendi. Yeni ekran kanıtları ayrı dosyalarda tutuldu.

- Türkçe gösterim ve savunma ile Arapça çalışma notları hesap, konaklama, görev ve ödeme adımlarına göre güncellendi. 82 yerel bağlantı doğrulandı.

- 06117c80d5c8 regresyon 70/70 ve SQL TX1 geçti. Ayrı AUTH3 testinde iki müdürün yetki öncesi oturumu reddedildi. Aynı sürüme iki karar 200 ve 409 üretti. SQL tek nihai durum, öğrenci tek karar bildirimi gösterdi.

- 0074 salt okunur inceleme yordamı eklendi. SQL kataloğu 788 satır ve 55 yordam. YysApp altında öğrenci reddedildi, 22 bekleyen izin kaynakla eşleşti ve geçmiş sayfası 12 kayıt döndürdü.

- GET /api/review-queue yalnız yönetim grubunda. Kimliksiz 401, öğrenci ve bina müdürü 403, yönetim toplamı ve geçmişi, hatalı filtre 400 doğrulandı. Derleme uyarısız, sözleşme 76 işlem.

- 360 px ve Los Angeles saatinde ar-SA, ar-YE, tr-TR, en-US için geçersiz tarih, karma rakam, artık gün, ay değişimi, yeniden açma ve ters vardiya kontrolü geçti. Vardiya düzenleme ve iptal de geçti.

- İnceleme sırası ve hesaplar ayrı yüklenir. Ana paket 494,43 kB. Mobil süzme, ikinci sayfa, profil, geri dönüş, geçmiş ve üç portal yerleşimi 4/4 geçti.

- 0074 rapora işlendi. 55 yordam, 74 geçiş, 10 sayfa ve 82 yerel bağlantı kontrol edildi. Değişen PDF sayfalarında taşma yok.

- R1–R11 kanıt dizini yenilendi. 85 yerel bağlantı, git diff --check ve gösterim veritabanındaki 74 geçiş özeti doğrulandı. 38552 süreciyle Release üzerinde üç rol, inceleme sırası, personel, takvim ve programlar Chrome ile açıldı.

- 8a1ca5d3cf3d tam koşum geçti. Vitest 30, .NET 18, Reports 1, Browser 21, Regression 76. TX1 yerleştirme, talep, işlem izi ve bildirim sayısını korudu. 10 ekran görüntüsü incelendi, 87 belge bağlantısı doğrulandı.

- R11 — 16382ee kaynağından YYS-V3-Inceleme-20261223-125301-592bde75.zip üretildi. SHA256 C13684A4AF26FE3374B1172A2E8EB57692AF48EBAABF68ED3C175CB76694690F. Önceki YYS-V3-Teslim.zip özeti 849C24D79373A914752A9FC81A9EB64DB2EAFB0EB849F218600BB7A403B3E1D8 değişmedi. Dokuz konu, 626 dosya, 357 kaynak, 74 geçiş ve 87/137/87 bağlantı doğrulandı. Çıkarılan Uygulama dizininde Setup -SamplePrograms ile YYS_V3_Test_Zip_592bde75 kuruldu. 5473 Release üç rol, dört program durumu, inceleme, takvim ve hesap ekranları açıldı. Mobil sıra, ADM1, PAY1 ve kayıp ödeme yanıtı 4/4 geçti. Yalnız paket sunucusu durduruldu. 5273 Release 38552 sürecinde hazır, sunulan JS ve CSS özetleri yerel derleme ile eşleşti.

- Bağımsız QA başlangıcı 0accfdc. docs/qa-tr.md 22 tekil kimlik içeriyor. Yalıtılmış QA hedefinde BUG-19 için usp_Charge 51004 verdi. Geçiş öncesi COPY_ONLY ve RESTORE VERIFYONLY geçti. Dış senaryolar çalıştırılmadı.

- BUG-19 — 0075. SQL 99ff71de2a15 ve Chrome context BUG-19 1/1, TypeScript geçti. İlk denemelerde saat bileşeni ve yenileme öncesi yanıt okuma düzeltildi. İleri ay, vade sınırı, mükerrer istek 409, tek borç ve erken ayrılış doğrulandı. Sırada BUG-17 ve BUG-18 ayarları var.

- 0076 ResidencePolicy. Katalog 803, 33 tablo, 228 alan, 61 FK. Sıfır ücret ve sıfır gün reddedildi. Uygulama doğrudan okuyamaz veya yazamaz. Yalıtılmış tekrar BUG-17 sıfır tahakkuk, BUG-02 ve BUG-18 aynı 90 günlük aralıkta iki taslak. Sırada işlem içi tahakkuk var.

- 0077 — BUG-17 için eaa915297ab6 SQL ve yarış sınamaları geçti. Tahakkuk reddinde açık işlem kontrolü veri sorgusundan ayrıldı. Kabul, yerleşim ve iz geri alındı, 806 katalog satırı eşleşti. admission.spec.ts 1/1 iki eşzamanlı müdür isteğinde tek kabul ve tek ücret doğruladı. Tarife düzenleme ekranı henüz açık.

- BUG-17 — 0078 katalog 810. Chrome policy.spec.ts 1/1, 1.375,25 TL ve 11 gün, tekrar 409, salt müdür erişimi, yenileme, eski sürüm ve özdeş kayıt doğrulandı. .NET, OpenAPI 78, TypeScript ve ESLint geçti. Sırada izin kuralı var.

- 0079. fb97d05c556e SQL, H01 ve leave-policy geçti. Önceki iki çakışan taslaktan birinin gönderimi 51028 verdi. Hatalı alandan takvime geçiş ve odak dönüşü düzeltildi. Son Chrome 5/5, TypeScript, ESLint, 79 HTTP işlemi ve 815 katalog kaydı doğrulandı. Sırada geri çekme onayı ve ret gerekçesi var.

- BUG-22 — Chrome 1/1, TypeScript ve ESLint geçti. Vazgeçme sonrası bekleyen kayıt, onay sonrası iptal, üç adım ve bildirim doğrulandı.

- BUG-06 — 0080, 229 alan ve 817 katalog kaydı doğrulandı. .NET, TypeScript, ESLint, karar ve odak sınamaları, iki müdür yarışı ve öğrenci ekranı geçti. Önceki retler için yapay açıklama eklenmedi.

- 0081 ile BUG-07. Chrome mobil inceleme, izin listesi, geçmiş ve sayfa dönüşü 1/1 geçti. 817 katalog kaydı, .NET, TypeScript ve ESLint doğrulandı. Sırada BUG-20 bina kapsamı var.

- BUG-20 kısmi — 0082 müdürün kendi binasında yatak yazması SQL 51015 ve HTTP 403 ile reddedildi. .NET, TypeScript, ESLint, 817 katalog satırı ve Chrome/API 5/5 geçti. Kabul ve taşıma ayrı yetkilerdir. Sırada doğrudan rol ile karar yetkileri var.

- BUG-20 düzeltme noktası. a1a5de3 ve 82 geçiş eşleşti, önceki taslak uygulanmamıştı. İzin ve taşıma için mevcut verme ve geri alma modeli korunur. 0083 BlockDelegation yeni hakları varsayılan olarak vermez. COPY_ONLY, VERIFYONLY, temiz kurulum ve yükseltme ile 34 tablo, 235 alan, 63 FK, 834 katalog kaydı ve doğrudan erişim yasağı doğrulandı.

- 0084. İzin ve taşıma kararları eski Yetki ekranında kaldı. Bina erişimi altı ek yetkiyi tek tek yönetir. Sürüm yenileme, 401, 403, 409, askıya alma, eski delegasyon ve atama sınamaları 3/3 geçti. 850 katalog satırı, 82 HTTP işlemi, .NET, TypeScript ve ESLint doğrulandı. Haklar işlevlere bağlandıkça ayrıca sınanacak.

- 0085–86. Kendi binasında yetki öncesi ve geri alma sonrası 403, eski oturuma 401, yabancı geçiş 403. Mali işlemlerde yazma yasağı, önceki binaya ait borcun gizlenmesi, geçiş zamanı ve iki yön Chrome 1/1 geçti. 854 katalog satırı, 84 HTTP işlemi, .NET, TypeScript ve ESLint doğrulandı.

- BUG-20 · 0087. Mevcut taşıma yetkisi ile bina içi yatak değişimi ve yeniden yükleme, farklı bina kaynak/hedef reddi, yetki öncesi/sonrası 403, eski oturum 401 Chrome 1/1 geçti. 858 katalog satırı ve 86 HTTP işlemi doğrulandı. Personel, internet ve başvuru sürüyor.

- BUG-20 · 0088. Personel yetkisinin verilmesi ve kaldırılması, bina dışı personel ve iptal reddi, vardiya oluşturma/düzeltme/iptal ve çakışma, yönetici eşzamanlılık kontrolü Chrome 2/2 geçti. 862 katalog satırı, 88 HTTP işlemi, derleme ve arayüz kontrolleri geçti. Başvuru ve internet sürüyor.

- BUG-20 · 0089. Varsayılan ve geçmiş başvurular özel kalır. Öğrenci yalnız yeni başvurusunu paylaşabilir. Bina müdürü hakkındaki şikâyetin paylaşımı yasak. Atanan bina, yetki kaldırma, gizlilik, öğrenci ve müdür yanıtları Chrome 3/3 geçti. Katalog 869, FK 64, HTTP 90. İnternet sürüyor.

- BUG-20 tamamlandı. 0090 ile yerel internet yetkisi, bina dışı ret, sürüm çakışması, askı ve iptal, öğrenci ve yönetim akışı Chrome 3/3 geçti. 873 katalog satırı ve 92 HTTP işlemi. 9 bulgu doğrulandı, 13 açık. Sıradaki BUG-01. Harici TestSprite çalıştırılmadı.

- BUG-01 · duplicate-close.spec.ts Chrome 1/1 geçti. Oda ve yatak için 409 sonrasında Vazgeç, Kapat ve Escape ile çıkıldı. Yeni kayıtlar yenileme sonrası okundu. TypeScript ve ESLint geçti. 12 açık.

- BUG-03 · BUG-03 ve BUG-21 için receipts.spec.ts 3/3 geçti. Öğrenci ve yönetici makbuzları, yalnız makbuzu içeren baskı görünümü, Chrome PDF üretimi ve İstanbul zamanı doğrulandı. TypeScript ve ESLint geçti.

- BUG-11 · report-export.spec.ts 2/2 geçti. On iki sorguda satır sayısı, CSV başlıkları, Türkçe ondalık gösterimi, tırnak ve formül başlangıcı sınandı. TypeScript ve ESLint geçti.

- BUG-14 · room-fill.spec.ts Chrome 1/1 geçti. Odaların kapasitesi, dolu yatak sayısı, görünür yüzde ve çubuk değerleri karşılaştırıldı. TypeScript ve ESLint geçti.

- BUG-05 · 0091. Var olan kayıtlar değiştirilmedi. SQL işleminde geçersiz değer reddedildi, uluslararası numara kabul edildi ve işlem geri alındı. Chrome 1/1, API 400, Arapça rakam dönüşümü, derleme ve 876 katalog satırı doğrulandı. 7 açık.

- BUG-04 · validation-tr.spec.ts Chrome 3/3 geçti. en-US, ar-SA ve tr-TR oturum açma alanlarında ilk hataya odak, erişilebilir Türkçe açıklama ve düzeltme sonrası uyarının kalkması sınandı. Ortak doğrulama tüm formlarda kullanılır.

- BUG-09 · amount-errors.spec.ts Chrome 2/2 geçti. Sıfır, negatif, metin, fazla ondalık ve bakiyeyi aşan tutarlar engellendi. Düzeltince erişilebilir hata kayboldu.

- BUG-10 · person-empty.spec.ts Chrome 1/1 geçti. Boş personel yanıtı kontrollü örnekle, eşleşmeyen arama gerçek API ile sınandı. Onay için kişi seçme gereği düğmeye bağlandı.

- BUG-12 · responsive-lists.spec.ts Chrome 2/2 geçti. 390×844 ve 768×1024 ekranlarda Oda ve Öğrenci kartları, alan başlıkları, taşma, işlemler ve hesap menüsü doğrulandı.

- BUG-13 · tooltips.spec.ts Chrome 1/1 geçti. Bilgi simgesinde fare, tıklama, hesap odağı, Escape ve dar menüde ekran sınırları doğrulandı.

- BUG-15 · length-hint.spec.ts Chrome 2/2 geçti. 12 ve 240 karaktere ulaşma uyarısı ve kısaltma sonrası güncel sayaç doğrulandı. Boş değer tipi düzeltildikten sonra TypeScript ve ESLint geçti.

- BUG-04 · session-history.spec.ts Chrome 4/4 geçti. SESSION-001 çıkıştan sonra geri tuşu ve API 401. LOCALIZATION-001 tr-TR, ar-SA ve en-US ile Odalar, Öğrenciler, Ödemeler, Raporlar. BUG-16 izin penceresinde odak kaybı izleniyor.

- BUG-16 · consistency.spec.ts Chrome 1/1 geçti. Geçiş eylemi, hesap başlıkları ve izin iptali gerçek sayfalarda, kapanmış kayıt ve çakışan arama kontrollü yanıtlarla doğrulandı. Takvim odağı kaybolunca kayan Vazgeç düğmesi düzeltildi. 22 bulgunun hedefli kontrolleri bitti. Tam koşum ve teslim raporu bekleniyor.

- BUG-05, BUG-17 ve BUG-20 şema eki. scripts/Diagram.py çıktısı 34 tablo, 236 alan, 64 FK. Verify -Relations ile 34 PK ve 876 katalog girdisi doğrulandı. İlk teslimin rapor ve paketleri korundu. Tam koşum 6f2cfc05e327 sürüyor.

- 6f2cfc05e327 derleme, lint, 30/30 birim testi, göç ve tarihsel yükseltme geçti. Eski 000 başarı örneği 0091 tarafından reddedildi. Geçerli telefonla sürüm sınaması ve 000 için 51004 ile işlem kapanışı eklendi. 617e21cd35c6 SQL aşaması, TX02 yarışları, FIN01 ve çevrim dışı API geçti. Rapor, API, tarayıcı ve regresyon aşamaları sürüyor.

- BUG-01–22 yerel izleme matrisi ve 26 dış senaryo için 26 dosya eşlemesi doğrulandı. BUG-04 kapsamındaki üç dilde 6/6 dil testi, kontrollü örneklerin sınırları ve TestSprite yeniden çalıştırma adımları kaydedildi. Harici koşum yapılmadı.

- Raporlar 82515d82e6cc 1/1, API 8aa3690c1118 18/18. Tarayıcı 60507ec83367 önce 20/21, BUG-07 için bitiş ve sunucu zamanını karşılaştıran UI06 düzeltmesi aynı hedefte 1/1 geçti. browser.sql ile payment-browser.sql son koşulları doğrulandı. Dört portal görüntüsü ve on sınıf görüntüsü yalnız yerelde. 0091 Release ve 92 uç doğrulandı. Regresyon cc57f88776c4 sürüyor.

- cc57f88776c4 M14 iptal sınaması eski düz metin seçicisinde durdu. Yeni makbuz düğmesiyle iptal, makbuzda iptal durumu, bakiye ve tek ters kayıt bağımsız QA hedefinde 1/1 geçti. Regresyonun kalan sınamaları sürüyor.

- cc57f88776c4 ilk koşum 107/109. Yasak yatak ekleme eyleminin yokluğu, yetkili ayrılış formunun kapanması, eski oturum 401 ve yeni bina kapsamı ayrı hedefte 1/1 geçti. Aynı regresyon veritabanında M14 ve H04 yeniden 2/2 geçti. TX1 geri alma, işlem izi ve bildirim sayısı doğrulandı. Sonuç raporu bekleniyor.

- BUG-01–22 yerelde doğrulandı. 30 birim, 18 API, 131 Chrome sınaması aşamalı geçti. İlk başarısızlıklar ve aynı hedeflerde yeniden sınanan UI06, M14 ve H04 sonuçları docs/qa-results-tr.md içinde ayrıldı. 22 satır, belge bağlantıları ve 14 yerel ekran görüntüsü kontrol edildi. localhost:5273 Release, 91 geçiş, 92 HTTP işlemi ve dist eşleşmesi doğrulandı. Vite boyut uyarısı var. Dış TestSprite çalıştırılmadı. Ana dala birleştirilmedi.
