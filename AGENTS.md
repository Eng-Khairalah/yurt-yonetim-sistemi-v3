# Yurt Yönetim Sistemi

- PowerShell 7 ile kökte çalış. Proje dili Türkçe, kullanıcıyla iletişim Arapça. Yalnız bu projeye ait SQL Server veritabanlarını kullan.
- Önce docs/PROGRESS.md, git status, git log, uzak dal ve dbo.SchemaMigration geçmişini karşılaştır. Uygulanmış dosyayı değiştirme. Numaralı ileri geçiş kullan.
- Her tabloyu ayrı oluştur, katalogla doğrula, değişiklikleri incele, ayrı kaydet ve gönder. Sonraki değişiklikleri doğrulanmış işlevlere göre ayır. Uzak uç kimliğini karşılaştır.
- scripts/Setup.ps1 ile kur, scripts/Start.ps1 ile başlat, scripts/Test.ps1 ile yalıtılmış testleri çalıştır, scripts/Package.ps1 ile teslimi türet. Komutların güncel durumu ilerleme kaydındadır.
- Gerçek veri, sır, yerel ayar, ödev belgesi, paket veya derleme çıktısı ekleme. Ana dal yalnız son kontrollerden sonra ileri alınabilir.
