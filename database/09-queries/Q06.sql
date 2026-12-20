-- Q06 • Her öğrencinin toplam tahakkuku, net ödemesi ve kalan borcu ne kadar?
-- Parametre yok. Öğrenci numarası ile üç parasal tutar TL cinsinden döner.
-- vBalances önce Payment ve PaymentReversal üzerinden iptal edilmemiş
-- makbuzları tahakkuk başına toplar. Böylece Charge tutarı her taksit için
-- tekrar sayılmaz. Stay üzerinden öğrenci belirlenir. Student ile LEFT JOIN,
-- borç kaydı olmayanları da sıfır tutarla gösterir. Ayrılanların borcu korunur.
-- Küçük örnekte 1043 için 1.000 - 300 = 700 TL kalır. İptal edilen 200 TL
-- tahsilat sayılmaz. Dört öğrenci toplamında 2.800 - 700 = 2.100 TL kalır.
SELECT s.[Number] AS [Öğrenci no],
       COALESCE(SUM(v.[Amount]), 0) AS [Tahakkuk],
       COALESCE(SUM(v.[Paid]), 0) AS [Net ödeme],
       COALESCE(SUM(v.[Balance]), 0) AS [Bakiye]
FROM [yys].[Student] AS s
LEFT JOIN [yys].[vBalances] AS v ON v.[StudentId] = s.[Id]
GROUP BY s.[Number], s.[Id]
ORDER BY s.[Number], s.[Id];
