# Mantıksal veri sözlüğü

Her satırın kümelenmiş birincil anahtarı Id int IDENTITY(1,1) NOT NULL. Aşağıda buna ek aday anahtarlar ve fiziksel türler yer alır. ? boş bırakılabilir alanı gösterir. Oklar üst tablonun Id alanını gösterir. Tekil anahtarlar ayrı indekslerdir. Tüm başvurular NO ACTION, kimlikler değişmez. Sadece izin taslağı silinebilir. Düzenlenebilir ana veriler yordamdan güncellenir, kapalı hareketler ve mali kayıtlar korunur. Account.PasswordHash yalnız çerçevenin ürettiği özettir. AuditEvent.RecordId türüne göre yorumlanır, silinen taslağa FK verilmez.

|Tablo|Bir satır|Ek aday anahtarlar|Alanlar|
|---|---|---|---|
|Block|Bina|Code|Code nvarchar(12)<br>Name nvarchar(80)|
|Student|Kayıtlı öğrenci|Number|Number nvarchar(20)<br>FirstName nvarchar(60)<br>LastName nvarchar(60)<br>BirthDate date<br>Phone nvarchar(24)?<br>Version rowversion|
|Staff|Personel|Code|Code nvarchar(20)<br>Name nvarchar(100)|
|Duty|Görev tanımı|Name|Name nvarchar(80)|
|FeeType|Ücret türü|Name|Name nvarchar(60)|
|Room|Binadaki oda|BlockId + Number|BlockId int → Block<br>Number nvarchar(12)<br>Enabled bit<br>Version rowversion|
|Bed|Oda içindeki fiziksel yatak|RoomId + Code|RoomId int → Room<br>Code nvarchar(12)<br>Enabled bit<br>Version rowversion|
|Stay|Öğrencinin kesintisiz konaklaması|StudentId + StartAt|StudentId int → Student<br>StartAt datetime2(3)<br>EndAt datetime2(3)?|
|Placement|Konaklamada yatak kullanım aralığı|StayId + StartAt veya BedId + StartAt|StayId int → Stay<br>BedId int → Bed<br>StartAt datetime2(3)<br>EndAt datetime2(3)?|
|Charge|Aylık tahakkuk|StayId + FeeTypeId + Period|StayId int → Stay<br>FeeTypeId int → FeeType<br>Period date<br>DueDate date<br>Amount decimal(12,2)|
|Payment|Ödeme makbuzu|RequestKey|ChargeId int → Charge<br>Amount decimal(12,2)<br>RequestKey uniqueidentifier<br>PaidAt datetime2(3)|
|PaymentReversal|Makbuzun tamamını iptal eden kayıt|PaymentId|PaymentId int → Payment<br>Reason nvarchar(240)<br>ReversedAt datetime2(3)|
|LeaveRequest|Tek izin aralığı ve güncel karar|—|StayId int → Stay<br>StartAt datetime2(3)<br>EndAt datetime2(3)<br>Status nvarchar(16)<br>Reason nvarchar(240)<br>Version rowversion|
|GateEvent|Fiziksel giriş veya çıkış|StayId + EventAt|StayId int → Stay<br>Direction nvarchar(8)<br>EventAt datetime2(3)|
|StaffDuty|Personelin tarihli görev ataması|StaffId + StartAt|StaffId int → Staff<br>DutyId int → Duty<br>StartAt datetime2(3)<br>EndAt datetime2(3)|
|Account|Personelin oturum yetkisi|StaffId veya Username|StaffId int → Staff<br>Username nvarchar(50)<br>PasswordHash nvarchar(512)<br>Role nvarchar(16)<br>Enabled bit|
|AuditEvent|Değişiklik izi|—|AccountId int? → Account<br>Entity nvarchar(40)<br>RecordId int<br>Action nvarchar(40)<br>OccurredAt datetime2(3)|

Enabled varsayılanı 1, Status Taslak, makbuz, iptal ve iz zamanı İstanbul saatidir. Dönem ayın ilk günüdür. Tutarlar pozitiftir. Ad ve kodlar boş olamaz. Bitiş başlangıçtan sonra, doğum tarihi geçmişte olmalıdır. Geçerli durumlar iş kurallarında listelenir. Açık konaklama, yatak ve atama için filtreli tekillik, ad arama, ödeme toplamı ve izin dönemi için erişim indeksleri öngörülür. Teknik dbo.SchemaMigration uygulama verisi değildir. model.json bu sözlüğün otomatik denetimde kullanılan gösterimidir.
