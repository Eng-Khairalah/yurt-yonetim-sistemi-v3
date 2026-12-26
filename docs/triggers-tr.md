# Tetikleyicilerin kapsamı

## Görev ve bildirim bütünlüğü

0107 ile tr_StaffDuty görevlendirmeleri kendi aralarında, vardiyaları kendi aralarında karşılaştırır. Bir vardiyanın kendi görevlendirmesiyle aynı saatlerde olması beklenir. Üst kayıt iptal edilmeden etkin vardiyalar ele alınmalıdır.

0111 ile tr_ProgramApplication işlem izini ve öğrenciye durum iletimini sürdürür. Yalnız yeni Bekliyor satırı için etkin yurt müdürlerine program ve başvuru bağlantısı ekler. Aynı kayda karar vermek yeni başvuru uyarısı üretmez. İşlem geri alınırsa bildirim de geri alınır.

## Son incelemedeki izler

tr_MoveNotice talep ve karar için AuditEvent yazar. tr_MoveCheckout kapanan konaklamanın açık talebini geçersiz kılar. Hesap değişimi AccountAssignmentHistory üzerinde izlenir. 0100–0106 arasında yeni tetikleyici eklenmedi. Kabul reddinin yeni alan kuralı doğrudan CHECK ile korunur.

## Güncel katalog

[0111 sonunda](functional-upgrade-tr.md) yys şemasında 33 tetikleyici vardır. Temel on tetikleyici aşağıda anlatılır. İleri geçişler aynı nesnenin tanımını değiştirebilir. Güncel tanımları database/migrations.txt sırasıyla izleyin.

| Ek tetikleyiciler | İşlev |
|---|---|
| tr_LeaveStatusHistory, tr_LeaveDraftDelete, tr_NotifyLeave | Karar geçmişini, taslak silme izini ve öğrenciye bildirimi işlemle birlikte yönetir. |
| tr_AccountAssignment, tr_AdmissionPlacement | Hesap bağı geçmişini ve son müdür kuralını korur. Yerleşim gerçekleştiğinde kabul kaydını günceller. |
| tr_NotifyCheckout, tr_NotifyDeparture, tr_DepartureStay, tr_DepartureMove | Ayrılış veya yatak değişiminde eski talebi kapatır ve ilgili kullanıcıları bilgilendirir. |
| tr_MoveCheckout, tr_MoveNotice | Kapanan yerleşime ait talebi geçersiz kılar ve karar değişikliklerini bildirir. |
| tr_RetiredBed, tr_ChargeIssuedAt | Kalıcı yatak kaldırma ile tahakkukun düzenlenme zamanını korur. |
| tr_InternetEvent, tr_InternetEnd | İnternet geçmişini ve ayrılışta erişimin sonlanmasını yönetir. |
| tr_ProgramApplication | Başvuru durumunu işlem izine yazar ve ilgili öğrenciye bildirim oluşturur. |

TX1 sınamasında başarısız taşıma sonrasında yerleşim, açık istek, işlem izi ve bildirim sayıları birlikte karşılaştırılır. Bildirim de aynı işlemin parçasıdır.

## Temel tanımlar

`database/06-triggers/01-domain.sql` dosyasındaki on tetikleyici, `yys` şemasında kendi tablosunun INSERT, UPDATE ve DELETE olaylarından sonra çalışır. Anahtar, veri türü ve CHECK denetimleri daha önce çalışır. Örneğin açık yatağın ikinci kez atanması 2601, aynı başlangıca sahip iki tarihsel kayıt 2627 döndürebilir. Kısmi çakışmayı ise tarih aralığını karşılaştıran tetikleyici yakalar.

## Olaylar ve örnekler

|Tetikleyici|Geçerli işlem ve yan etkisi|Ret örneği|
|---|---|---|
|tr_Room|Boş odayı bakıma almak bütün yataklarını uygunluk görünümünden çıkarır.|Dolu odayı devre dışı bırakmak veya geçmişi olan odayı başka binaya taşımak 51002 verir.|
|tr_Bed|Boş yatak kapatılırsa kullanılabilir kapasite azalır.|Atanmış yatağı kapatmak veya geçmişi bulunan yatağı başka odaya taşımak 51002 verir.|
|tr_Stay|Öğrenci yeniden giriş yapabilir. Çıkışta yerleştirme önce kapanır. Konaklamanın kapanması taslak, bekleyen ve henüz bitmemiş onaylı izinleri otomatik iptal eder.|Geçmişle çakışma 51007, açık atama 51002, çıkış anında veya sonrasında kapı hareketi 51013, son tahakkukun düzenlenmesinden önce çıkış 51004 verir.|
|tr_Placement|Bir atamanın bittiği anda diğeri başlayabilir. Kapalı dönemin içinde kalan geçmiş bir atama kaydedilebilir.|Yatak veya konaklama aralığı çakışırsa 51007, konaklama dışına çıkılırsa 51004, kapalı yatağa açık atama yapılırsa 51005 döner.|
|tr_LeaveRequest|İzin taslak olarak açılır ve beklemeye gönderilir. Bekleyen izin onaylanır veya reddedilir. Taslak, bekleyen veya onaylı izin iptal edilebilir. Yalnız taslak silinir.|Başka onaylı izinle çakışma 51007, doğrudan onaylı kayıt ekleme, geçersiz geçiş veya taslak dışı silme 51009 verir.|
|tr_GateEvent|Konaklamada ilk fiziksel hareket çıkıştır. Ardından giriş ve çıkışlar birbirini izler. Bir toplu eklemede olay saatleri belirleyicidir. Yatak korunur.|Önceki bir hareketin arasına kayıt ekleme, art arda aynı yön, gelecek zaman veya konaklama dışındaki hareket 51013 verir.|
|tr_StaffDuty|Aynı kişi için bitişik iki vardiya eklenebilir.|Başka görev adıyla bile kısmen çakışan nöbet 51007 verir.|
|tr_Charge|Açık konaklamada ileri dönem seçilebilir. Erken ayrılışta önceden düzenlenen borç ve makbuz geçmişi korunur.|Giriş ayından önce veya kapanmış konaklamada ayrılış ayından sonra yeni tahakkuk 51004 verir.|
|tr_Payment|Aynı tahakkuka ait iptal edilmemiş ödemeler toplu ekleme sonrasındaki tutarlarıyla birlikte değerlendirilir.|1.000 TL borca aynı komutla 600 ve 500 TL girilirse 51008 ile ikisi de reddedilir.|
|tr_PaymentReversal|Tüm ödeme tek seferde iptal edilir. Makbuz korunur ve hesaplanan bakiye artar.|Ödeme öncesi veya gelecek tarihli iptal 51004, ikinci iptal tekillik ihlali verir.|

## İşlem bütünlüğü ve geçmiş

- `inserted` yeni değerleri, `deleted` eski değerleri satır kümesi olarak sunar. İkisi de boşsa işlem biter. Konaklama ve atama başlangıcı, sahibi ve kapanmış dönemler değiştirilemez. Kapı hareketi, görev ataması, tahakkuk, ödeme ve iptal eklemeye açıktır. Bunların güncellenmesi ve silinmesi 51009 ile reddedilir.
- Aralıklar yarı açıktır. A'nın başlangıcı B'nin bitişinden küçük ve B'nin başlangıcı A'nın bitişinden küçükse dönemler çakışır. Bitişi boş kaydın üst sınırı yoktur. İstanbul saati `yys.LocalNow()` ile alınır.
- `UPDLOCK` ve `HOLDLOCK` ilgili okumaların kilitlerini işlem sonuna taşır. Yazma yordamları ayrıca ortak bir işlem kilidi alır. Tekil ve filtreli indeksler açık kayıt çakışmalarına karşı ek koruma sağlar.
- `THROW` hatayı çağırana taşır. Her tetikleyici onu başlatan işlemde çalışır. Hatalı tek satır tüm komutu etkiler. İşlem geri alındığında izin iptalleri ve denetim satırları da geri alınır.
- Başarılı gerçek değişiklik başına `AuditEvent` tablosuna bir iz yazılır. Hesap kimliği `SESSION_CONTEXT(N'AccountId')` üzerinden gelir. Sistem çalıştırmasında boş kalabilir. İzde tablo adı, kayıt kimliği, yerel saat ve işlem bulunur. İzin kararında önceki ve yeni durum aynı alanda yer alır. Sadece satır sürümü ilerleyen etkisiz güncelleme için iz yazılmaz. Çıkışta hem konaklamanın kapanması hem iptal edilen her izin kendi tetikleyicisiyle kaydedilir. Bu davranış SQL Server'ın iç içe AFTER tetikleyicilerini destekleyen ayarını gerektirir.
- SSMS'de yönetici olarak yapılan doğrudan DML sınamaları yalnız yalıtılmış test veritabanında yürütülmelidir. Uygulamada birden fazla adım gerektiren yerleştirme, transfer, borç onayı ve kesin ayrılma işlemlerinin tamamı ilgili yordamın sorumluluğundadır.

Son değişiklikleri incelemek için aşağıdaki sorguyu işlem öncesinde ve sonrasında karşılaştırın.

```sql
SELECT TOP (30) Id, AccountId, Entity, RecordId, [Action], OccurredAt
FROM yys.AuditEvent
ORDER BY Id DESC;
```
