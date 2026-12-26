# M0 — Oda ve yatak bütünlüğü (ön inceleme)

> Tarihsel kayıt. Sayılar ilgili aşamanın verileridir. Son teslim için [doğrulanmış kataloğa](catalog-current-tr.md) bakın.

Base: b615656edf49ced0bb9fb5adf52945ef9e563265.

## Verified source findings
- Room and Bed have independent identity primary keys and rowversion.
- FK_Room_Block, FK_Bed_Room and FK_Placement_Bed use NO ACTION. UQ_Room_1 and UQ_Bed_1 enforce scoped uniqueness; UX_Placement_Bed prevents concurrent active placements.
- Reads.cs RoomRows and DashboardAsync count Enabled beds as Capacity, excluding maintenance.
- Migration 0046 introduces irreversible retirement with actor, date, reason and a trigger. vBeds distinguishes Kaldırıldı, Bakımda, Boş, Dolu. Retired beds must not count toward current capacity but must retain historical references.
- usp_LocalBed already uses transaction, application lock, room scope, optimistic version and occupied-bed protection. Migration 0082 restricts Yatak policy to global admin; later authority migrations must be reviewed before changing permissions.

## Implementation acceptance criteria
- Capacity = count of non-retired beds = occupied + available + maintenance, subject to verifying current state invariants. Operational capacity is separate.
- Capacity changes are transactional; preserve historical bed identities and unique codes. Reject occupied-bed retirement and cross-building writes.
- Review latest definitions, all read consumers, reports, filters, UI contracts and existing tests before changing shared semantics.
- Preserve NO ACTION foreign keys; do not cascade-delete history. Hard deletion only for eligible unused records; otherwise use safe archival policy.
- Verify migrations and integrity on isolated SQL Server database before production or main merge.

Status: preliminary source review only. No migration, application code or live database changes; no runtime tests performed.
## M0 — 0091 çalışma tabanı

9b0142e üzerinde PowerShell 7.7, .NET SDK 10.0.402, yerel SQLEXPRESS ve Windows kimliği kullanıldı. Start varsayılanı YYS_V3_Demo 0026 düzeyinde. 5273 üzerinde çalışan YYS_V3_Demo_Portals_f51c için 91 sıra, yol ve SHA-256 değeri MigrationPlan ile aynı. COPY_ONLY ve CHECKSUM ile alınan yedek RESTORE VERIFYONLY denetiminden geçti. Bu, geri yükleme provası değildir. Kaynak hedeflere geçiş uygulanmadı.

İlk Release derlemesinde çalışan sunucu dosyayı kilitledi. Start -Stop ve aynı sürümle yeniden başlatma sonrasında Setup.ps1 -Database YYS_V3_Test_Func9b0142 -UseInstalledWeb geçti. Tekrar için yeni Test_ son eki kullanın. 304 örnek öğrenci, 34 iş tablosu, 2 teknik tablo, 236 iş alanı, 34 iş PK, 64 FK, 52 CHECK, 16 iş varsayılanı, 82 iş dizini, 4 görünüm, 71 yordam, 28 tetikleyici ölçüldü. Verify.ps1 -Relations 876 katalog satırını ve YysApp sınırını doğruladı. DBCC CHECKCONSTRAINTS WITH ALL_CONSTRAINTS ihlal döndürmedi. Devre dışı/güvenilmeyen FK ve yerleşimi olup Dolu olmayan yatak sayıları sıfır. Release, Debug test derlemesi ve 30/30 Vitest geçti. Vite 515,10 kB (gzip 162,14) uyarısı var.

### Bağımlılık ve işlem sınırları

sys.foreign_keys üzerinden silme öncesi bakılacak doğrudan çocuklar aşağıdadır. Aynı tabloya giden birden çok sütun tek adla gösterildi.

- Block → Room, Account, AccountAssignmentHistory, Admission, Notification, ProgramAudience, ServiceTicket, StaffDuty. Room → Bed → Placement, MoveRequest. Placement → DepartureRequest, MoveRequest.
- Student → Stay, Admission, Notification, Account, ProgramApplication. Stay → Charge, Placement, GateEvent, LeaveRequest, InternetAccess, ServiceTicket, Admission. Charge → PaymentIntent, Payment → PaymentReversal. LeaveRequest → LeaveStatusHistory. InternetAccess → InternetEvent. ServiceTicket → TicketReply.
- Account → AuditEvent, BlockDelegation, Bed, DepartureRequest, StaffDuty, AccountAssignmentHistory, LeaveStatusHistory, Program, InternetAccess, InternetEvent, PaymentIntent, ProgramApplication, Notification, MoveRequest, ServiceTicket, TicketReply, Admission. AccountAssignmentHistory → BlockDelegation. AuditEvent.Entity/RecordId ayrıca mantıksal bağdır.
- 0032 ana kayıt yordamları sürüm ve değişiklik karşılaştırır. tr_Room ve tr_Bed silmeyi, doluyken kapatmayı ve geçmişli taşımayı engeller. Silme için denetimli ileri geçiş gerekir. FK hatalarını gizlemek veya tetikleyicileri kapatmak uygun değildir. Öğrenci arşivi kabul, yeniden konaklama, hesap ve arama yollarında korunmalı.

### Etkin tanımlar ve tüketiciler

- 0046 vBeds kapalı odayı bakımda sayar. Reads.RoomRows, DashboardAsync, 0044 usp_BuildingHome ve 0086 usp_BlockOperations etkin yatağı sayıyor. 0036 raporu yerleşim sayar. WorkflowOptions, taşıma ve yerleştirme yalnız Boş seçmeli. Directory, Dashboard, Buildings, RoomInfo, BuildingRooms, Portal, BlockOperations ve records/shared sözleşmeleri birlikte değişmeli. Program.Capacity ayrı kavramdır.
- Program.cs yönetim okumalarını ve Writes yollarını Yönetici ile sınırlar. Portals.cs /building/beds de bu role bağlı. 0082 Yatak yetkisini topluca açmak yerine sunucuda oda üzerinden bina doğrulanmalı. 0084 son atama için yetki verir. Öğrenci kendi kayıtlarıyla sınırlıdır. Personel görevi oturum rolü değildir.
- 0080 PortalLeave öğrenci taslağı ve gönderimini, 0081 listeyi, 0079 süreyi belirler. Yönetici taslağı ve bina kapsamı karar yetkisinden ayrılmalı. 0062 ve 0090 internet akışları ile 0089 ortak destek kayıtları yeniden kullanılmalı.
- MigrationPlan sıra ve dosya özetlerini, Migrate uygulanan geçmişi doğrular ve her geçişi ayrı işlemde çalıştırır. Yeni SQL için Register, ExportCatalog ve fark incelemesi gerekir. Test.ps1 aşamaları yeni Test_ hedefleri kullanır. Hedefli koşumlar önceden derlenmiş dosyalara bağlıdır. Oda sütunu için room-fill, değişen yetki için eski yasak beklentileri gözden geçirilmeli.

Test.ps1 -Stage sql geçti. TX02 ve FIN01 yarışları ile çevrim dışı API için beklenen 503 doğrulandı. Tam tarayıcı koşumu bu aşamada yapılmadı.
