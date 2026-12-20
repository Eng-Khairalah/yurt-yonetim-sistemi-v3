# Yazma işlemleri için HTTP sözleşmesi

Tüm yolların ön eki `/api`, yöntem `POST`, gövde türü `application/json` olur. Oturum çerezini koruyun. `GET /api/csrf` çağrısının `token` değerini `X-CSRF-TOKEN` başlığında gönderin. Oturum açmadan önce ve kimlik değiştikten sonra belirteci yeniden alın. Oturum açan kişinin kimliği sunucudaki oturumdan gelir. İstemci hesap kimliği veya rol göndermez.

Başarılı yazma HTTP 200 ve `{"id":123}` biçiminde sonuç verir. Örnekteki 123 temsilidir. Tablodaki son sütun bu anahtarın anlamını gösterir. `?` son eki alanın atlanabileceğini belirtir. Bu işaret JSON anahtarına eklenmez. **Yönetici** tüm işlemlere yetkilidir. Rol sütununda ayrıca izin verilen rol yer alır. Yalnız yöneticinin yapabileceği işlemler ayrıca belirtilmiştir.

|Yol|Ek rol|Gövde alanları|SQL yordamı ve sonuç kimliği|
|---|---|---|---|
|/students|Operasyon|number, firstName, lastName, birthDate, phone?, id?, version?|usp_Student · öğrenci|
|/blocks|Operasyon|code, name, id?|usp_Block · bina|
|/rooms|Operasyon|blockId, number, enabled?, id?, version?|usp_Room · oda|
|/beds|Operasyon|roomId, code, enabled?, id?, version?|usp_Bed · yatak|
|/staff|Yalnız yönetici|code, name, id?|usp_Staff · personel|
|/duties|Yalnız yönetici|name, id?|usp_Duty · görev tanımı|
|/assignments|Yalnız yönetici|staffId, dutyId, startAt, endAt|usp_Assign · görev ataması|
|/check-in|Operasyon|studentId, bedId|usp_CheckIn · konaklama|
|/transfer|Operasyon|placementId, bedId|usp_TransferBed · yeni yerleştirme|
|/check-out|Operasyon|stayId, confirmDebt?|usp_CheckOut · kapanan konaklama|
|/charges|Muhasebe|stayId, feeTypeId, period, dueDate, amount|usp_Charge · tahakkuk|
|/payments|Muhasebe|chargeId, amount, requestKey|usp_Payment · makbuz|
|/reverse|Muhasebe|paymentId, reason|usp_Reverse · iptal kaydı|
|/leaves|Operasyon|stayId, startAt, endAt, reason|usp_Leave · izin taslağı|
|/decide|Operasyon|id, status, version|usp_Decide · izin|
|/delete-draft|Operasyon|id|usp_DeleteLeaveDraft · silinen taslak|
|/gate|Operasyon|stayId, direction|usp_Gate · geçiş|

## Alanlar ve eşzamanlı düzenleme

- Kimlikler pozitif tamsayıdır. Öğrenci ve oda numarası ile kodlar metindir. Böylece baştaki sıfırlar korunur. Öğrenci numarası en çok 20, ad ve soyad ayrı ayrı 60, telefon 24 karakterdir. Personel kodu 20, adı 100 karakterdir. Bina, oda ve yatak kodu 12, bina ve görev adı 80 karakterle sınırlıdır. Gerekçe en çok 240 karakterdir.
- Tanım eklerken `id` verilmez. Düzenleme çağrısı tüm düzenlenebilir alanları ve mevcut `id` değerini içerir. Öğrenci, oda ve yatak düzenlemelerinde son okumadaki sekiz baytlık `version` değeri Base64 metni olarak zorunludur. İzin kararında da güncel sürüm gerekir. Oda ve yatak için `enabled` varsayılanı `true` değeridir.
- `birthDate`, `period` ve `dueDate` alanları ISO takvim günüdür. Örneğin Eylül 2026 için `period` değeri `2026-09-01` olmalıdır. Vade bu tarihten önce olamaz. Doğum günü 1900 yılından itibaren ve bugünden önce olmalıdır.
- `startAt` ve `endAt` İstanbul yerel saatindedir. Örnek değer `2026-10-14T12:30:00` biçimindedir. Saat dilimi eki kullanılmaz. Bitiş, başlangıçtan sonra olmalıdır. Dönemler milisaniye duyarlılığıyla başlangıcı içerir ve bitişi dışarıda bırakır.
- İzin `Taslak` olarak açılır. `status` alanı geçerli geçişe göre `Bekliyor`, `Onaylandı`, `Reddedildi` veya `İptal` olur. `direction` ilk harekette `Çıkış`, ardından sırayla `Giriş` ve `Çıkış` olur.
- Yatak değişiminde `placementId` öğrencinin açık atamasını, `bedId` hedef yatağı gösterir. Kesin ayrılışta `confirmDebt` varsayılan olarak `false` değerini alır. Borç ancak kullanıcı onayından sonra `true` ile kabul edilir. Ayrılış, mevcut borcu silmez.

## Tahsilat ve güvenli tekrar

`amount` en az 0,01 ve en çok 9.999.999.999,99 TL olabilir. JSON sayı değerinde nokta, metin değerinde nokta veya virgül kullanılabilir. Örneğin `12.50` ve `"12,50"` aynı tutardır. Arap ve Doğu Arap rakamlarıyla yazılmış metinler de dönüştürülür. Binlik ayırıcı, bilimsel gösterim ve ikiden fazla ondalık basamak reddedilir.

`POST /api/payments` çağrısında seçilen tahakkukun gerçek kimliğini ve işlem başına bir kez üretilen UUID'yi kullanın. Örnek gövde şöyledir.

```json
{
  "chargeId": 42,
  "amount": "300,25",
  "requestKey": "32495780-934c-441c-8971-3556c503d19e"
}
```

Yanıt alınamadan bağlantı kesilirse aynı tahakkuk, tutar ve anahtarla yeniden gönderin. İlk işlem tamamlandıysa aynı makbuzun kimliği döner. Farklı bir tahsilat için yeni anahtar üretin. İptal işleminde özgün makbuz kimliği ve gerekçe kullanılır.

## Hata yanıtı

`ProblemDetails` içinde `title` kullanıcıya gösterilecek Türkçe açıklama, `code` hata türü, `traceId` teşhis kimliğidir. HTTP 400 alan, biçim veya tutar hatasını, 401 oturum gereksinimini, 403 yetki veya CSRF sorununu, 404 eksik kaydı, 409 çakışmayı, 503 veritabanı erişim sorununu gösterir. `stale` durumunda güncel sürümü yeniden okuyun. `bed_taken` durumunda öğrenciyi koruyup uygun yatakları yenileyin. `debt` durumunda borcu gösterip onay isteyin. `request_key` durumunda önceki isteği inceleyin.

`src/api/Writes.cs` içindeki `MapWrites` uç ve rol eşleştirmesini yapar. `WriteService` alanları denetler ve Dapper üzerinden sabit adlı saklı yordamı türü belirlenmiş parametrelerle çağırır. `Db.OpenAsync` proje sahipliğini doğrular ve uygulama kullanıcısına geçer. İşlemi SQL yordamı yönetir. İstemci başarıyı ancak sunucu yanıtıyla bildirir.
