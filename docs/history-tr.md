# Tarihli izin ve borç raporları

> Tarihsel kayıt. Sayılar ilgili aşamanın verileridir. Son teslim için [doğrulanmış kataloğa](catalog-current-tr.md) bakın.

İzin ve tahakkuk olayları İstanbul yerel saatiyle kaydedilir. Gün sonu için ertesi gün 00.00 sınırı kullanılır. Gözlemlenmemiş bir durumdan kesin sonuç çıkarılmaz.

## Q09 ve izin kararları

`LeaveStatusHistory.Id` tek bir olayı belirler. Olayın izin kimliği, durumu, zamanı, varsa işlemi yapan hesap ve kaynağı bu anahtara bağlıdır. Öğrenci ve konaklama kimlikleri `LeaveRequest` ile `Stay` üzerinden bulunur. Bu bilgiler olay satırında tekrarlanmaz. Bir kararın zamanı ile tahsis edilen izin aralığı farklı olgulardır.

`yys.LeaveDecisionsAt(@At)`, her izin için en geç `@At` anında kaydedilmiş son olayı bulur. Aynı milisaniyedeki iki olaydan büyük kimlikli olan seçilir. Q09 bu kümede yalnız onaylananları ve hem izin hem konaklama aralığı o anı içerenleri gösterir. Başlangıç dahildir, bitiş hariçtir. Daha sonra verilen karar önceki sonucu değiştirmez.

- `Gözlem` 0034 geçişinde görülen durumdur. Eski onay zamanı ve kararı veren kişi varsayılmaz. İlk gözlemden önceki durum bilinmediği için o izin listelenmez.
- `İşlem` normal başvuru ya da karardır. Değişmeyen durum ek olay üretmez.
- `Ayrılış` konaklamanın kapatılmasıyla yapılan otomatik iptaldir. İzin geçmişi ve denetim satırları ayrılış işlemiyle birlikte kaydedilir veya birlikte geri alınır.
- `Örnek` yalnız aşağıdaki yeni kurgu verisinin olaylarıdır.

Gönderilmemiş taslak silinebilir. `tr_LeaveDraftDelete` önce bütün satırların taslak olduğunu doğrular. Taslak gözlemlerini ve ardından taslağı kaldırır. Başvuru ve silme izleri `AuditEvent` içinde saklanır. Yabancı anahtarlarda zincirleme silme yoktur. Bekleyen, reddedilen, onaylanan ve iptal edilen başvurular silinemez.

## Q07 ve tahakkuk

`Charge.Id`, dönem ve vadenin yanında gerçek düzenleme anı `IssuedAt` değerini belirler. Yeni tahakkukta bu alan İstanbul saatiyle doldurulur. Eski kayıtta tek bir tahakkuk ekleme izi varsa ve zaman konaklama başlangıcı, geçiş anı ve ilk makbuzla çelişmiyorsa bu iz kullanılır. Eksik, birden fazla veya çelişkili kanıtta alan `NULL` kalır.

`yys.ChargeBalancesBefore(@Limit)` yalnız sınırdan önce düzenlendiği bilinen tahakkukları ve o anda geçerli makbuzları kapsar. Sınır anında veya sonrasında yapılan ödemeler ve iptaller bu raporu değiştirmez. Vadesi sorgu gününden önce geçen ve bakiyesi pozitif olan satırlar Q07'ye girer. Tarihi bilinmeyen kayıtların hariç tutulması, güncel bakiye ve ödeme geçmişini değiştirmez. Geçmişi eksik bir hedefte rapor yalnız kanıtlanan alt kümeyi gösterir.

## Yeni örneğin takvimi

Küçük ve geniş öğretim kümelerinde ilk kurulumda her tahakkukun kurgusal düzenleme anı dönem ayının birinci günü 18.00 olarak tanımlıdır. 10 Ekim 2026 saat 09.00 taslak, 09.01 gönderim ve varsa 09.02 karar anıdır. Kurucu yalnızca kendi işleminde `OUTPUT inserted.Id` ile yakaladığı yeni izinlerin olaylarını bu takvime alır. Gerçek yükleme ve silme zamanı dahil hiçbir denetim satırını değiştirmez. Eski bir veritabanı yükseltildiğinde bu kurgusal tarihler geriye doğru uygulanmaz.

## Deney sonuçları

[Zaman sınırı sınaması](../database/10-tests/historical-queries.sql) dün vadesi geçmiş görünen fakat bugün oluşturulan 1.000 TL'lik tahakkuku dünkü raporda bulmadı. Düzenlemeden sonra bakiye 1.000 TL, 300 TL ödemeden sonra 700 TL, iptalden sonra 1.000 TL oldu. Başka bir işlemde geri alınan izin iptali geçmişte kalmadı. Sonraki ayrılışın ürettiği iptal, önceki onay anındaki sonucu değiştirmedi.

[Geçiş sınaması](../scripts/CheckHistoricalUpgrade.ps1) ilk 26 geçişi ayrı bir hedefte kurar. Deneyde iki eski tahakkuktan birinin tek ekleme izi vardı. İkincisinin makbuzu kayıttan eski olduğu için düzenleme anı belirsiz kaldı. Güncel toplam 1.700 TL idi. Tarihli sorgu yalnız kanıtlı tahakkuku getirdi. Eski iznin ilk gözleminden bir milisaniye öncesi için karar dönmedi. Yedi özgün denetim satırı değişmedi.

[Yeni küçük örneğin sonuçlarında](evidence/queries.txt) [Q07](../database/09-queries/Q07.sql) toplam 2.100 TL tutarında üç satır verdi. [Q09](../database/09-queries/Q09.sql) 15 Ekim 2026 saat 12.00 için yalnız 1042 numaralı öğrenciyi gösterdi. Bu sayılar yeniden kurulmuş küçük eğitim örneği içindir. Mevcut işletim verisinde aynı satırlar beklenmemelidir.
