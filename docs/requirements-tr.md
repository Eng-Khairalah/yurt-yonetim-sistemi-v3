# Ödev ve kabul ölçütleri

Dersin alt sınırı 10 sorgudur. SQL Server ve Oracle seçeneklerinden SQL Server seçildi. Arayüz zorunludur. Tablo ve tetikleyici sayıları serbesttir. Aşağıdaki nesne, uç, kural ve sınamalar bu projeye ait tasarım kararlarıdır. Veritabanı yolları database altında, HTTP yolları /api altında başlar. Kanıt sütunu beklenen gözlemi gösterir. Gerçek koşum durumu ilerleme kaydında ve test sonuçlarında izlenir.

|Sayfa / ihtiyaç|Karar ve SQL nesnesi|HTTP / ekran|Test ve kanıt|
|---|---|---|---|
|1 Kayıt|Student.Number tekil, usp_Student|students / Öğrenciler|UI01 çift kayıt reddi, API01 eski sürüm reddi, DB01 aday anahtar|
|1 Yerleştirme|usp_CheckIn, Stay ve Placement birlikte|check-in / Yatak ata|DB02, TX02 tek kazanan|
|1 Kapasite|Block, Room, Bed, vBeds ile türet|beds / Odalar|REP01, UI06 boş ve dolu sayısı|
|1 Oda değişimi|usp_TransferBed, bitiş yeni başlangıca eşit|transfer / Oda değiştir|TX01, UI01 eski ve yeni satır|
|1 Ücret ve ödeme|Charge, Payment, PaymentReversal, vBalances|charges, payments, reverse / Ödemeler|FIN01, UI06 kalan 500 ve 700 TL|
|1 İzin|LeaveRequest, usp_DeleteLeaveDraft|leaves / İzinler|LV01, TR01 yalnız taslak silinir|
|1 Kapı hareketi|GateEvent yönleri sıralı|gate / Giriş Çıkış|LV01 yatak korunur|
|1 Personel ve görev|StaffDuty aralığı çakışmaz|staff, duties, assignments / Personel ve Görevler|HR01 görevsiz kişi ve ret|
|1 Ayrılma|usp_CheckOut, izin kapatma ve borç onayı|check-out / Profil|OUT01 yeni konaklama, korunmuş borç|
|1 Tutarlılık ve otomasyon|06-triggers, AuditEvent|tüm yazmalar|TR01 geçersiz kümenin tamamı reddedilir|
|1 §3.1 PK, FK, CHECK, UNIQUE, DEFAULT, NOT NULL|01-tables, 02-relations, 03-constraints|doğrudan katalog|DB01 kısıt numarası, gerçek varsayılan|
|1 §3.1 3NF ve ER|iş kuralları, sözlük, düzenlenebilir model|teslim 01–02|DB01 katalog ve anahtar karşılaştırması|
|1 §3.1 örnek veri|08-seed küçük ve geniş kurgu|tüm listeler|REP01 sabit başlangıç|
|1 §3.2 sorgular|09-queries Q01–12, INNER/LEFT JOIN, GROUP BY/HAVING, alt sorgu, SUM/AVG/COUNT/MIN/MAX, filtre ve sıralama|reports / Raporlar|REP01 bağımsız sayılar|
|1–2 §3.3 parametreli ekle, sil, değiştir, kontrol ve rapor|05-procedures, CheckIn ve TransferBed çok tabloludur|yazmalar, uygunluk ve rapor|DB02, LV01, TX01 geçerli ve hatalı örnekler|
|2 §3.4 INSERT, UPDATE, DELETE|06-triggers, yerleştirme ve izin geçmişi|işlemlerden otomatik|TR01 çok satır ve etkisiz değişiklik|
|2 §3.5 işlem bütünlüğü|05-procedures, 07-transactions BEGIN TRANSACTION, COMMIT, ROLLBACK|transfer|TX01 ilk yazı sonrası hata, açık işlem sıfır|
|2 §4 olumlu ve olumsuz test|10-tests ve tests, bağımsız bağlantılar|doğrudan API ve tarayıcı|DB01–OUT01, API01, UI01–06|
|2–3 §5 teslim ve arayüz|Package.ps1 ile rapor, ER, DDL, veri, sorgu, yordam, tetikleyici, işlem ve testler|React, ASP.NET Core, SQL Server|temiz kurulum, ZIP içeriği ve çalışan sayfa|

## Ek mühendislik ölçütleri

UI01 tekrar, ağ ve gezinme. UI02 dört genişlik ve üç dil. UI03 sabit başlık ve geri dönüş. UI04 arama, kısayol ve yetki. UI05 klavye, yakınlaştırma ve hareket. UI06 gerçek ödeme, transfer ve özet uzlaşması. API01 oturum, rol, sürüm ve erişilemeyen SQL. TX02 son yatak ve tek öğrenci yarışları. Ölçümler yalnız çalıştırılan senaryolar için raporlanır.

[Kabul sonuçları](tests-tr.md) dosyasında her kimliğin gözlemi ve kanıt yolu bulunur. Ekran adımları [işlem dizininde](ui-actions-tr.md), istekler [okuma](reads-tr.md) ve [yazma](writes-tr.md) sözleşmelerindedir.

## Teslim kapsamına eklenen çalışmalar

Ödevin on iki örnek sorgusu küçük veri kümesinde korunur. 0027–0074 geçişleri, rol portalları, kişisel bildirimler, deneme interneti, programlar ve ödeme kurtarma proje genişletmeleridir. Yönetim kararının kullanıcı kimliği, kapsamı ve kayıt sürümü denetlenir.

| Kabul | Doğrulama |
|---|---|
| UI1, UI2 | calendar, navigation, zoom, rail ve portal-layout |
| ADM1, AUTH1–AUTH3 | review-team, delegated-leave, authority, account-management, reassignment ve portal-leaves |
| REG1, REQ1, TX1 | admission, local-departure, local-beds, moves ve move-rollback.sql |
| PAY1, SVC1, EVT1 | student-pay, student-payment-ui, tickets, internet, programs ve program-ui |
| DB1 | CheckMigration, CheckSeed, CheckCatalog ve CheckHistoricalUpgrade |

Bir senaryonun listelenmesi koşum sonucu değildir. Ayrıntılı kapsam [yazma kanıtlarında](write-coverage-tr.md) yer alır.
