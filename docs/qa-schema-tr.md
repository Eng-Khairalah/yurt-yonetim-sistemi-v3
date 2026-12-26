# Yurt Yönetim Sistemi · Veritabanı tasarımı ve geçiş eki

Bu ek, ilk teslimdeki 74 geçişlik rapordan sonraki değişiklikleri açıklar. Asıl teslim ve o tarihteki sonuçlar tarihsel kanıttır. Güncel tasarım için [mantıksal sözlük](dictionary-tr.md), [ER görünümü](er.svg), [Mermaid kaynağı](er.mmd) ve [yetki matrisi](qa-tr.md) birlikte okunur.

111 geçiş sonunda 34 iş tablosu (yys) ve 2 teknik tablo (dbo) bulunur. [Güncel SQL Server kataloğu](catalog-current-tr.md) 36 tabloyu ayrı ayrı gösterir. ER diyagramı iş şemasını kapsar.

Geçişler database/migrations.txt defterinde sıralanır. Şema denetimi 916 katalog satırını karşılaştırır. Teknik günlükler iş tablosu sayısına dahil değildir. Yalnız yeni sürümler uygulanır. Var olan hedef önce COPY_ONLY ve CHECKSUM ile yedeklenir, RESTORE VERIFYONLY ile denetlenir. Bu denetim geri yükleme tatbikatının yerini tutmaz.

0107 ile StaffDuty.AssignmentId isteğe bağlı bir öz başvurudur. Görev dönemi eski satırlarla korunur. 0108–0111 için [kapsam ve yordam değişiklikleri](functional-upgrade-tr.md) ile [ikinci inceleme](manual-review-phase-2-progress.md) birlikte okunur.

## İş kuralları ve bağımlılıklar

| Geçiş | Tasarım ve gerekçe |
|---|---|
| 0075 | Açık konaklamada gelecek dönem tahakkukuna izin verir. Vade ve dönem kuralları korunur. Geçmiş mali kayıtlar saklanır. |
| 0076–0078 | ResidencePolicy kabul tutarı, vade gün sayısı ve izin üst sınırını merkezileştirir. Yönetici değişikliği sürümle yapılır. Kabul ve ilk aylık ücret aynı işlemde yazılır. Hata bütün işlemi geri alır. |
| 0079–0081 | İzin tarihleri ve kesişimleri kayıt, gönderim ve karar sırasında sınanır. Yeni retlerde açıklama zorunludur. Süre aşımı karar geçmişini değiştirmeden gösterilir. |
| 0082 | Yatak tanımını yönetimle sınırlar. Bina müdürü mevcut yatakları yerleştirme amacıyla görür. |
| 0083–0084 | BlockDelegation, AccountAssignmentHistory satırına ve değişikliği yapan Account satırına bağlanır. Geçmiş satırları ayrı olaylardır. Etkin atamanın son kararı kullanılır. Hak yoksa erişim reddedilir. Eski oturumlar geçersiz kılınır. |
| 0085–0086 | Rapor, mali okuma ve geçiş farklı haklardır. Bina kapsamı sunucudaki oturumdan gelir. Önceki binanın geçiş zamanı ve borcu yeni binaya taşınmaz. |
| 0087 | Mevcut taşıma yetkisi, kaynak ve hedef binası ile boş yatak koşulu aynı işlemde denetlenir. Eski yerleşim kapanır, yeni satır oluşturulur. |
| 0088 | Yerel görevli listesinin kaynağı StaffDuty kayıtlarıdır. Gelecek görev değişikliği gerekçe ve önceki satır bağıyla izlenir. Çakışma ve sürüm denetimleri korunur. |
| 0089 | ServiceTicket.SharedBlockId boş bırakılabilir ve Block.Id alanına bağlıdır. Öğrencinin açık paylaşımı ile güncel konaklama birlikte aranır. Eski başvurular ve bina müdürü hakkındaki şikâyetler özeldir. |
| 0090 | İnternet işlemleri aynı konaklamanın etkin yerleşimi üzerinden sınırlandırılır. Karar, sürüm ve gerekçe kontrolünden sonra olay geçmişine eklenir. |
| 0091 | tr_StudentPhone yalnız yeni veya değişen telefonları denetler. Tarihsel kayıtlar toplu olarak değiştirilmez. |

Yazma yordamları işlem kapsamındaki yys:write kilidiyle yarışan değişiklikleri sıralar. Arayüzde seçeneklerin gizlenmesine ek olarak API rolü ve SQL oturum yetkisi kontrol edilir. Hak devri ile öğrenci, bina ve görevlendirme bilgileri yeni tablolara kopyalanmaz. Yönetim ve bina işlemleri için ayrı erişim sınırları korunur.

## Yeniden üretim

PowerShell 7 ile kökte, önce yalıtılmış ve güncel bir test hedefi seçilir. `./scripts/Verify.ps1 -Database $hedef -Relations` ile model ve SQL kataloğu karşılaştırılır. `py -3 scripts/Diagram.py` doğrulanmış modelden sözlük ve iki ER çıktısı üretir. Üretici her tabloyu bir kez sayar, bağlantı sayısını denetler ve SVG belgesini ayrıştırır.
