# İşlevsel yükseltme

Dal feature/functional-improvements. Başlangıç [9b0142e](https://github.com/Eng-Khairalah/yurt-yonetim-sistemi-v3/commit/9b0142e9cbb2ef79a102fcd5a8083609ed5bf12f). Yalıtılmış hedef YYS_V3_Test_Func9b0142. [M0 bulguları ve sınamalar](functional-m0-integrity.md). M1 sürüyor. 0092 temiz ve 0091 üzerinden kuruldu. İkinci çalıştırma değişiklik üretmedi. Katalog, derleme, lint ve Chrome 2/2 geçti. Son doğrulanmış kapasite değişikliği [4fd00fc](https://github.com/Eng-Khairalah/yurt-yonetim-sistemi-v3/commit/4fd00fc9c2991632da8e6d93c90d1f346c4a831c). 0093 kurulum, tekrar, yükseltme, lint ve derleme geçti. İlk geri alma kontrolünde XACT_STATE tablo sorgusuyla aynı deyimde yanıltıcı sonuç verdi. Ayrı deyimlerde hem kapalı işlem hem değişmeyen kayıt sayıları doğrulandı. FUNC-002 [f61455d](https://github.com/Eng-Khairalah/yurt-yonetim-sistemi-v3/commit/f61455dd8ff03104cfa0a6cd9f2e67c0ce61d607). 0094 temiz kurulum, yükseltme, tekrar, 878 katalog satırı, 93 OpenAPI işlemi, lint, derleme ve 4 Playwright geçti. Kapasite [3336e84](https://github.com/Eng-Khairalah/yurt-yonetim-sistemi-v3/commit/3336e84f2e85d3fcaa5c90328838ec2f0a47d610). 0095 temiz kurulum, tekrar, yükseltme, 880 katalog satırı, 94 OpenAPI işlemi ve Chrome 3/3 geçti. Konum silme [389290f](https://github.com/Eng-Khairalah/yurt-yonetim-sistemi-v3/commit/389290f3b1166dd9bf4bae1a085487a85b43a39a). M2 52/52 Vitest, 2/2 Chrome, lint ve derleme geçti. Ad kontrolü [8517709](https://github.com/Eng-Khairalah/yurt-yonetim-sistemi-v3/commit/85177098f4868d4964e5c34c46ee904ef636bdbd). 0096 temiz kurulum, yükseltme, tekrar, 237 alan, 64 FK, 898 katalog satırı, 95 API işlemi, lint, derleme ve Chrome 2/2 geçti. Python kurulumu bulunamadı. ER çıktıları modelden elle eşlendi ve SVG XML olarak okundu. Arşiv [2e74432](https://github.com/Eng-Khairalah/yurt-yonetim-sistemi-v3/commit/2e74432f75fe4761836555a0f728047c9e16f123). M3 0097 temiz kurulum, yükseltme, tekrar, 902 katalog satırı, 97 API işlemi, lint, derleme ve 4/4 Playwright geçti. Sırada 0098 internet yönetimi var. Ana dal ve demo şeması korunacak.

|Kimlik|İş|Durum|Dosya|Veritabanı|Yetki|Kanıt ve commit|Eksik|
|---|---|---|---|---|---|---|---|
|FUNC-001|Yatak ekleme|Verified|Portals.cs, CapacityEditor, BuildingRooms, RoomInfo|0094|Yönetici ve kendi binası|capacity, local-beds, bed-ui, startup|—|
|FUNC-002|Yataklı oda|Verified|Writes.cs, Workflow.tsx|0093 usp_Room|Yurt Müdürü|initial-beds Chrome 1/1, initial-rollback.sql|Başlangıç 0–500|
|FUNC-003|Kapasite düzenleme|In Progress|Portals.cs, CapacityEditor, BuildingRooms, RoomInfo|0094|Yönetici ve kendi binası|capacity, local-beds, bed-ui, startup|Silme sınırı ve son regresyon|
|FUNC-004|Fiziksel kapasite|In Progress|Reads.cs, Directory, Dashboard, Buildings, RoomInfo, Portal, BlockOperations|0092|Mevcut okuma sınırı|buildings, room-fill (Chrome)|Bina oturumu, emeklilik|
|FUNC-005|Bakım sütunu|Verified|Reads.cs, Directory, Dashboard, Buildings, RoomInfo, Portal, BlockOperations|0092|Mevcut okuma sınırı|buildings, room-fill (Chrome)|—|
|FUNC-006|Oda silme|Verified|Writes.cs, RemoveRecord, Buildings, RoomInfo|0095|Yalnız Yönetici|location-delete Chrome|Yataklı odalar kapatılabilir, bina topluca silinmez|
|FUNC-007|Bina silme|Verified|Writes.cs, RemoveRecord, Buildings, RoomInfo|0095|Yalnız Yönetici|location-delete Chrome|Yataklı odalar kapatılabilir, bina topluca silinmez|
|FUNC-008|Bina sınırı|In Progress|Portals.cs, CapacityEditor, BuildingRooms, RoomInfo|0094|Yönetici ve kendi binası|capacity, local-beds, bed-ui, startup|Silme sınırı ve son regresyon|
|FUNC-009|Ad doğrulama|Verified|Writes.cs, Workflow, studentName.ts|Veri dönüşümü yok|Yönetici|studentName.test, student-name, phone|Unicode uygulama katmanında|
|FUNC-010|Öğrenci silme|Verified|Directory, RemoveRecord, Writes, Reads|0096 Student.ArchivedAt|Yalnız Yönetici|student-record Chrome|Geri açma yok|
|FUNC-011|Silme onayı|Verified|Directory, RemoveRecord, Writes, Reads|0096 Student.ArchivedAt|Yalnız Yönetici|student-record Chrome|Geri açma yok|
|FUNC-012|Geçmiş ve arşiv|Verified|Directory, RemoveRecord, Writes, Reads|0096 Student.ArchivedAt|Yalnız Yönetici|student-record Chrome|Geri açma yok|
|FUNC-013|İzin taslağı|In Progress|ManagedLeave, PortalLeaves.cs, Workflow, Operations|0097|Kendi binası, karar ayrı|managed-leave, portal-leaves, delegated-leave, leave-policy|Yeni formlar için son tarayıcı kontrolü|
|FUNC-014|Doğrudan gönderim|In Progress|ManagedLeave, PortalLeaves.cs, Workflow, Operations|0097|Kendi binası, karar ayrı|managed-leave, portal-leaves, delegated-leave, leave-policy|Yeni formlar için son tarayıcı kontrolü|
|FUNC-015|Taslak düzenleme|In Progress|ManagedLeave, PortalLeaves.cs, Workflow, Operations|0097|Kendi binası, karar ayrı|managed-leave, portal-leaves, delegated-leave, leave-policy|Yeni formlar için son tarayıcı kontrolü|
|FUNC-016|İzin kuralları|In Progress|ManagedLeave, PortalLeaves.cs, Workflow, Operations|0097|Kendi binası, karar ayrı|managed-leave, portal-leaves, delegated-leave, leave-policy|Yeni formlar için son tarayıcı kontrolü|
|FUNC-017|İnternet sayıları|Pending|—|—|—|—|Uygulama ve doğrulama|
|FUNC-018|Arama|Pending|—|—|—|—|Uygulama ve doğrulama|
|FUNC-019|Süzme|Pending|—|—|—|—|Uygulama ve doğrulama|
|FUNC-020|Talepler tablosu|Pending|—|—|—|—|Uygulama ve doğrulama|
|FUNC-021|Bağlantı bilgisi|Pending|—|—|—|—|Uygulama ve doğrulama|
|FUNC-022|Sorunlar|Pending|—|—|—|—|Uygulama ve doğrulama|
|FUNC-023|İşlem geçmişi|Pending|—|—|—|—|Uygulama ve doğrulama|
|FUNC-024|İnternet raporu|Pending|—|—|—|—|Uygulama ve doğrulama|
|FUNC-025|Simge hizası|Pending|—|—|—|—|Uygulama ve doğrulama|
|FUNC-026|Ortak arama|Pending|—|—|—|—|Uygulama ve doğrulama|
|FUNC-027|Geçiş araması|Pending|—|—|—|—|Uygulama ve doğrulama|
|FUNC-028|Mobil menü|Pending|—|—|—|—|Uygulama ve doğrulama|
