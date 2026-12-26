# Kavramsal model ve kararlar

Bir yurtta birden çok bina bulunur. Bina → oda → yatak zincirinin her basamağında çocuk kaydın tek zorunlu üstü, üst kaydın sıfır veya daha çok çocuğu vardır. Öğrenci → konaklama → yerleştirme ve yatak → yerleştirme aynı örüntüyü izler. Kayıt tek başına yeterlidir. Konaklama açma ve ilk yatak atama tek işlemdir. Bir konaklamanın pek çok izni, hareketi ve tahakkuku olabilir. Her tahakkukun tek türü, sıfır veya daha fazla ödemesi vardır. Bir ödemeye en çok bir iptal bağlanır. Personel ile görev çoktan çoğadır. StaffDuty.AssignmentId bir görevlendirmeyi sıfır veya daha çok vardiyaya bağlar. Bitiş anı bir sonraki vardiyanın başlangıcı olabilir. Personelin hesabı isteğe bağlı ve tektir. Sistem işlemlerinin izinde hesap boş olabilir. Ayrıntılar er.mmd ve dictionary-tr.md içinde yer alır.

## Değişmezler

- İstanbul yerel zamanı, milisaniye çözünürlüğü ve SQL Server Turkey Standard Time kullanılır. API zaman girdileri yerel duvar saatidir. Tarihler gün, tutarlar TL ve kuruştur. Türkçe Unicode karşılaştırmaları Turkish_100_CI_AS ile büyük/küçük harfe duyarsız, aksana duyarlıdır.
- Tüm dönemler [başlangıç, bitiş) biçimindedir. Boş bitiş sonsuzdur. İki başlangıç karşı bitişten küçükse çakışma vardır. Aynı öğrenci, konaklama, yatak veya personel için ilgili dönemlerde geçmiş dahil çakışma yasaktır. Eşit sınır geçerli bir devir anıdır.
- Fiziksel kapasite dolu, boş ve bakımda olan yatakların toplamıdır. Açık yerleştirme varsa doludur. Dolu yer kapatılamaz. Rezervasyon yoktur. Şimdi giriş yapılır, devirde aynı an kullanılır, çıkış her iki kaydı kapatır. Yeni konaklama yeni kimlik alır.
- Dönem konaklamanın başladığı aydan önce olamaz. Ayrılma ayından sonraki dönemler yasaktır. İleri aylar açılmaz. Kısmi ödeme bakiyeyi aşamaz. Tekrar anahtarı aynı tahakkuk ve tutarda önceki makbuzu döndürür. Tam iptal gerekçelidir. Borçlu çıkış onay gerektirir, alacak korunur.
- Taslak → Bekliyor → Onaylandı veya Reddedildi. Taslak, Bekliyor ve Onaylandı durumlarından İptal mümkün. Sadece taslak fiziksel silinir. Onaylı izinler çakışamaz. Çıkışta taslak, bekleyen ve süresi dolmamış onaylı izinler iptal edilir. Geçmiş kararlar korunur.
- İlk durum içeride, ilk kapı hareketi Çıkış, sonraki Giriş olmalıdır. Zaman kesin artar. İzin ve fiziksel geçiş farklı olgulardır. Geçiş yatağı serbest bırakmaz.
- Yönetici arayüzde Yurt Müdürü olarak görünür. Bina müdürü tek binanın sakinlerini ve odalarını görür. Öğrenci kimliği oturumdaki hesap bağından çözülür. Parola özeti yanıt veya işlem izine taşınmaz.
- İzin ve aynı binada yer değişikliği iki ayrı yetkidir. Yeni bina atamasında ikisi de açıktır. Yurt müdürü bunları ayrı ayrı geri alabilir. Binalar arası kararı yalnız yurt müdürü verir. Yetki veya parola değişikliği önceki oturumu geçersiz kılar.
- Borçlu öğrencinin ayrılışı yerel müdürce yönetime iletilir. Yönetici güncel önizleme ve borç onayıyla tamamlar. İnternet erişimi kapanır. Yerleşim ve mali geçmiş korunur.
- Etkinlikte hedef bina ProgramAudience ile, kişi başvurusu ProgramApplication ile ilişkilidir. Tekil program ve öğrenci çifti ikinci başvuruyu önler. Kontenjan onayla tüketilir. Süresinde geri çekilen onaylı başvuru yer açar.
- Özel başvuru ve yanıtlar yalnız öğrenci ve yurt müdürü arasında kalır. Bildirim alıcısı istek gövdesinden seçilemez.
- Bir yazma yordamı tek işlem sahibidir. Dış işlem reddedilir. Bu yurt ölçeğinde işlem kapsamlı tek yazma kilidi, kısa ve sıralı kontrol/yazma için seçilmiştir. Çok yüksek eşzamanlı iş yükünde darboğaz oluşturabilir. Tetikleyiciler çoklu satırları da denetler. Uygulama doğrudan tablo yazamaz.

## Normalleştirme örneği

İlk taslakta öğrenci numarası, adı, yatak, oda, bina ve tekrarlanan ödeme listesi tek satırdaydı. 1NF için listeyi makbuz başına tek atomik tutara ayırdık. Yerleştirme geçmişinde (StayId, StartAt) ve (BedId, StartAt) aday anahtardır. StayId → StudentId ve BedId → RoomId bileşik anahtarların parçalarına bağımlıdır. 2NF için öğrenci bağlantısı Stay, oda bağlantısı Bed tablosunda tutulur. Sadece yapay Id eklemek bu bağımlılıkları çözmez.

3NF için BedId → RoomId → BlockId → bina adı zincirini ayırdık. RoomId odanın, BlockId binanın anahtarıdır. (BlockId, Number) odayı, (RoomId, Code) yatağı belirler. Böylece bina yatak olmadan eklenebilir, ad değişikliği tek satırda yapılır ve son yerleştirme silinse bile bina bilgisi kaybolmaz. Her ayrımın ortak alanı üst ilişkinin anahtarıdır. FK ve anahtar eşleştirmesiyle iç birleşim tek karşılık bulur ve ayrım kayıpsızdır. İsteğe bağlı alt kayıtları olmayan üstleri görmek için sol birleşim kullanılır. Ödeme tutarı RequestKey ile de belirlenir. Bakiye, kapasite ve doluluk saklanmadan türetilir.

## Normalleştirme ve kapsam

Oda numarası bina içinde, yatak kodu oda içinde anlamlıdır. Öğrenci numarası kimliği belirler. Öğrenciye ait kişisel alanlar yerleştirme veya ücrete kopyalanmaz. Stay konaklama dönemini, Placement o dönemin yatak aralıklarını tutar. Bir yatak devri konaklama kimliğini değiştirmez.

Programın başlığı ve kapasitesi ProgramId ile belirlenir. Öğrenciye ait sonuç program ve öğrenci çiftine bağlıdır. Bina hedefleri ve görsel ayrı tablolardadır. Benzer biçimde ServiceTicket başvuru sahibini, TicketReply bir yanıtı, InternetEvent tek bir durum değişimini saklar. Böylece çok değerli alanlar ve aday anahtarın bir bölümüne bağımlı tekrarlar önlenir. Hesap geçmişindeki eski kapsam, güncel hesaptan türetilemeyen zamana bağlı bir olgudur.
