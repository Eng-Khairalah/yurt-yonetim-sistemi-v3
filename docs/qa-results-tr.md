# YYS V3 · Yerel doğrulama sonuçları

> Tarihsel kayıt. Sayılar ilgili aşamanın verileridir. Son teslim için [doğrulanmış kataloğa](catalog-current-tr.md) bakın.

[Bulgu ve yetki matrisi](qa-tr.md) · [Veritabanı eki](qa-schema-tr.md) · [Senaryo eşlemesi ve TestSprite yönergesi](qa-verification-tr.md)

[0111 tam koşumu](tests-tr.md) · 227 başarılı, 0 hata, 0 atlanan. [İkinci inceleme](manual-review-phase-2-progress.md)

[0106 sonuçları ve tekrar açıklaması](tests-tr.md) · 225 başarılı, 0 açık hata, 0 atlanan.

## Önceki inceleme

Uygulama değişiklikleri aea4e31, sınama ve belge düzeltmeleri 4c7a3b3 dahil geliştirme dalında doğrulandı. BUG-01–BUG-22 için hedefli yerel kontroller tamamlandı. Harici TestSprite çalıştırılmadı.

## Koşumlar

| Aşama | Yerel kayıt dizini | İlk sonuç | Sonraki denetim |
|---|---|---|---|
| Sözleşme, derleme, birim, yükseltme | run-6f2cfc05e327 | OpenAPI 92, Vitest 30/30, .NET ve React derlemeleri, lint, temiz kurulum, tekrar, tarihsel geçiş ve katalog kontrolleri geçti | İlk SQL dizisi eski telefon örneğinde durdu |
| SQL | run-617e21cd35c6 | Tam SQL aşaması geçti | Geçersiz telefon 51004, geçerli telefon ve satır sürümü, kabulün geri alınması, TX02, FIN01 ve çevrim dışı API doğrulandı |
| Rapor | run-82515d82e6cc | 1/1 | Q01–Q12 küçük veri kümesi ve tarayıcı karşılaştırması |
| API | run-8aa3690c1118 | 18/18 | Oturum, SQL hataları, kuruş doğruluğu, işlem ve rapor yanıtları |
| Chrome | run-60507ec83367 | 20/21 | UI06 aynı veritabanında 1/1 geçti. browser.sql ve payment-browser.sql geçti |
| Chrome regresyon | run-cc57f88776c4 | 107/109 | M14 ve H04 aynı veritabanında 2/2 geçti. move-rollback.sql ile TX1 geçti |

Toplam 30 birim, 18 API ve 131 tarayıcı sınaması aşamalı olarak geçti. SQL senaryoları bu sayılara dahil değildir. İlk çalıştırmaların hata günlükleri korunmuştur. Başarılı aşamalar baştan tekrarlanmadı. Son düzeltmelerin ardından tek bir kesintisiz tam koşum yapılmadı.

### İlk koşumda görülen farklar

- 0091 üç rakamlı telefonu reddetti. skip-identical.sql içindeki 000 değeri ret örneği olarak korundu. Başarılı güncelleme için geçerli bir sentetik numara kullanıldı. Hata sonrası açık işlem ve sürüm değişikliği denetlendi.
- UI06 yalnız bekleyen durum metnini bekliyordu. Sınama artık sunucunun zamanını ve izin bitişini karşılaştırıp hem API işaretini hem tam hücre metnini doğruluyor.
- M14 eski düz metin makbuz hücresini arıyordu. Makbuz düğmesiyle işlem yapıldı. İptal edilen makbuzun durumu, tek ters kayıt ve geri yüklenen bakiye doğrulandı.
- H04 bina müdürünün yatak oluşturmasını varsayıyordu. Bu eylemin görünmediği denetlendi. Dolu bir ayrılış formu açıkken atama değiştirildi. Eski oturumun 401 aldığı, formun kapandığı ve yeniden girişte önceki bina verilerinin görünmediği doğrulandı.

## Görsel kanıt ve dağıtım

Görüntüler yalnız sentetik sınama hedeflerinden alındı. Yerel .local dizinindeki run-60507ec83367/ui klasöründe 10 masaüstü ve mobil görüntü, portal-qa-mOUyCK klasöründe odalar.png, bina-a.png, bina-b.png ve ogrenci.png bulunur. A binasındaki örnek öğrenci B binasının arama sonucunda ve API yanıtında görünmedi. Görseller, ham denetim paketi ve hesap dosyaları depoya eklenmedi.

Gösterim veritabanı önce COPY_ONLY ve CHECKSUM ile yedeklendi. RESTORE VERIFYONLY başarılı oldu. 74 geçişten 91 geçişe yükseltildi. Release derlemesi sıfır hata ve uyarıyla tamamlandı. Yerel hesap dosyasının özeti değişmedi. localhost:5273 üzerinde hazır olma denetimi, 92 HTTP işlemi, ana HTML ile dist eşitliği ve JS/CSS erişimi doğrulandı.

## Sınırlar

Vite küçültülmüş bir paketin 500 kB sınırını aştığını bildirdi. Üretim derlemesi başarılı oldu. Tarayıcı gözlemleri Chrome ile sınırlıdır. Fiziksel yazıcı, başka tarayıcı motorları ve harici TestSprite sonucu için bu çalışma kanıt oluşturmaz. İlk akademik teslim dosyaları değiştirilmedi.
