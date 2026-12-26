# Saklı yordamlar ve çalıştırılabilir örnekler

## 0107–0111

- usp_Assign için @Shift varsayılan olarak 0 değerindedir. 1 seçilince aynı personel ve bina için dönemi kapsayan görevlendirme aranır. usp_BlockShifts üst kaydı da döndürür. usp_BlockShift yalnız yetkili binada vardiya yazar.
- usp_BuildingHome için @Overview göstergeleri ve son üç etkin yerleşimi, @History etkin sakinin bu binadaki yerleşim geçmişini seçer. Özet öğrenci dizinini yüklemez.
- usp_Programs için @Id programı, @Applicant ve @Decision arama ve durumu, @Part başvuru sayfasını belirler. @Focus yetkili sonuç içindeki tek başvuruyu öne alır. Kontenjan yalnız onaylarla azalır.
- usp_Notifications için @UnreadOnly etkin kutuyu seçer. usp_ReadNotification için @All aynı oturumun erişebildiği okunmamış bildirimleri tek işlemde günceller. ReadAt doluysa ilk zaman korunur.

## 0100–0106

Yeni dört yordam usp_StudentRecordOptions, usp_RejectAdmission, usp_LocalStudent ve usp_AdmissionHistory adlarını taşır. İlk yordam yalnız seçenekleri hesaplar. Ret işlemi kimlik, sekiz baytlık sürüm ve en çok 300 karakter gerekçe alır. Ayrıntı için yönlendirme veya etkin yerleşim kimliği gerekir. Aynı adla güncellenen yordamların sözleşmeleri [geçiş tablosunda](functional-upgrade-tr.md) açıklanmıştır.

## Güncel şema

[0111 sonunda](functional-upgrade-tr.md) SQL Server kataloğunda yys şeması 81 saklı yordam içerir. İlk tanımdan sonra aynı adla gelen CREATE OR ALTER yeni sözleşmeyi belirler. Uygulama sırasını database/migrations.txt gösterir. [Yazma dizini](write-coverage-tr.md) HTTP yolunu yordama ve sınamaya bağlar.

| Karar | Denetimin yeri | Sonuç |
|---|---|---|
| İnceleme sırası | usp_ReviewQueue | İzin, taşıma, ayrılış, özel başvuru, internet ve program kayıtlarını yöneticiye 12 satırlık sayfalarda gösterir. |
| Ana kaydın düzenlenmesi | usp_EditActor → usp_RequireWrite | Yurt müdürü ve hesap sürümü işlem kilidi altında yeniden doğrulanır. |
| Kesin ayrılış | usp_CheckOutPreview → usp_CheckOutFacts → usp_CheckOut | Önizleme hesap sürümü, yerleştirme, izinler, bakiye ve açık hizmetleri bağlar. Değişiklik 51003 ile yeniden inceleme gerektirir. |
| Yerel işlem | usp_LocalBed, usp_Admit, usp_LocalDeparture | Kapsam oturumdan alınır. Dolu yatak kaldırılamaz. Borçlu ayrılış yönetime gider. |
| Ödeme | usp_PaymentIntent → usp_Payment | Hesap ve istek anahtarı aynı makbuzu bulur. Yanıt kaybında yeni tahsilat başlatılmaz. |
| Öğrenci talebi | usp_PortalLeave, usp_Move | Aynı bina içindeki müdürün iki ayrı karar yetkisi vardır. Başka binaya taşıma yönetime aittir. |
| Hizmet ve program | usp_Ticket, usp_Internet, usp_ProgramSave, usp_ProgramApply | Özel başvurunun sahibi, konaklama, hedef kitle ve kontenjan işlem türüne göre denetlenir. |

## Temel yordamlar

Kaynak dizini `database/05-procedures`, ortak şema `yys`. İlk dört SQL dosyasında 17 yazma ve iki okuma yordamı bulunur. Aşağıdaki tablolarda parametreler bildirim sırasındadır. Kimlikler `int`, sürümler SQL Server `rowversion` sütunundan alınan `binary(8)`, parasal tutarlar `decimal(12,2)`, takvim günleri `date`, saat içeren değerler İstanbul saatinde `datetime2(3)` türündedir. Metin uzunlukları `nvarchar` için parantez içinde gösterilmiştir. Eşittir işaretinden sonraki değer, parametre atlanırsa kullanılan varsayılandır.

## Deneme ortamı

Proje kökünde PowerShell 7 ile çalıştırın. Aşağıdaki komutlar yeni bir test veritabanına tüm geçişleri uygular. Örnek veri kümesi gerekmez. Alternatif olarak ilk iki satırla veritabanını hazırladıktan sonra SSMS'de bu veritabanını seçip `database/10-tests/procedures.sql` dosyasının tamamını tek seferde yürütün.

```powershell
$test = 'YYS_V3_Test_SP_' + [guid]::NewGuid().ToString('N')
./scripts/Migrate.ps1 -Database $test
. ./scripts/Sql.ps1
Invoke-YysSql $test (Get-Content -Raw -Encoding utf8 ./database/10-tests/procedures.sql)
```

Betik ad ve sahiplik kontrolünden sonra benzersiz bir deneme binası, öğrenciler ve personel oluşturur. Ücret türünü doğrudan ekler. Her yordam kendi işlemini kalıcılaştırdığı için betik sonunda kayıtlar incelenebilir. Betik aynı test veritabanında yeni kimliklerle tekrar çalıştırılabilir. Betiğin tamamını dış bir işlemle sarmayın.

## İşlem ve hata davranışı

Yazma yordamları açık işlemle çağrılırsa 51011 verir. Yordam, `XACT_ABORT ON` ve `TRY` içinde kendi işlemini başlatır. `sp_getapplock` ile veritabanı kapsamındaki ortak yazma kilidini alır. On saniye içinde kilit alınamazsa veya kilit çağrısı başka bir nedenle başarısızsa 51014 döner. Denetim, yazma, tetikleyici etkileri ve işlem izi tek bir işlem içindedir. `COMMIT` sonrasında tek sütunlu `Id` sonucu döner. `CATCH` içinde `XACT_STATE()` sıfır değilse `ROLLBACK` uygulanır ve `THROW` özgün hatayı çağırana iletir. Gerçek bir değişikliğin izi `AuditEvent` tablosundadır. Ödeme tekrarında var olan makbuz döner, ikinci tahsilat yapılmaz.

Olumsuz örnekler beklenen hata numarasıyla birlikte `@@TRANCOUNT = 0` ve `XACT_STATE() = 0` koşullarını sınar. Beklenmeyen hata yeniden fırlatılır. Beklenen ret gerçekleşmezse veya kayıtlar beklentiyi karşılamazsa test betiği 51940 üretir. Kısıtlar da devrededir. SQL Server zorunlu alanda NULL için 515, yabancı anahtar veya CHECK için 547, tekillik ihlali için 2627 veya 2601 verebilir.

## 01-master.sql — Tanımlar ve görevlendirme

İlk altı yordam, `@Id` verilmezse yeni kayıt ekler. Kimlik verilirse var olan kaydı günceller. Bulunamayan düzenleme hedefi 51001, uyuşmayan sürüm 51003 verir. Öğrenci, oda ve yatak düzenlenirken en son okunan sürüm gönderilmelidir.

|Yordam|Parametreler|Tablo ve dönen kimlik|Başarılı örnek ve ret ölçütü|
|---|---|---|---|
|usp_Student|@Number(20), @FirstName(60), @LastName(60), @BirthDate, @Phone(24)=NULL, @Id=NULL, @Version=NULL|Student|İdil'in soyadı değişir. Önceki sürümle ikinci değişiklik 51003 verir.|
|usp_Block|@Code(12), @Name(80), @Id=NULL|Block|Bina eklenir. Aynı kodla ikinci bina 2627 verir.|
|usp_Room|@BlockId, @Number(12), @Enabled bit=1, @Id=NULL, @Version=NULL|Room|301 numaralı oda açılır. Dolu odayı kapatma 51002 verir.|
|usp_Bed|@RoomId, @Code(12), @Enabled bit=1, @Id=NULL, @Version=NULL|Bed|İki etkin, bir bakımdaki yatak eklenir. Dolu yatağı kapatma 51002 verir.|
|usp_Staff|@Code(20), @Name(100), @Id=NULL|Staff|İki personel eklenir. Mükerrer kod 2627 verir.|
|usp_Duty|@Name(80), @Id=NULL|Duty|Görev tanımlanır. Mükerrer ad 2627 verir.|
|usp_Assign|@StaffId, @DutyId, @StartAt, @EndAt, @BlockId?, @Id?, @Version?, @Reason?, @Cancel?, @Shift?|StaffDuty|08.00–12.00 ve 12.00–16.00 geçerlidir. Varsayılan görevlendirmede çakışma 51007, bağlı vardiyada 51043, ters aralık 51004 verir.|

## 02-housing.sql — Barınma ve rapor

|Yordam|Parametreler|Etkilenen kayıt ve çıktı|Başarılı örnek ve ret ölçütü|
|---|---|---|---|
|usp_CheckIn|@StudentId, @BedId|Stay ve Placement açılır. Konaklama kimliği döner.|Öğrenci ilk yatağa yerleşir. Öğrenci yoksa 51001, ikinci açık konaklamada 51002, uygunsuz yatakta 51005 döner.|
|usp_TransferBed|@PlacementId, @BedId|Eski Placement kapanır, yenisinin kimliği döner.|İkinci yatağa aynı anda geçilir. Aynı yatak 51002, eski atama 51003, kullanılamayan hedef 51005 verir.|
|usp_CheckOut|@StayId, @ConfirmDebt, @Preview|Placement ve Stay kapanır. Tetikleyici LeaveRequest durumlarını günceller. Konaklama kimliği döner.|Borç onaysızsa 51006, kapalı konaklamada 51003, atama eksikse 51002 döner. Onayla ayrılanın borcu korunur.|
|usp_Availability|@BlockId=NULL|vBeds üzerinden uygun yatak satırları ve etiketleri|Deneme binasında tek boş yatak bulunur. Olmayan bina boş sonuç, metin kimlik tür dönüşümü hatası verir.|
|usp_Report|@AsOf, @BlockId=NULL|Block, Room, Bed ve Placement üzerinden Bina, Oda, KalanOgrenci|301'de gün sonunda bir öğrenci sayılır. Olmayan bina boş sonuç, geçersiz gün dönüşüm hatası verir.|

Okuma yordamları veri yazmaz. Bina filtresi atlanırsa bütün binalar kapsanır. Gün sonu hesabında ertesi günün ilk anından önce başlayıp o ana kadar sona ermemiş atamalar sayılır. Ertesi günün tam başlangıcında biten atama önceki güne dahildir. SQL Server parametre türüne dönüşümde 8114, 245 veya 241 döndürebilir.

## 03-billing.sql — Tahakkuk ve makbuz

|Yordam|Parametreler|Tablo ve dönen kimlik|Başarılı örnek ve ret ölçütü|
|---|---|---|---|
|usp_Charge|@StayId, @FeeTypeId, @Period, @DueDate, @Amount|Charge|Dönem ayın ilk günüdür. Açık konaklamada ileri ay seçilebilir. Vade dönemden önce olamaz. Aynı konaklama, tür ve ay için tekrar 51002, dönem dışında 51004 döner.|
|usp_Payment|@ChargeId, @Amount, @RequestKey uniqueidentifier|Payment|300 TL'lik aynı istek aynı makbuzu döndürür. Anahtar farklı tutarda 51012, bakiye aşımı veya pozitif olmayan tutar 51008, eksik bilgi 51004, bulunamayan tahakkuk 51001 verir.|
|usp_Reverse|@PaymentId, @Reason(240)|PaymentReversal|200 TL makbuz iptal edilince borç 500 TL'den 700 TL'ye çıkar. İkinci iptal 51002, olmayan makbuz 51001 verir.|

## 04-leaves.sql — İzin ve geçiş

|Yordam|Parametreler|Tablo ve dönen kimlik|Başarılı örnek ve ret ölçütü|
|---|---|---|---|
|usp_Leave|@StayId, @StartAt, @EndAt, @Reason(240)|LeaveRequest|Açık konaklamaya taslak eklenir. Kapalı veya başlangıcı izin sonrasına düşen konaklama 51004 verir.|
|usp_Decide|@Id, @Status(16), @Version|LeaveRequest|Taslak beklemeye alınır ve onaylanır. Olmayan izin 51001, eski sürüm ya da aynı durum 51003, çakışan onay 51007, geçersiz geçiş 51009 verir.|
|usp_DeleteLeaveDraft|@Id|LeaveRequest tablosundan silinen taslağın kimliği |Taslak fiziksel olarak silinir, izi kalır. Onaylı veya bulunamayan izin 51009 verir.|
|usp_Gate|@StayId, @Direction(8)|GateEvent|Çıkış ve giriş yatağı boşaltmaz. Aynı yönde ikinci geçiş 51013, açık konaklama yoksa 51004 verir.|

## Sonucu okuma

`procedures.sql` içinde her yordam hem geçerli hem hatalı parametreyle çağrılır. DB02 bölümünde yerleştirme ve raporlar, HR01'de iki görev ve görevsiz kişi, FIN01'de tahsilat ve iptal sonrasındaki bakiyeler, LV01'de izin geçmişi ve iki kapı hareketi, OUT01'de önceki konaklamaya ait 700 TL borç ve ayrı yeni konaklama doğrulanır. FIN01'in bu bölümü ardışık çağrıları sınar. Aynı bakiye için yarış ayrı bağlantılar gerektirir. Bu belge beklenen davranışı anlatır. Gerçek koşum sonuçları test çıktılarında izlenir.

## Teknik erişim

06-triggers/02-access.sql içindeki usp_Account, @Username nvarchar(50) alır. Account ve Staff tablolarından etkin tek hesap ile çerçeve özetini yalnız sunucuya döndürür. Bulamazsa boş sonuç verir. Özet günlük ve HTTP yanıtına eklenmez. Deneme için yalnız yerel giriş ekranı kullanılır.
