# Tarihsel ölçüm · M10 başlangıç süresi

04615b3 ile fc179e8 karşılaştırıldı. Aynı yalıtılmış geniş SQL örneği, Debug API, üretim web derlemesi ve Chrome kullanıldı. Bir ısınma turu hariç beş turun medyanları aşağıdadır. Bayt sütunu yalnız API GET yanıtlarının açılmış gövdesidir. Zaman, girişte form gönderiminden, yenilemede gezinmenin başından meşgul olmayan gösterge paneline kadardır.

| Durum | GET önce / sonra | Bayt önce / sonra | ms önce / sonra | İkinci son ölçüm ms |
|---|---|---|---|---|
| Giriş | 6 / 4 | 563236 / 2534 | 750,6 / 474,4 | 559,4 |
| HTTP önbelleği kapalı | 6 / 4 | 563145 / 2443 | 795,3 / 440,9 | 434,9 |
| HTTP önbelleği açık | 6 / 4 | 563145 / 2443 | 601,5 / 421,8 | 460,4 |

Önbelleksiz toplam aktarım 1146451 bayttan 585275 bayta indi. Statik dosyalar bu toplama dahildir. Son iki ölçümde panel açılışında /api/data ve /api/beds hiç çağrılmadı. SQL önbelleği temizlenmedi. Süreler yerel yükten etkilenir. Sonuçlar diğer sayfaların maliyetini göstermez.

Tekrar için aynı test sitesi ve benzersiz bir çift adıyla scripts/Measure-Startup.ps1 betiğini ilk sürümde -Stage Before, ikinci sürümde -Stage After ile çalıştırın. Her iki çalıştırmada -Database ile aynı YYS_V3_Test_ hedefini, -Pair ile aynı adı ve -Rounds 5 kullanın. İlk ölçümden sonra Chrome ağ kayıtlarının tamamlanmasını bekleme ve girişten önce kaynak sayacını temizleme eklendi. Eksik kayıtlı denemeler kullanılmadı. Ham sonuçlar .local altında kalır.
