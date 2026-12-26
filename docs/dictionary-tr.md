# Mantıksal veri sözlüğü

34 tablo · 239 alan · 65 yabancı anahtar

Her tablonun birincil anahtarı Id alanıdır. ? boş bırakılabilen alanı gösterir. Okun sağındaki tabloya Id üzerinden başvurulur. Ek anahtarlar tüm satırlarda geçerlidir. Koşullu tekillik kuralları ayrıca açıklanır.

|Tablo|Bir satır|Ek anahtarlar|Alanlar|
|---|---|---|---|
|Block|Bina|Code|Id int<br>Code nvarchar(12)<br>Name nvarchar(80)<br>Version rowversion|
|Student|Kayıtlı öğrenci|Number|Id int<br>Number nvarchar(20)<br>FirstName nvarchar(60)<br>LastName nvarchar(60)<br>BirthDate date<br>Phone nvarchar(24)?<br>Version rowversion<br>ArchivedAt datetime2(3)?|
|Staff|Personel|Code|Id int<br>Code nvarchar(20)<br>Name nvarchar(100)<br>Version rowversion|
|Duty|Görev tanımı|Name|Id int<br>Name nvarchar(80)<br>Version rowversion|
|FeeType|Ücret türü|Name|Id int<br>Name nvarchar(60)|
|Room|Binadaki oda|BlockId + Number|Id int<br>BlockId int → Block<br>Number nvarchar(12)<br>Enabled bit<br>Version rowversion|
|Bed|Oda içindeki fiziksel yatak|RoomId + Code|Id int<br>RoomId int → Room<br>Code nvarchar(12)<br>Enabled bit<br>Version rowversion<br>RetiredAt datetime2(3)?<br>RetiredBy int? → Account<br>RetirementReason nvarchar(240)?|
|Stay|Öğrencinin kesintisiz konaklaması|StudentId + StartAt|Id int<br>StudentId int → Student<br>StartAt datetime2(3)<br>EndAt datetime2(3)?|
|Placement|Konaklamada yatak kullanım aralığı|StayId + StartAt veya BedId + StartAt|Id int<br>StayId int → Stay<br>BedId int → Bed<br>StartAt datetime2(3)<br>EndAt datetime2(3)?|
|Charge|Aylık tahakkuk|StayId + FeeTypeId + Period|Id int<br>StayId int → Stay<br>FeeTypeId int → FeeType<br>Period date<br>DueDate date<br>Amount decimal(12,2)<br>IssuedAt datetime2(3)?|
|Payment|Ödeme makbuzu|RequestKey|Id int<br>ChargeId int → Charge<br>Amount decimal(12,2)<br>RequestKey uniqueidentifier<br>PaidAt datetime2(3)|
|PaymentReversal|Makbuzun tamamını iptal eden kayıt|PaymentId|Id int<br>PaymentId int → Payment<br>Reason nvarchar(240)<br>ReversedAt datetime2(3)|
|LeaveRequest|Tek izin aralığı ve güncel karar|—|Id int<br>StayId int → Stay<br>StartAt datetime2(3)<br>EndAt datetime2(3)<br>Status nvarchar(16)<br>Reason nvarchar(240)<br>Version rowversion<br>RejectionReason nvarchar(240)?|
|GateEvent|Fiziksel giriş veya çıkış|StayId + EventAt|Id int<br>StayId int → Stay<br>Direction nvarchar(8)<br>EventAt datetime2(3)|
|StaffDuty|Personel görevlendirmesi veya bağlı vardiya|—|Id int<br>StaffId int → Staff<br>DutyId int → Duty<br>StartAt datetime2(3)<br>EndAt datetime2(3)<br>BlockId int? → Block<br>CancelledAt datetime2(3)?<br>CancelledBy int? → Account<br>CancelReason nvarchar(240)?<br>PreviousId int? → StaffDuty<br>Version rowversion<br>AssignmentId int? → StaffDuty|
|Account|Oturum ve kişi bağı|Username|Id int<br>StaffId int? → Staff<br>Username nvarchar(50)<br>PasswordHash nvarchar(512)<br>Role nvarchar(16)<br>Enabled bit<br>StudentId int? → Student<br>BlockId int? → Block<br>CanDecideLeave bit<br>CanDecideMove bit<br>Version rowversion|
|AuditEvent|Değişiklik izi|—|Id int<br>AccountId int? → Account<br>Entity nvarchar(40)<br>RecordId int<br>Action nvarchar(40)<br>OccurredAt datetime2(3)|
|PaymentIntent|Ödeme isteği|RequestKey|Id int<br>AccountId int → Account<br>ChargeId int → Charge<br>Amount decimal(12,2)<br>Mode nvarchar(16)<br>RequestKey uniqueidentifier<br>CreatedAt datetime2(3)<br>ExpiresAt datetime2(3)<br>AcknowledgedAt datetime2(3)?<br>CancelledAt datetime2(3)?|
|LeaveStatusHistory|İzin durum geçmişi|—|Id int<br>LeaveRequestId int → LeaveRequest<br>Status nvarchar(16)<br>ChangedAt datetime2(3)<br>AccountId int? → Account<br>Origin nvarchar(16)|
|AccountAssignmentHistory|Hesap yetki geçmişi|AccountId + AccountVersion|Id int<br>AccountId int → Account<br>AccountVersion binary(8)<br>Role nvarchar(16)<br>BlockId int? → Block<br>CanDecideLeave bit<br>CanDecideMove bit<br>Enabled bit<br>EventType nvarchar(24)<br>ActorAccountId int? → Account<br>ChangedAt datetime2(3)|
|DepartureRequest|Yerleştirme ayrılış talebi|PlacementId|Id int<br>PlacementId int → Placement<br>AccountId int → Account<br>Reason nvarchar(400)<br>RequestedAt datetime2(3)<br>Escalated bit<br>ClosedAt datetime2(3)?<br>ClosedBy int? → Account<br>Outcome nvarchar(16)?|
|Notification|Alıcının kişi ve bina bağıyla sınırlandırılmış uygulama içi bildirimler|—|Id int<br>AccountId int → Account<br>StudentId int? → Student<br>StaffId int? → Staff<br>BlockId int? → Block<br>Topic nvarchar(30)<br>Message nvarchar(160)<br>CreatedAt datetime2(3)<br>ReadAt datetime2(3)?|
|Admission|Bina kabul yetkisi ve sonuçlanan konaklama|—|Id int<br>StudentId int → Student<br>BlockId int → Block<br>AssignedBy int → Account<br>AssignedAt datetime2(3)<br>ClosedBy int? → Account<br>ClosedAt datetime2(3)?<br>StayId int? → Stay<br>Version rowversion<br>RejectionReason nvarchar(300)?|
|MoveRequest|Öğrenci oda veya yatak değişikliği talebi ve sonucu|—|Id int<br>PlacementId int → Placement<br>BedId int → Bed<br>AccountId int → Account<br>Reason nvarchar(400)<br>RequestedAt datetime2(3)<br>Status nvarchar(20)<br>ClosedBy int? → Account<br>ClosedAt datetime2(3)?<br>DecisionReason nvarchar(400)?<br>NewPlacementId int? → Placement<br>Version rowversion|
|ServiceTicket|Öğrencinin özel veya kendi binasıyla paylaştığı başvuru|—|Id int<br>StayId int → Stay<br>AccountId int → Account<br>Kind nvarchar(20)<br>Category nvarchar(40)<br>Subject nvarchar(120)<br>Body nvarchar(2000)<br>CreatedAt datetime2(3)<br>Status nvarchar(20)<br>Version rowversion<br>SharedBlockId int? → Block|
|TicketReply|Başvuruya verilen tarih sıralı müdür yanıtları|—|Id int<br>ServiceTicketId int → ServiceTicket<br>AccountId int → Account<br>Status nvarchar(20)<br>Body nvarchar(2000)<br>CreatedAt datetime2(3)|
|InternetAccess|Konaklama süresiyle sınırlı demo internet erişimi|—|Id int<br>StayId int → Stay<br>AccountId int → Account<br>TermsVersion nvarchar(16)<br>AcceptedAt datetime2(3)<br>Status nvarchar(20)<br>EndedAt datetime2(3)?<br>Version rowversion|
|InternetEvent|Demo erişim kararları ve durum geçmişi|—|Id int<br>InternetAccessId int → InternetAccess<br>AccountId int → Account<br>Status nvarchar(20)<br>Reason nvarchar(400)<br>EventAt datetime2(3)|
|Program|Etkinlik, kayıt aralığı ve kontenjan|—|Id int<br>AccountId int → Account<br>Name nvarchar(100)<br>Organizer nvarchar(100)<br>Description nvarchar(600)<br>Location nvarchar(120)<br>StartsAt datetime2(3)<br>OpensAt datetime2(3)<br>ClosesAt datetime2(3)<br>Capacity int<br>Status nvarchar(16)<br>CreatedAt datetime2(3)<br>Version rowversion|
|ProgramAudience|Bina ile sınırlandırılmış program hedef kitlesi|ProgramId + BlockId|Id int<br>ProgramId int → Program<br>BlockId int → Block|
|ProgramPoster|Programa ait doğrulanmış PNG görseli ve alternatif metin|ProgramId|Id int<br>ProgramId int → Program<br>AltText nvarchar(160)<br>Png varbinary(max)|
|ProgramApplication|Program için öğrenci başvurusu ve güncel karar|ProgramId + StudentId|Id int<br>ProgramId int → Program<br>StudentId int → Student<br>AccountId int → Account<br>AppliedAt datetime2(3)<br>Status nvarchar(20)<br>ChangedBy int? → Account<br>ChangedAt datetime2(3)?<br>Reason nvarchar(400)?<br>Version rowversion|
|ResidencePolicy|Yurt kabul ücreti, vade ve izin süresi ayarları|—|Id int<br>AdmissionFee decimal(12,2)<br>DueDays smallint<br>MaxLeaveDays smallint<br>Version rowversion|
|BlockDelegation|Bina atamasına bağlı yetki verme ve geri alma geçmişi|—|Id int<br>AssignmentId int → AccountAssignmentHistory<br>Capability nvarchar(20)<br>Granted bit<br>ActorAccountId int → Account<br>ChangedAt datetime2(3)|

## Koşullu anahtarlar ve geçmiş

- Bir öğrencinin aynı anda tek açık konaklaması vardır. Yerleştirmede hem yatak hem konaklama için tek açık aralık bulunabilir.
- Kullanıcı adı tekildir. StaffId ve StudentId yalnız dolu olduklarında tekildir. Öğrenci hesabı personele bağlanmaz. Bina müdürünün kapsamı tek binadır.
- StaffDuty.PreviousId, Admission.StayId ve MoveRequest.NewPlacementId doluysa tekildir. Bir önceki kayda, kabul edilen konaklamaya veya yeni yerleştirmeye en fazla bir satır bağlanır.
- İptal edilen vardiya saklanır. Etkin vardiyada StaffId, StartAt ve AssignmentId birlikte tekildir. Aralık çakışması ayrıca denetlenir.
- Aynı hesap için teslim edilmemiş ve iptal edilmemiş ödeme isteği en fazla bir tanedir. İptal ayrı kayıttır. Bakiye tahakkuk ve geçerli makbuzlardan türetilir.
- AuditEvent.RecordId farklı varlıkları gösterdiğinden tek bir tabloya başvurmaz. Geçmişte silinmiş izin taslağının izi de korunur.
- dbo.SchemaMigration ve dbo.SeedVersion teknik tablolardır. İş tablosu sayısına katılmaz.

Kaynak model.json dosyasıdır. scripts/Verify.ps1 -Relations ile alan ve bağlantılar SQL Server kataloğuna karşı doğrulanır. scripts/Diagram.py bu sözlüğü ve iki diyagramı üretir.
