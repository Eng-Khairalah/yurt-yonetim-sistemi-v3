# Okuma sözleşmesi

Bu belgedeki yönetim listeleri ve raporlar `/api` altında yalnız yurt müdürüne açıktır. POST için `X-CSRF-TOKEN` başlığı gerekir. Ad ve numara sorguları URL'ye yazılmaz. Zamanlar İstanbul yerel saatinde ISO 8601, tarihler gece yarısı, tutarlar TL cinsinden JSON sayıları, `version` ise Base64 kodlu satır sürümüdür. Aşağıda ? boş olabilen değeri gösterir. Tek başına liste döndüren yolların yanıtı doğrudan JSON dizisidir.

## Arama

`POST /students/search` ve `POST /rooms/search` aynı nesneyi alır. Bütün alanlar isteğe bağlıdır.

```json
{"q":"","filter":"all","sort":"name","desc":false,"blockId":null,"page":1,"pageSize":20}
```

Bu öğrenci örneğidir. Oda için sıralama alanı olarak `label` kullanılabilir. Sayfa 1'den başlar, boyut 1–100 arasındadır. `q` en fazla 150 karakterlik düz metindir. Arapça rakamlar Latin rakamlarına çevrilir. SQL Server Türkçe sıralama kullanır. Sonuç `{items,total,page,pageSize}` biçimindedir. Toplam, bütün filtrelerden sonra ve sayfalama öncesinde hesaplanır.

- Öğrenci araması numarada, ad soyadda ve güncel yatak etiketinde eşleşme arar. `filter` seçenekleri `all`, `active` (açık konaklama), `inactive` (açık konaklama yok), `debt` (toplam borç pozitif). `sort` seçenekleri `number` (varsayılan), `name`, `bed`, `balance`. `blockId` güncel yatağı sınırlar.
- Öğrenci satırı `{id,number,firstName,lastName,name,birthDate,phone?,version,stayId?,placementId?,bedId?,label?,roomId?,blockId?,balance,stayBalance}`. `balance` bütün konaklamaları, `stayBalance` yalnız açık konaklamayı kapsar.
- Oda araması bina kodu, oda numarası ve birleşik etikette eşleşme arar. `filter` seçenekleri `all`, `available` (boş yatağı var), `occupied` (en az bir öğrenci kalıyor), `full` (pozitif kapasite dolu), `disabled` (oda kapalı). `sort` seçenekleri `label` (varsayılan), `number`, `capacity`, `available`, `occupied`.
- Oda satırı `{id,number,blockId,blockCode,label,enabled,version,capacity,maintenance,operationalCapacity,occupied,available}`. Fiziksel kapasiteye bakım dahil, kaldırılmış yataklar hariçtir. İşletme kapasitesi dolu ve boş yatakların toplamıdır.

## Özet, yatak ve öğrenci

- `GET /rooms/{id}` seçilen oda satırını tek başına verir. Yatak eklenmemiş odalara da doğrudan bağlantıyla erişilir.

- `GET /dashboard` tek nesne döndürür. `{asOf,capacity,occupied,available,overdue,overdueCount,pendingLeaves,activeLeaves,students}` içinde `students` tüm kayıtları, `overdue` vadesi bugünden önce olan pozitif bakiyelerin TL toplamını, `overdueCount` bu tahakkukların sayısını gösterir. `pendingLeaves` bekleyen kararları, `activeLeaves` o an süren onaylı izinleri sayar.
- `GET /beds` için `blockId` ve `roomId` isteğe bağlıdır. Yatak satırı `{bedId,roomId,blockId,blockCode,roomNumber,bedCode,label,enabled,state,placementId?,stayId?,studentId?,id,code,version,bedEnabled,studentNumber?,studentName?}`. `id` ve `code` yatağa aittir. `bedEnabled` yatak anahtarını, `enabled` oda ve yatağın birlikte kullanılabilirliğini belirtir. `state` değeri Boş, Dolu veya Bakımda olur.
- `GET /students/{id}` sonucu `{student,stays,placements,charges,payments,leaves,gates,asOf}`. `student` yukarıdaki öğrenci satırıdır. `stays` satırları `{id,studentId,startAt,endAt?,balance}`. Diğer diziler aşağıdakiyle aynı alanlara sahiptir ve yalnızca bu öğrenciyi kapsar. Olmayan öğrenci 404 döndürür.

## Ortak listeler

`GET /data` tek istekte `asOf` zamanı ile aşağıdaki dizileri döndürür. Hareketler yeniden eskiye sıralanır. `residents` yalnız açık konaklamaları, diğer listeler kapalı geçmişi de içerir.

| Alan | Satır |
|---|---|
| blocks | id, code, name |
| feeTypes | id, name |
| staff | id, code, name, assignmentCount |
| duties | id, name |
| assignments | id, staffId, dutyId, staffName, dutyName, startAt, endAt |
| residents | Öğrenci arama satırı |
| placements | id, stayId, studentId, studentNumber, studentName, bedId, roomId, blockId, label, startAt, endAt? |
| charges | id, chargeId, stayId, studentId, studentNumber, studentName, feeTypeId, feeTypeName, period, dueDate, amount, paid, balance, overdue |
| payments | id, chargeId, stayId, studentId, studentNumber, studentName, amount, paidAt, reversalId?, reversedAt?, reason? |
| leaves | id, stayId, studentId, studentNumber, studentName, startAt, endAt, reason, status, version, active |
| gates | id, stayId, studentId, studentNumber, studentName, direction, eventAt |

`overdue` ve `active` satır düzeyinde doğru/yanlış değerleridir. İzin için başlangıç dahil, bitiş hariçtir. Ayrılma önizlemesinde öğrencinin güncel `stayId` değeriyle eşleşen taslak, bekleyen ve henüz bitmemiş onaylı izinler dikkate alınır. İptal edilmiş makbuzda `reversalId` doludur.

## Raporlar

- `GET /availability?blockId=1` isteğe bağlı bina filtresiyle `yys.usp_Availability` çağırır. Boş yatakların `vBeds` alanlarını verir. Bunlar yatak satırındaki `bedId` ile `studentId` arasındaki ilk 12 alandır.
- `GET /report?asOf=2026-10-15&blockId=1` isteğe bağlı gün ve bina ile `yys.usp_Report` çağırır. Tarih verilmezse İstanbul'da bugünü kullanır. Gün sonu satırı `{bina,oda,kalanOgrenci}`.
- `GET /reports/{id}` 1–12 arası numara alır. API çıktısındaki `Queries/Q01.sql`–`Q12.sql` dosyalarını doğrudan çalıştırır. Her dosyanın sabit örnek parametreleri ve sütun sırası korunur. JSON alan adları ilk harfi küçültülmüş SQL sütun başlıklarıdır. Örneğin Q01 için `öğrenci no`, `ad soyad`, `yatak` döner. Bu raporlar gösterge panelinin güncel zamanından bağımsızdır.

## Portal ayrımı

- `GET /api/identity` başlangıç kimliğini sağlar. Oturum yenilenirken `GET /api/session` rolün yanında güncel okunmamış bildirim sayısını da verir. Yetki veya parola değişirse eski oturum 401 alır. Kimliği geçerli fakat kapsamı yetersiz kullanıcı yönetim yollarından 403 alır.
- Bina müdürü `POST /api/building/residents` ile sakinleri, `GET /api/building/rooms?page=1` ile kendi oda ve yataklarını okur. Kapsam oturumdan gelir. İstemcinin bina seçimiyle genişlemez.
- Öğrenci ana sayfası `GET /api/student/home` ile kişisel veriyi alır. Başka öğrenci numarası göndermek oturumdaki bağı değiştirmez. İzinler `GET /api/portal/leaves?page=1`, bildirimler `GET /api/notifications?page=1` üzerinden ilgili kişinin kapsamına göre döner.
- Güncel yollar ve alanlar çalışan uygulamadaki `/openapi/v1.json` belgesindedir. [Yazma kapsamı](write-coverage-tr.md) ilgili işlemleri ve sınama dosyalarını eşler.

### Yönetim inceleme sırası

`GET /api/review-queue?page=1&history=false` yalnız yurt müdürüne açıktır. İsteğe bağlı `kind` değeri İzin, Taşıma, Ayrılış, Başvuru, İnternet veya Program olabilir. Geçersiz tür ya da sıfır ve negatif sayfa 400 döndürür. Yanıt items, total, page ve pageSize alanlarını taşır. Her sayfada en fazla 12 satır vardır. Taslaklar gösterilmez. Geçmiş sekmesi sonuçlanan taleplerin son durumunu ve varsa son açıklamasını gösterir. Ayrıntı ve işlem yolları ilgili modülde kalır.
