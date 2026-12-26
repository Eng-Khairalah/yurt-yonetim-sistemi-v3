# İşlevsel yükseltme ve doğrulama

[28 gereksinimin izi](functional-upgrade-progress.md) · [ER](er.svg) · [Alanlar](dictionary-tr.md) · [Geçiş sırası](../database/migrations.txt)

## Veri modeli ve iş kuralları

0099 düzeyindeki yalıtılmış SQL Server kataloğunda yys için 34 tablo, 237 sütun, 34 birincil ve 64 yabancı anahtar, 20 UNIQUE, 51 CHECK, 16 varsayılan, 82 indeks, 4 görünüm, 77 yordam, 33 tetikleyici ve 9 işlev ölçülür. İki teknik tablo ve teknik CHECK bu iş şeması sayımının dışındadır. 0092–0099 yeni tablo, görünüm, FK veya CHECK eklemez. Yeni alan Student.ArchivedAt (datetime2(3), NULL) mevcut ilişkileri korur.

| Geçiş | İşlem ve tutarlılık |
|---|---|
| 0092 | usp_BuildingHome ve usp_BlockOperations, vBeds durumlarını sayar. Fiziksel kapasite = dolu + boş + bakım. İşletme kapasitesi = dolu + boş. Kaldırılmış yatak iki toplamın da dışındadır. Q02 ikisini gösterir. Q03 işletme kapasitesi pozitif ve dolu olan odaları listeler. Oda listesindeki tam dolu filtresi fiziksel sayıyı kullanır. |
| 0093 | usp_Room yeni odayı 0–500 yatakla aynı işlemde açar. Bir yatak eklenemezse oda da geri alınır. |
| 0094 | usp_RequireWrite dar Kapasite yetkisini denetler. usp_LocalRooms ve usp_RoomCapacity ile oda sürümü, beklenen sayı ve seçilen yatak sürümleri kontrol edilir. Azaltmadan önce yatakları inceleyip gerekçe girin. Dolu yatak kaldırılamaz. Kaldırılan kod tekrar kullanılmaz. |
| 0095 | usp_RemoveLocation ve tr_Room boş ve bağımsız kayıt silme işlemlerini izler. Yerleşim, yatak, oda, hesap, görevlendirme, bildirim, kabul, program veya başvuru bağı varsa ilgili işlem engellenir. Boş odayı hizmete kapatabilirsiniz. Tek komutla bina arşivleme veya alt kayıtları topluca silme yoktur. |
| 0096 | usp_StudentRecord açık konaklama, kabul veya bekleyen program başvurusunu engel sayar. İlişkisi olmayan öğrenci onayla silinebilir. Geçmişi olan öğrenci için arşiv hesap erişimini kapatır. Tahakkuk, makbuz ve yerleşim korunur. tr_StudentArchive, tr_StayArchive, tr_AdmissionArchive, tr_AccountArchive ve tr_ProgramApplicationArchive arşiv sınırlarını uygular. Arşivi geri açma ekranı yoktur. |
| 0097 | usp_ResidentDrafts ve usp_ManagedLeave etkin yerleşimi ve taslak sahibini denetler. tr_LeaveRequest ve tr_LeavePolicy durum, süre ve çakışma kurallarını uygular. Taslağı düzenleyip onaya gönderin veya doğrudan gönderin. Gönderim otomatik onay vermez. |
| 0098–0099 | usp_InternetDesk ad, soyad, numara, #kimlik, bina, tarih ve erişim durumuna göre süzer. Sıralı 15 satır, sayaçlar, bina ve durum raporu aynı talep kümesinden gelir. Arızalar ServiceTicket ve TicketReply üzerinden ayrı sayılır. Talep durumu arıza filtresi değildir. InternetEvent karar geçmişini korur. Yurt müdürü hesap referansını, bina müdürü kendi işlemi ile diğer işlemlerin ayrımını görür. Ağ erişimi simülasyondur. |

## Yetkiler

| İş | Yurt Müdürü (Yönetici) | Bina Müdürü | Öğrenci |
|---|---|---|---|
| Oda ve bina kaydı, silme | Tüm binalar, bağımlılık denetimi | Yok | Yok |
| Kapasite ve bakım | Tüm odalar | Kendi binası, /api/building/capacity | Yok |
| Öğrenci silme ve arşiv | Sürüm ve onay gerekli | Yok | Yok |
| İzin | Genel yönetim | Etkin yerleşim kendi binasında, karar için ayrıca yetki | Kendi talebi |
| İnternet | Genel rapor ve işlem | İnternet yetkisiyle kendi binası, sorunlar için ayrıca Başvuru ve paylaşım | Kendi başvurusu ve etkinlikleri |

Bina kimliği istemciden yetki olarak alınmaz. Oturum ve yerleşim SQL tarafında doğrulanır. Çakışmada güncel verileri yeniden okuyun. İşlemi farklı bir kimlikle yinelemeyin. İsim doğrulaması Türkçe dahil çeşitli alfabeleri destekler. Eski adları dönüştürmez.

## Kurulum ve yükseltme

PowerShell 7.4+, SQL Server, ODBC sqlcmd, .NET 10 SDK, Node ve Chrome ile ayrı bir çalışma kopyasının kökünde çalışın. Örnekteki hedef daha önce kullanılmamış olmalıdır.

```powershell
./scripts/Setup.ps1 -Database YYS_V3_Test_Inceleme99
./scripts/Start.ps1 -Database YYS_V3_Test_Inceleme99 -Port 5489
./scripts/Start.ps1 -Database YYS_V3_Test_Inceleme99 -Port 5489 -Stop
./scripts/Test.ps1
./scripts/Package.ps1
```

Yükseltme provasında önce kaynak için COPY_ONLY ve CHECKSUM ile yedek alın. RESTORE VERIFYONLY ve ayrı bir test hedefine geri yükleme ile doğrulayın. Dosya yolları ve hedef mevcut bir veritabanıyla kesişmemelidir. Geri yüklenen kopyanın dbo.SchemaMigration sırasını ve özetlerini karşılaştırın. Eksik veya farklı geçmişte durun. Aşağıdaki hedef yalnızca bu kopyayı temsil eder.

```powershell
./scripts/Migrate.ps1 YYS_V3_Test_Kopya99
./scripts/Verify.ps1 YYS_V3_Test_Kopya99 -Relations
./scripts/Migrate.ps1 YYS_V3_Test_Kopya99
```

İkinci geçiş yeni kayıt üretmemelidir. DBCC CHECKDB, DBCC CHECKCONSTRAINTS ve işlem öncesi kayıt sayılarıyla karşılaştırın. Geri dönüş için uygulamayı durdurun ve doğrulanmış yedeği ayrı hedefe geri yükleyin. Uygulanmış dosyaları değiştirmeyin. Asıl veritabanına geçiş ve canlı bağlantı değişikliği ayrı onay gerektirir. Git birleştirmesi SQL çalıştırmaz.
