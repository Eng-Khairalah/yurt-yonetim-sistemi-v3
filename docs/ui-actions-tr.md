# Arayüz işlemleri ve kabul ölçütleri

Y yurt müdürünü, B bina müdürünü, Ö öğrenciyi gösterir. Yönetim sayfaları Y kapsamındadır. B ve Ö kendi başlangıç yollarına döner. [İşlem kanıtları](write-coverage-tr.md) sunucu ve tarayıcı denetimlerini eşler.

| Ekran | Rol | Beklenen davranış | Sınama |
|---|---|---|---|
| Binalar → Odalar → Ekle | Y | Seçili bina ve oda korunur. Bakımdaki yatak seçilemez. | buildings |
| Kullanıcılar → Yetki | Y | Yeni atamada izin ve bina içi taşıma açıktır. Bağımsız olarak kapatılabilir. Eski oturum sona erer. | account-ui, reassignment |
| Binam, Öğrenciler, Yerleştirmeler | B | Özetten yetkili sayfaya geçilir. Dizin kişi ayrıntısını, etkin yerleşim sayfası yatak ve ayrılış işlemlerini açar. | portal-home, authority |
| Personel ve Görevler | Y, B | Y görevlendirme tanımlar. B yalnız yetkili binada görevlendirme içinde vardiya düzenler. | block-shifts |
| Programı aç | Y | Başvuru sayıları ve adaylar program ayrıntısında incelenir. | program-ui |
| Bildirimler | Y, B, Ö | Okuma kaydedilince etkin kutu güncellenir. Okunan kayıt geçmişte kalır. | phase2-notices |
| Binam → Öğrenci Kabulü | B | Yalnız bu binaya yönlendirilen öğrenci ve uygun yatak seçilir. | admission-ui |
| Odalar ve Yataklar | B | Kendi binasında boş yatak gerekçeyle kaldırılır. | bed-ui |
| İzin ve taşıma kararları | Y, yetkili B | Yerel yetki başka binaya genişlemez. | portal-leaves, moves |
| Ücretlerim | Ö | Kendi tahakkuku, demo ödeme ve makbuz görünür. | student-payment-ui |
| Programlar ve Başvurularım | Ö | Kapsama uygun program açılır, başvuru sonucu izlenir. | program-ui |
| Özel başvuru ve internet | Ö, Y | Yalnız sahibi ve yönetim geçmişi görür. | ticket-ui, internet-ui |
| Hesabım | Y, B, Ö | Kişisel parola değişimi önceki oturumları kapatır. | own-password |
| Menü ve bildirimler | Y, B, Ö | Menü yalnız yetkili yolları gösterir. Okunma işlemi kişiseldir. | portal-layout, portal-leaves |

Ekran yolları doğrudan tarayıcıda açılır. HTTP çağrılarına `/api` ön eki gelir. Alanlar ve yanıt biçimleri [okuma](reads-tr.md) ve [yazma](writes-tr.md) sözleşmelerinde tanımlıdır. Genel denetimlerde `src/web/src/main.tsx` ve `shared.tsx`, ekranlarda `Dashboard.tsx`, `Directory.tsx` ve `Operations.tsx`, kaydetme adımlarında `Workflow.tsx` esas alınır.

## Bina ve öğrenci yolları

Öğrenciler listesinden ad bağlantısıyla ayrıntıyı açın. Yerleştirmeler ekranında Yatak değiştir yalnız bina içinde doğrudan işlem yapar. Taşıma iste talep açar. Öğrenci Oda / Yatak Değişikliği ekranında türü, gerekiyorsa binayı, odayı ve boş yatağı seçip hedefi kontrol eder. Gerekçe zorunludur.

Ödemeler ekranında ad, numara veya yatak arayın. Raporlar görünen sayfanın öğrenci ve görev satırlarını CSV olarak verir. Personel güncel ve yaklaşan görevleri, Görevler vardiya işlemlerini gösterir. İnternet Yönetimi deneme hizmetini, Şikâyet ve Öneriler paylaşılmış yerel kayıtları yönetir. Hesabım menünün sonundadır.

## Oturum ve üst menü

| Denetim veya kısayol | Yetki | Beklenen sonuç | Test |
|---|---|---|---|
| Sayfayı aç, doğrudan bir ayrıntı bağlantısına git, yenile | Herkes | `GET /identity` oturumu denetler. Oturum yoksa giriş formu görünür. Oturum varsa istenen sayfa açılır. | API01, UI03 |
| Kullanıcı adı, Parola, Parolayı göster veya gizle | Konuk | Görünürlük düğmesi metni değiştirmeden parola alanının görünümünü değiştirir. Boş alanla gönderim engellenir. | API01, UI05 |
| Giriş yap veya Enter | Konuk | `GET /csrf` ile alınan belirteç `POST /login` çağrısına eklenir. Başarısızlıkta hata, başarıda yetkili çalışma alanı açılır. | API01, UI01 |
| YYS ana sayfa, Genel Bakış | Y | `/` açılır. Uzun sayfalarda ve tablolarda üst menü görünür kalır. | UI03 |
| Öğrenciler, Odalar, Ödemeler | Y | Sırasıyla `/ogrenciler`, `/odalar`, `/odemeler` açılır. Ayrıntıda üst bölümün seçimi korunur. | UI02, UI03 |
| Menü → Yerleştirmeler, İzinler, Giriş Çıkış | Y | `/yerlestirmeler`, `/izinler`, `/giris-cikis` yolları açılır. Etkin sayfa işaretlenir. | UI03 |
| Menü → Personel ve Görevler, Raporlar | Y | `/personel` veya `/raporlar` açılır. Dar ekranda çekmece kullanılır. | UI03, UI05 |
| Telefonda Menü, bölüm bağlantıları, Kapat veya Esc | Y | Çekmece açılır, dokunma veya klavyeyle bölüm seçilir. Kapatınca önceki odağa dönülür. | UI03, UI05 |
| Hesap, mobil menüde hesap bilgisi, Çıkış yap | Y | Ad ve rol görünür. `POST /logout` oturumu kapatır. Sonraki korumalı istekte 401 beklenir. | API01, UI04 |
| Ara, Ctrl+K veya Cmd+K | Y | Komut penceresinde sayfalar ve yetkili işlemler görünür. Ad, numara veya oda için `POST /students/search` ve `POST /rooms/search` yapılır. Arama metni URL'ye eklenmez. | UI02, UI04 |
| Genel arama, hızlı yazma, ↑ ve ↓, Enter veya sonuç düğmesi | Y | Son sorgunun sonuçları kullanılır. Seçilen öğrenci, oda, sayfa veya yetkili form açılır. Sonuç yoksa düzeltme önerilir. | UI04 |
| Hızlı İşlemler → Yeni öğrenci | Y | Boş öğrenci formu açılır. Açık profilden kimlik kopyalanmaz. | UI04 |
| Hızlı İşlemler → Yatak ata, Oda değiştir, İzin talebi oluştur | Y | İlgili form açılır. Profildeki öğrenci önceden seçilir. Formu açmak iş kaydı oluşturmaz. | UI04, UI06 |
| Hızlı İşlemler → Ödeme al | Y | Profildeki öğrenciyle veya öğrenci seçimiyle tahsilat başlatılır. Onay öncesi makbuz oluşmaz. | UI04, UI06 |
| Menü dışına tıkla, Esc, Kapat, Geri, İleri | Y | Açılır menü kapanır. İletişim kutusunun odağı arka sayfaya kaçmaz. Geçmişteki sayfa ve liste konumu geri çağrılır. | UI01, UI03, UI05 |
| Tekrar dene | Y | Hatalı okuma yeniden istenir. Güncel olmayan veya alınamayan veri, sıfır sonuçtan ayırt edilir. | API01, UI01, UI04 |

## Genel Bakış

Özet değerleri `GET /dashboard`, yataklar `GET /beds` ve ortak kayıtlar `GET /data` çağrılarından gelir. Karşılaştırmada aynı ana ait kayıtlar kullanılmalıdır. Yeni bir işlemden sonra ilgili listeler ve toplamlar yenilenmelidir.

| Bağlantı | Yetki | Beklenen sonuç | Test |
|---|---|---|---|
| Yurtta kalan | Y | `/ogrenciler?filter=active` açılır. Toplam açık konaklama sayısıyla eşleşir. | UI06, REP01 |
| Boş yatak | Y | `/odalar?filter=available` açılır. Tüm sayfalardaki Boş sütununun toplamı kart değerini verir. Oda sayısı farklı olabilir. | UI06, REP01 |
| Vadesi geçen tutar | Y | `/odemeler?filter=overdue` açılır. Bakiye toplamı kart tutarına, kayıt sayısı açık tahakkuk sayısına eşittir. Vade günü gecikmeye dahil edilmez. | UI06, FIN01 |
| Bekleyen izinler, İzin talepleri → Y | Y | `/izinler?filter=pending` yalnız Bekliyor durumundakileri gösterir. Devam eden onaylı izin sayısı ayrı hesaplanır. | UI06, LV01 |
| Yatak doluluğu → Odalar | Y | Filtresiz oda listesi açılır. Bina çubuklarında kullanılan payda hizmete açık yatak sayısıdır. | REP01, UI03 |
| İzin talebindeki öğrenci, son hareketlerde öğrenci veya Profili aç | Y | `/ogrenciler/{id}` bağlantısı ilgili kişinin geçmişini açar. | UI03, LV01 |
| Son giriş ve çıkışlar → Hareketler | Y | Tüm kapı kayıtları `/giris-cikis` sayfasında gösterilir. | UI03, LV01 |

## Öğrenci ve oda dizinleri

| Denetim | Yetki | Beklenen sonuç | Test |
|---|---|---|---|
| Öğrenci ara, Bina, Konaklama durumu | Y | Ad, numara veya yatağa göre sunucuda ara. Tüm öğrenciler, Yurtta kalan, Konaklamayan ve Borcu olan seçeneklerini bina ile birleştir. | UI02, UI03 |
| Öğrenci sıralama ölçütü, Artan sırala veya Azalan sırala | Y | Öğrenci no, Ad soyad, Yatak veya Bakiye seçilir. Sıralama bütün eşleşmelere uygulanır. | UI03 |
| Oda ara, Bina, Oda durumu | Y | Bina ve oda koduna göre ara. Tüm odalar, Boş yatağı olan, Öğrenci kalan, Tam dolu veya Kapalı seçilir. | UI02, UI06 |
| Oda sıralama ölçütü, yön düğmesi | Y | Oda kodu, Oda numarası, Kapasite, Dolu yatak veya Boş yatak artan ve azalan sıralanır. | UI03 |
| Sayfa boyutu, Önceki sayfa, Sonraki sayfa | Y | 10, 20, 50, 100 satır seçenekleri ve gerçek sonuç aralığı gösterilir. Sınırdaki yön pasiftir. | UI03, UI05 |
| Sıfırla, ölçüt değişikliği | Y | Arama ve filtreler temizlenir, varsayılan sıralama ve ilk sayfa açılır. Ölçüt değişince sayfa başa döner. | UI03 |
| Öğrenci adı, Profili aç, yatak etiketi, oda kodu, Yatakları gör | Y | Profil veya oda ayrıntısı açılır. Ayrıntıdaki geri bağlantısı kaynak dizine, doğrudan açılışta üst listeye götürür. | UI03 |
| Oda → dolu yataktaki öğrenci → oda → liste | Y | Doğru öğrenci ve oda gösterilir. Geri dönüşte filtre, sıralama, sayfa ve kaydırma konumu korunur. | UI03 |
| Yeni öğrenci, profilde Düzenle | Y | Yeni kayıt veya mevcut sürümle düzenleme formu açılır. | UI01, API01 |
| Yeni bina, bina seçilince veya oda içinde Binayı düzenle | Y | Bina kodu ve adını ekleme veya düzenleme formu açılır. | DB01, UI01 |
| Yeni oda, oda düzenleme simgesi, Odayı düzenle | Y | Bina seçimiyle yeni oda veya mevcut oda sürümüyle düzenleme açılır. | DB01, DB02 |
| Yatak ekle, yatağı düzenle simgesi | Y | Seçili oda ve yatak bilgisi kullanılır. Dolu yatağı ya da sakin bulunan odayı kapatma reddedilmelidir. | DB02, API01 |
| Oda içinde Boş, Dolu, Bakımda etiketleri ve Yatak ata | Tümü, atama Y | Durumlar simge ve yazıyla ayrılır. Boş yatak seçilince atama açılır. Mevcut sakin bağlantısı profile gider. | TX02, UI05 |
| Profilde güncel ve geçmiş yatak etiketleri | Y | İlgili odalar açılır. Konaklamalar, toplam borç, tahakkuklar, ödeme geçmişi, izinler ve fiziksel hareketler öğrenciye aittir. | OUT01, REP01 |
| Öğrenci listesi veya profil → Yatak ata, Oda değiştir | Y | Açık konaklamaya göre uygun form seçili öğrenciyle açılır. | TX01, UI06 |
| Profil → Ücret ekle, Ödeme al, Ödemeyi iptal et | Y | Açık konaklamaya ücret eklenir. Pozitif bakiyede tahsilat, geçerli makbuzda iptal formu açılır. | FIN01, UI06 |
| Profil → İzin talebi oluştur, Hareket ekle, Kesin ayrılış | Y | Açık konaklama kullanılır. Ayrılışta boşalacak yatak, etkilenen izinler ve o konaklamanın borcu gösterilir. | LV01, OUT01 |

## İşlem sayfaları ve tablolar

| Denetim | Yetki | Beklenen sonuç | Test |
|---|---|---|---|
| Listede ara, Öğrenci adı veya numarası, Kayıt filtresi | Y | Ortak listede yazılan metin ve seçilen filtre birlikte uygulanır. Kayıt sayısı ve varsa parasal toplam eşleşmelerin tamamına göre güncellenir. | UI02, UI06 |
| Sütun başlıkları, Sıfırla, Önceki sayfa, Sonraki sayfa | Y | Başlığa tekrar basmak sıralamayı tersine çevirir. Sıfırla arama, filtre ve özel sıralamayı temizler. Sayfa başına en çok 20 kayıt gelir. | UI03, UI05 |
| Öğrenci adı ve numarası, tıklanabilir yatak kodu | Y | İlgili öğrenci veya oda ayrıntısı açılır. Tarayıcıda Geri önceki arama ve sayfaya döner. | UI03 |
| Yerleştirmeler → Aktif atamalar, Kapalı atamalar | Y | Bitişi boş ve dolu satırlar ayrılır. Ad, numara ve yatakla arama yapılır. | DB02, TX01 |
| Yerleştirmeler → Yatak ata, Oda değiştir, satırdaki Ayrılış | Y | Aktif atamada aynı öğrenciyle devir veya kesin ayrılış açılır. Kapanmış atama yeniden değiştirilemez. | TX01, OUT01 |
| Tahakkuklar → Vadesi geçenler, Borcu olanlar, Kısmi ödenenler, Ödenenler | Y | İptal edilmemiş tahsilatın düşüldüğü kalan borç gösterilir. Kısmi ödenmiş ve gecikmiş aynı kayıt iki filtreyle de bulunabilir. | FIN01, UI06 |
| Ücret ekle, Ödeme al, satırda Ödeme al | Y | Satırdan başlatılan tahsilatta öğrenci ve tahakkuk hazır gelir. Bakiyesi sıfır olan satırda işlem sunulmaz. | FIN01, UI06 |
| Ödemeler → Geçerli, İptal edilenler | Y | Makbuzlar durumuna göre ayrılır. Net tutara iptal edilenler katılmaz. İptal tarihi ve nedeni görünür. | FIN01 |
| Geçerli makbuz → İptal et | Y | Özgün ödeme tutarı, kişi ve tarih onaydan önce görünür. Aynı makbuz için ikinci iptal sunulmaz. | FIN01 |
| İzinler → Onay bekleyenler, Şu anda izinli, Taslaklar, Onaylananlar, Reddedilenler, İptal edilenler | Y | Durum veya etkin izin aralığına göre süzülür. Etkinlikte başlangıç dahil, bitiş hariçtir. | LV01, REP01 |
| İzin talebi oluştur, Onaya gönder, Taslağı sil | Y | Talep taslak olarak başlar. Onaya gönderme ve fiziksel silme yalnız taslakta sunulur. | LV01, TR01 |
| Bekleyen karar → Onayla, Reddet, İptal et. Onaylı izin → İptal et | Y | Geçerli sonraki durum onay penceresinde görünür. Sonuçlanan ret ve iptal kayıtları saklanır. | LV01, TR01 |
| Giriş Çıkış → Girişler, Çıkışlar | Y | Kapı hareketleri yöne göre süzülür. Öğrenci bağlantısından geçmişe gidilir. | LV01 |
| Geçiş kaydet | Y | Öğrenci seçilir. Son hareket ve sıradaki geçiş yönü önceden gösterilir. | LV01 |
| Personel → Ad veya sicil numarası, Ataması olmayanlar, Görev atananlar | Y | Atama sayısı sıfır olan çalışanlar da görülebilir. | HR01, REP01 |
| Görev çizelgesi → Devam eden, Tamamlanan, Yaklaşan | Y | Personel ile görevin başlangıç ve bitişi İstanbul yerel saatinde değerlendirilir. | HR01 |
| Görev tanımları, Personel ekle, Görev tanımla, satırda Düzenle | Liste Tümü, değişiklik Y | Personel bilgisi ve görev adı ayrı kaydedilir. | HR01, API01 |
| Görev ata, personel satırında Görev ata | Y | Personel satırından açıldığında çalışan hazır gelir. Çakışan saat aralığı reddedilir. | HR01 |

## Kayıt ve onay pencereleri

Bu bölümdeki yolların tümü POST kullanır. Rolü uygun olmayan kullanıcı aynı isteği doğrudan gönderdiğinde 403 beklenir. Kullanıcı alanları değiştirirken oluşan arama ve profil okumaları iş verisi yazmamalıdır.

| Denetim veya alan | Yetki | Beklenen sonuç ve uç | Test |
|---|---|---|---|
| Öğrenci ara, sonuç, ↑ ve ↓, Enter, Önceki, Sonraki, Değiştir | İlgili formun rolü | Altışar sonuçtan seçilir. Atama açık konaklaması olmayanları, ödeme borçluları, diğer işlemler sakinleri arar. Seçilen öğrencinin profili yeniden okunur. Değiştir seçimi kaldırır. | UI01, UI04 |
| Öğrenci numarası, Ad, Soyad, Doğum günü, ayı ve yılı, Telefon, Öğrenciyi kaydet | Y | `/students` geçmişteki geçerli doğum tarihini kabul eder. Yıl doğrudan seçilebilir. Telefon isteğe bağlıdır. Tekrarlanan numara reddedilir. | DB01, UI02 |
| Bina kodu, Bina adı, Binayı kaydet | Y | `/blocks` tekil kodlu binayı kaydeder. | DB01 |
| Bina, Oda numarası, Hizmete açık, Odayı kaydet | Y | `/rooms` aynı binadaki ikinci eş numarayı reddeder. Kapalı odanın kaldırılmamış yatakları bakımda sayılır. | DB01, DB02 |
| Oda, Yatak kodu, Hizmete açık, Yatağı kaydet | Y | `/beds` seçilen odanın yatağını kaydeder. Oda verilmişse sabit gelir, oda seçimi gerektiğinde Oda ara listeyi daraltır. | DB01, DB02 |
| Değişiklikleri kaydet | İlgili formun rolü | İlgili ekleme yolu kimlikle çağrılır. Öğrenci, oda ve yatak düzenlenirken eski satır sürümü 409 döndürür. | API01, UI01 |
| Bina, Oda, Yatak ara, Boş yatak düğmesi | Y | Oda listesi binaya göre değişir. Boş yatak seçilince Mevcut yatak ile Yeni yatak yan yana görülür. Dolu ve Bakımda seçenekleri pasiftir. | DB02, UI05 |
| Yatak ata, Oda değiştir, Yatakları yenile | Y | `/check-in` konaklama ve atamayı birlikte açar. `/transfer` eski atamayı kapatıp yenisini başlatır. Yarış kaybedilirse öğrenci korunur, yatak seçimi temizlenir. Yenileme başarısızsa tekrar istenebilir. | TX01, TX02, UI06 |
| Borcun korunacağını onayla, Ayrılışı onayla | Y | `/check-out` açık konaklamanın borcu varsa onay gerektirir. Atama kapanır, yatak boşalır, ilgili izinler iptal edilir ve borç tahsilata açık kalır. | OUT01 |
| Ücret türü, Dönem, Son ödeme tarihi, Tutar, Ücret oluştur | Y | `/charges` ayın ilk gününü dönem olarak gönderir. Aynı konaklama, tür ve ay için ikinci tahakkuk reddedilir. | FIN01, DB01 |
| Tahakkuk, Tutar (₺), Ynü al, Ödeme al | Y | Tek açık ücret otomatik seçilir. Ynü al yalnız tutarı doldurur. Kalan borç önceden gösterilir. `/payments` pozitif ve bakiyeyi aşmayan tutarı kaydeder. | FIN01, UI06 |
| Aynı ödemeyi tekrar dene | Y | Bağlantı kesilirse formda öğrenci, tahakkuk ve tutar sabit tutulur. Aynı istek anahtarıyla tekrar gönderim ikinci makbuz oluşturmamalıdır. | UI01, FIN01 |
| İptal gerekçesi, İptali onayla | Y | `/reverse` tüm ödemeyi geri alır, makbuzu korur ve bakiyeyi artırır. | FIN01 |
| Başlangıç, Bitiş, İzin gerekçesi, Taslağı kaydet | Y | `/leaves` bitişi başlangıçtan sonra olan talebi taslak kaydeder. | LV01 |
| Kararı kaydet, Taslağı sil | Y | `/decide` kayıt sürümüyle durum değiştirir, çakışan onay reddedilir. `/delete-draft` yalnız taslağı siler. Her gerçek değişikliğin tek izi beklenir. | TR01, LV01 |
| Geçişi kaydet | Y | `/gate` ilk hareketi Çıkış olarak, sonraki hareketleri dönüşümlü kaydeder. Geçiş zamanı sunucudan gelir. Konaklama kapanmaz. | LV01 |
| Personel kodu, Ad soyad, Personeli kaydet. Görev adı, Görevi kaydet | Y | `/staff` çalışanı, `/duties` görev tanımını oluşturur veya günceller. | HR01 |
| Personel, Görev, Başlangıç, Bitiş, Görev ata | Y | `/assignments` aynı çalışanda çakışmayı engeller. Bitişik süreler kabul edilir. | HR01 |
| Vazgeç, Kapat, Esc, pencere dışına tıklama, sayfadan ayrılma | İlgili formun rolü | Kaydedilmemiş değişikliklerde onay istenir. Gönderim sürerken yeniden gönderim engellenir. Hata odağa gelir, form bilgisi korunur. Başarıdan sonra ilgili listeler yenilenir. | UI01, UI04, UI05 |

## Raporlar

Rapor seçicisini tüm roller kullanabilir. Sonuç tablosunun arama, sıralama ve sayfalama denetimleri ortak listelerle aynıdır. Örnek sorgular kendi dosyalarındaki tarih ve öğrenci parametrelerini kullanır. Canlı göstergeyle karşılaştırmadan önce tarihleri eşitleyin.

| Seçim | Beklenen okuma | Test |
|---|---|---|
| Gün sonu doluluğu, Bina, Gün | `GET /report` seçilen binadaki her oda ve öğrenci toplamını verir. Gelecek gün seçimi engellenir. | REP01 |
| Boş yataklar, Bina, yatak kodu | `GET /availability` güncel boş yatakları verir. Kod oda ayrıntısına gider. | REP01, UI06 |
| Q01 Güncel yerleşim, Q02 Oda kapasitesi, Q03 İşletme kapasitesi dolu odalar | `GET /reports/1`–`3` güncel atama, kapasite ve tam doluluk kayıtlarını açar. | REP01 |
| Q04 Yurtta kalmayan öğrenciler, Q05 Yatak geçmişi | `GET /reports/4` ve `5` açık konaklaması olmayanlar ile 1043 numaralı öğrencinin sıralı geçmişini verir. | REP01, TX01 |
| Q06 Öğrenci bakiyeleri, Q07 Vadesi geçmiş ücretler, Q08 Ödeme istatistikleri | `GET /reports/6`–`8` net bakiye, 15 Ekim 2026 gün sonu gecikmeleri ve Eylül–Ekim 2026 ödeme istatistiklerini döndürür. | REP01, FIN01 |
| Q09 İzinli öğrenciler, Q10 Son geçişler | `GET /reports/9` ve `10` 15 Ekim 2026 öğleninde izinli öğrencileri ve hareketi olmayanlar dahil güncel sakinlerin son geçişlerini verir. | REP01, LV01 |
| Q11 Görev dağılımı, Q12 Borçlu ayrılanlar | `GET /reports/11` ve `12` atamasız çalışanları da sayar ve Eylül–Ekim 2026 döneminde borçlu ayrılanları gösterir. | REP01, HR01, OUT01 |

## Erişilebilirlik denetimi

UI02, UI03 ve UI05 için 360, 768, 1366 ve 1920 piksel genişliklerde Türkçe, Arapça ve İngilizce tarayıcı ayarlarıyla kontrol edin. Sayfayı ve uzun tabloyu kaydırın, üst menüden bir kısayol açın, Tab ve Shift+Tab ile dolaşın. %200 yakınlaştırmada hedefler başlık arkasına kaçmamalı, yatay kaydırma tablo içinde kalmalıdır. Dokunma hedeflerinde 44 × 44 piksel, azaltılmış harekette kısa ve durağan geçişler beklenir. İ, ı, Ş, ş, Ğ, ğ, Ç, ç, Ö, ö, Ü, ü ve ₺ okunmalı, tutar ve tarihler Latin rakamlarıyla görünmelidir. Ödeme formunda nokta, virgül, Arap ve Doğu Arap rakamlarını ayrı ayrı deneyin.
