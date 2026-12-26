# YYS V3 · v3.0.1 · Güncel katalog · YYS_V3_Demo_Academic300 · 0111

## Kapsam

|Ölçüm|yys · iş|dbo · teknik|Toplam|
|---|---:|---:|---:|
|Tablo|34|2|36|
|Alan|239|9|248|
|PRIMARY KEY|34|2|36|
|FOREIGN KEY|65|0|65|
|UNIQUE kısıtı|20|1|21|
|CHECK|52|1|53|
|DEFAULT|16|2|18|
|Dizin (PK ve UQ dahil)|82|3|85|
|Görünüm|4|0|4|
|Saklı yordam|81|0|81|
|Tetikleyici|33|0|33|
|İşlev|9|0|9|

111 geçişin sırası ve dosya özetleri ile 916 referans katalog girdisi doğrulandı. Bu girdiler farklı türde tanımlar içerir ve tablo sayısını göstermez. sys.tables, sys.columns, sys.objects, sys.foreign_key_columns ve sys.indexes üzerinden ayrıca sayım yapıldı. DBCC CHECKCONSTRAINTS ihlal döndürmedi. Devre dışı dizin, tetikleyici, FK veya CHECK bulunmadı. Tüm FK ve CHECK kısıtları güvenilir durumda.

İş şemasında 34 PK ve 20 UNIQUE kısıtının dizinlerine ek olarak 14 bağımsız tekil dizin ve 14 diğer dizin vardır. İşlevlerin 2 tanesi skaler, 7 tanesi satır içi tablo değerlidir. Tüm dış anahtarlar yys içindedir ve üst tablonun Id alanını gösterir. Silme ve güncelleme eylemleri NO_ACTION biçimindedir.

## İş tabloları

Her satırın birincil anahtarı Id alanıdır. FK sütunu, alt kayıttan üst kayda giden bağlantı sayısını verir. [Veri sözlüğü](dictionary-tr.md) tüm alanları ve hedeflerini listeler. [SVG](er.svg) ve [Mermaid](er.mmd) yalnızca bu şemayı gösterir.

|Tablo|Bir satırın anlamı|Alan|FK|Dizin|CHECK|
|---|---|---:|---:|---:|---:|
|Block|Bina|4|0|2|1|
|Student|Kayıtlı öğrenci|8|0|3|1|
|Staff|Personel|4|0|2|1|
|Duty|Görev tanımı|3|0|2|1|
|FeeType|Ücret türü|2|0|2|1|
|Room|Binadaki oda|5|1|2|1|
|Bed|Oda içindeki fiziksel yatak|8|2|2|2|
|Stay|Öğrencinin kesintisiz konaklaması|4|1|3|1|
|Placement|Konaklamada yatak kullanım aralığı|5|2|5|1|
|Charge|Aylık tahakkuk|7|2|2|1|
|Payment|Ödeme makbuzu|5|1|3|1|
|PaymentReversal|Makbuzun tamamını iptal eden kayıt|4|1|2|1|
|LeaveRequest|Tek izin aralığı ve güncel karar|8|1|2|2|
|GateEvent|Fiziksel giriş veya çıkış|4|1|2|1|
|StaffDuty|Personel görevlendirmesi veya bağlı vardiya|12|6|3|2|
|Account|Oturum ve kişi bağı|11|3|5|3|
|AuditEvent|Değişiklik izi|6|1|1|1|
|PaymentIntent|Ödeme isteği|10|2|4|1|
|LeaveStatusHistory|İzin durum geçmişi|6|2|2|1|
|AccountAssignmentHistory|Hesap yetki geçmişi|11|3|2|1|
|DepartureRequest|Yerleştirme ayrılış talebi|9|3|2|1|
|Notification|Alıcının kişi ve bina bağıyla sınırlandırılmış uygulama içi bildirimler|9|4|2|3|
|Admission|Bina kabul yetkisi ve sonuçlanan konaklama|10|5|4|2|
|MoveRequest|Öğrenci oda veya yatak değişikliği talebi ve sonucu|12|5|3|1|
|ServiceTicket|Öğrencinin özel veya kendi binasıyla paylaştığı başvuru|11|3|2|4|
|TicketReply|Başvuruya verilen tarih sıralı müdür yanıtları|6|2|2|2|
|InternetAccess|Konaklama süresiyle sınırlı demo internet erişimi|8|2|2|2|
|InternetEvent|Demo erişim kararları ve durum geçmişi|6|2|2|2|
|Program|Etkinlik, kayıt aralığı ve kontenjan|13|1|2|3|
|ProgramAudience|Bina ile sınırlandırılmış program hedef kitlesi|3|2|2|0|
|ProgramPoster|Programa ait doğrulanmış PNG görseli ve alternatif metin|4|1|2|1|
|ProgramApplication|Program için öğrenci başvurusu ve güncel karar|10|4|3|1|
|ResidencePolicy|Yurt kabul ücreti, vade ve izin süresi ayarları|5|0|1|4|
|BlockDelegation|Bina atamasına bağlı yetki verme ve geri alma geçmişi|6|2|2|1|

## Teknik tablolar

- dbo.SchemaMigration geçiş sırasını (Seq, PK), dosya adını (FileName, UNIQUE), özeti (Checksum) ve uygulanma zamanını (AppliedAt) saklar.
- dbo.SeedVersion örnek veri kimliğini (Id, PK), profilini (Profile), sürümünü (Version), kayıt ve hazırlama zamanlarını (RecordedAt, ProvisionedAt) saklar. Bu iki tabloda yabancı anahtar yoktur.

## Doğrulama yöntemi

`scripts/VerifyCatalog.ps1` geçiş günlüğünü, katalog özetlerini ve uygulama kullanıcısının yetkilerini karşılaştırır. `scripts/Verify.ps1 -Relations` iş tablolarını, alanları ve bağlantıları modelle karşılaştırır. Sayımda SQL Server sistem nesneleri hariç tutulur. Teknik anahtarların otomatik üretilen adları kurulumlar arasında değişebilir.

Mermaid çiziminde bir yabancı anahtar kendi başına tekilse üst kayıt en çok bir alt kayda bağlanır. Yalnız NULL değerleri dışlayan filtreler bu kuralı korur. Örneğin Admission.StayId tekildir. Buna karşılık Placement.BedId yalnız açık aralıkta tekildir. Aynı yatağın geçmişte birden fazla yerleştirmesi olabilir.

## Kanıtlar

[Ad, tür, anahtar, filtre ve nesne dökümü](evidence/catalog-current.txt) · [Sayım ve denetim sonucu](evidence/schema-current.txt) · [Geçiş sırası](../database/migrations.txt)

docs/evidence/catalog.txt ve docs/evidence/schema.txt eski sınama veritabanlarına aittir. 17 iş tablosu o deneylerin kapsamıdır. Kabul sınamalarının 227 sonucu [önceki koşumda](evidence/phase2-tests.txt) saklanır. v3.0.1 belge düzeltmesi uygulama kodunu veya veritabanını değiştirmez.
