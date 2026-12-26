# Genişletme için mantıksal tasarım

> Tarihsel kayıt. Sayılar ilgili aşamanın verileridir. Son teslim için [doğrulanmış kataloğa](catalog-current-tr.md) bakın.

Bu belge ileri geçişlerden önceki tasarım kararlarını ve sınanacak koşulları kaydeder. Uygulanan fiziksel alanlar [modelde](model.json), gerçekleşen deneyler depodaki `docs/PROGRESS.md` dosyasında izlenir. Ders kapsamındaki yerleşim, tahsilat, izin, personel ve raporlama korunur. Öğrenci portalı, programlar, bildirimler ve hizmet yönetimi proje genişletmeleridir.

## Bağımlılıklar ve bütünlük

| İlişki ve belirleyici | Bağlantı ve tekillik | Kural ve deney |
|---|---|---|
| Konaklama ve aktif yerleşim | Stay.Id → StudentId, açık Placement → Bed → Room → Block | H02 işlem yapan hesap, yetki, öğrenci, konaklama, atama, yatak, iki bakiye ve sıralı izin kimlikleri ile sürümlerini kilit altında karşılaştırır. Aynı sayıda farklı izin de eski onayı geçersiz kılar. |
| Ödeme isteği | RequestKey → AccountId, ChargeId, Amount, Mode, açılış ve sonuç zamanları | H03 bir hesabın tek açık isteği olabilir. Makbuz Payment.RequestKey üzerinden bulunur. Aynı anahtar ve içerik tek sonuç verir. Onaydan sonraki eşit tutarlı yeni taksit ayrı anahtar alır. PAY1 yalnız kurgu hedefinde denenir. |
| İzin geçmişi ve tahakkuk | Olay kimliği → talep, karar, zaman ve hesap. Charge.Id → düzenleme zamanı | M05 zaman ve olay numarasıyla son doğrulanabilir kararı bul. Bilinmeyen eski kararları ve düzenleme anlarını tahmin etme. Ücret, ödeme ve ters kayıt kendi kesim zamanlarında değerlendirilir. |
| Kurulum günlüğü | Küme ve sürüm → uygulanma anı | M08 öğrenci numarası ve bina kodu doğal düzenleme alanlarıdır. DB1 boş hedefi, dolu yükseltmeyi ve tekrar kurulumu ayrı ayrı sınar. |
| Hesap ve yetki | Hesap → tek personel veya öğrenci. Atama olayı → hesap, bina, yetki, zaman, işlemi yapan | AUTH1–3 oturum doğrulaması ve işlem içi denetim aynı etkin kimliği gerektirir. Aynı binada çok müdür olabilir. Yerel izin ve taşıma yetkileri bağımsız ve başlangıçta kapalıdır. Son genel müdür korunur. |
| Kayıt uygunluğu | Uygunluk → öğrenci, hedef bina, tanımlayan hesap, kullanım durumu | REG1 aktif uygunluk yalnız hedef binada kullanılır. Yeni Stay ve Placement tek işlemde açılır. Yatak kullanım dışı kalırken eski bağlantıları korunur. |
| Değişiklik isteği | İstek → kaynak Placement, hedef Bed, gerekçe, durum ve karar | REQ1 bir yerleşime tek açık istek. TX1 onayla devir aynı işlemde, eski bitiş yeni başlangıçla aynı. Yarışta bir kazanan olur. |
| Özel başvuru ve yanıt | Başvuru → sahibi, tür, kategori, konu ve içerik. Yanıt → başvuru, hesap, zaman, içerik | SVC1 kapsam yalnız sahibi ve genel müdür. Bildirim önizlemesi özel içeriği taşımaz. |
| İnternet hakkı | Hak → Stay, koşul kabulü ve durum. İşlem → hak, karar, hesap ve zaman | SVC1 konaklama başına bir etkin hak. Kesin ayrılışta sona erer. Yerel kayıt gerçek ağ bağlantısı kurmaz. |
| Program, hedef ve başvuru | Program → organizatör, zaman, kapasite, görsel. Hedef (program, bina). (Program, öğrenci) → başvuru | EVT1 açık dönem, hedef ve kontenjan işlem içinde sınanır. Onaylı sayısı kayıtlardan türetilir. Zamanında geri çekme yeri açar. |
| Bildirim | Bildirim → alıcı hesap, tür, ilgili kayıt, tarih ve okuma zamanı | Başarı bildirimi yazmayla aynı işlemde olmalıdır. Yetki değişince bağlantının hedefi yeniden denetlenir. |

## İşlem ve kapsam sınırları

- 3NF için öğrenci adı, açık yatak, bakiye ve toplamlar alt tablolara kopyalanmaz. Bir kişi için eski ve etkin konaklama ayrı anahtarla tutulur. Tarihsel bina ilgili andaki yerleşimden bulunur. Çok değerli bina hedefi ayrı bağ tablosudur.
- Her tablo kendi ileri geçişinde oluşturulur. FK, tekillik, CHECK ve sürüm kuralları ilişkiyi kullanan ilk hizmetten önce denetlenir. Geçiş sırası 26 yayımlanmış satırın sonuna eklenir. Günlük boşluğu veya özet farkı durumunda çalıştırma durur.
- Doğrudan tablo yazımı uygulamaya kapalıdır. Yordam dış işlemi reddeder. Tek işlem sahibi yazma kilidini alır, etkin hesabı ve kapsamı tekrar okur, sürümleri karşılaştırır ve değişiklikleri birlikte kaydeder. Hata tüm bağlı yazmaları geri alır.
- Genel müdür tüm yurtta çalışır. Bina müdürüne yalnız atanmış bina ve gerekli asgari bilgiler döner. Borçlu ayrılış mali ayrıntı verilmeden genel müdüre yönlendirilir. Öğrenci kişisel geçmişini okuyabilir. Yeni hizmetlerde etkin konaklama ve hedef koşulu aranır. Kapsam filtresi arama, toplam ve sayfalamadan önce uygulanır.
- Eski yönetici kimliği ve parola özeti korunur. Operasyon ve Muhasebe geçmişte kalır. Bir atama yapılmadan yeni yetki verilmez. Tarihsel satırların kimlikleri, örnek hesapların parolaları ve eski makbuzlar yükseltme sırasında değiştirilmez.
