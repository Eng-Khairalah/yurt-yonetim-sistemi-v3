using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using Microsoft.Data.SqlClient;
using Xunit;

public sealed partial class ApiTests
{
    // H02 • Aynı kurgu içinde ayrı oturumlar ve HTTP'den bağımsız SQL gözlemi.
    async Task CheckOut02(SqlConnection db, Uri url, JsonElement accounts, HttpClient finance)
    {
        HttpClient Client() => new(new HttpClientHandler { AllowAutoRedirect = false }) { BaseAddress = url };
        using var reviewer = Client();
        using var writer = Client();
        using var other = Client();
        await Login(reviewer, accounts, "admin", "Yönetici");
        await Login(writer, accounts, "admin", "Yönetici");
        await Login(other, accounts, "ikinci", "Yönetici");
        int stayId = await Read<int>(db, """
            SELECT s.Id FROM yys.Stay s JOIN yys.Student u ON u.Id=s.StudentId
            WHERE u.[Number]=N'1042' AND s.EndAt IS NULL
            """);
        int otherStay = await Read<int>(db, """
            SELECT s.Id FROM yys.Stay s JOIN yys.Student u ON u.Id=s.StudentId
            WHERE u.[Number]=N'1043' AND s.EndAt IS NULL
            """);
        string path = $"/api/check-out/{stayId}/preview";
        using var forbidden = await finance.GetAsync(path);
        Assert.Equal(HttpStatusCode.Forbidden, forbidden.StatusCode);

        async Task<CheckOutPreview> Preview()
        {
            var facts = await reviewer.GetFromJsonAsync<CheckOutPreview>(path);
            Assert.NotNull(facts);
            Assert.Equal(stayId, facts.StayId);
            Assert.False(string.IsNullOrWhiteSpace(facts.Preview));
            Assert.Equal(await Read<int>(db, $"SELECT Id FROM yys.Placement WHERE StayId={stayId} AND EndAt IS NULL"),
                facts.PlacementId);
            Assert.Equal(await Read<decimal>(db, $"SELECT SUM(Balance) FROM yys.vBalances WHERE StayId={stayId}"),
                facts.StayBalance);
            return facts;
        }

        // Sürekli değişen saat yerine kalıcı yerleştirmeleri, izinleri ve işlem izini karşılaştır.
        Task<string> State() => Read<string>(db, $"""
            SELECT (SELECT
              (SELECT COUNT_BIG(*) FROM yys.AuditEvent) AS AuditCount,
              (SELECT COUNT_BIG(*) FROM yys.Notification) AS NotificationCount,
              (SELECT Id,StudentId,StartAt,EndAt FROM yys.Stay WHERE Id IN ({stayId},{otherStay})
                  ORDER BY Id FOR JSON PATH,INCLUDE_NULL_VALUES) AS Stays,
              (SELECT Id,StayId,BedId,StartAt,EndAt FROM yys.Placement WHERE StayId IN ({stayId},{otherStay})
                  ORDER BY Id FOR JSON PATH,INCLUDE_NULL_VALUES) AS Placements,
              (SELECT BedId,PlacementId,[State] FROM yys.vBeds WHERE StayId IN ({stayId},{otherStay})
                  ORDER BY BedId FOR JSON PATH) AS Beds,
              (SELECT Id,[Status],CONVERT(binary(8),[Version]) AS [Version] FROM yys.LeaveRequest
                  WHERE StayId IN ({stayId},{otherStay}) ORDER BY Id FOR JSON PATH) AS Leaves,
              (SELECT ChargeId,Balance FROM yys.vBalances WHERE StayId IN ({stayId},{otherStay})
                  ORDER BY ChargeId FOR JSON PATH) AS Charges
            FOR JSON PATH,WITHOUT_ARRAY_WRAPPER)
            """);

        async Task Reject(string scenario, string? preview, int? target = null, HttpClient? actor = null,
            bool confirmDebt = true, string code = "stale", HttpStatusCode status = HttpStatusCode.Conflict)
        {
            var before = await State();
            var reply = await Post(actor ?? reviewer, "check-out",
                new { stayId = target ?? stayId, confirmDebt, preview }, status);
            Assert.Equal(code, reply.GetProperty("code").GetString());
            Assert.Equal(before, await State());
            output.WriteLine($"H02 • {scenario} • {(int)status} {code} • SQL durumu aynı");
        }

        var first = await Preview();
        Assert.Equal(1000m, first.StayBalance);
        await Reject("Eksik önizleme", null, code: "validation", status: HttpStatusCode.BadRequest);
        await Reject("Bozulmuş onay", "gecersiz");
        await Reject("Başka hesap", first.Preview, actor: other);
        await Reject("Başka konaklama", first.Preview, target: otherStay);
        await Reject("Borç onayı eksik", first.Preview, confirmDebt: false, code: "debt");

        var freeBed = await Read<int>(db, """
            SELECT TOP (1) BedId FROM yys.vBeds WHERE [State]=N'Boş' ORDER BY BedId
            """);
        await Post(writer, "transfer", new { first.PlacementId, bedId = freeBed });
        await Reject("Yatak değişti", first.Preview);
        var transferred = await Preview();
        Assert.Equal(freeBed, transferred.BedId);
        Assert.NotEqual(first.PlacementId, transferred.PlacementId);

        var chargeId = await Read<int>(db, $"SELECT Id FROM yys.Charge WHERE StayId={stayId}");
        var payment = new { chargeId, amount = 300.01m, requestKey = Guid.NewGuid() };
        await Post(writer, "payment-intents", payment);
        await Post(writer, "payments", payment);
        await Post(writer, $"payment-intents/{payment.requestKey}/acknowledge", new { });
        await Reject("Borç değişti", transferred.Preview);
        var paid = await Preview();
        Assert.Equal(699.99m, paid.StayBalance);
        Assert.Equal(paid.StayBalance, paid.Balance);

        var startAt = await Read<DateTime>(db, "SELECT DATEADD(day,2,yys.LocalNow())");
        var draft = new { stayId, startAt, endAt = startAt.AddDays(1), reason = "H02 sınaması" };
        var id = (await Post(writer, "leaves", draft)).GetProperty("id").GetInt32();
        await Reject("Yeni izin", paid.Preview);
        var added = await Preview();
        Assert.Equal(paid.Leaves.Length + 1, added.Leaves.Length);
        Assert.Contains(added.Leaves, l => l.Id == id && l.Status == "Taslak");

        await Post(writer, "delete-draft", new { id });
        var replacementId = (await Post(writer, "leaves", draft)).GetProperty("id").GetInt32();
        Assert.NotEqual(id, replacementId);
        await Reject("Aynı sayıda izin, farklı kimlik", added.Preview);
        var replaced = await Preview();
        Assert.Equal(added.Leaves.Length, replaced.Leaves.Length);
        Assert.DoesNotContain(replaced.Leaves, l => l.Id == id);
        var replacement = Assert.Single(replaced.Leaves, l => l.Id == replacementId);
        Assert.Equal("Taslak", replacement.Status);
        Assert.Equal(8, replacement.Version.Length);
        await Post(writer, "decide", new { id = replacementId, status = "Bekliyor", replacement.Version });
        await Reject("İzin durumu değişti", replaced.Preview);

        var current = await Preview();
        Assert.Contains(current.Leaves, l => l.Id == replacementId && l.Status == "Bekliyor");
        var result = await Post(reviewer, "check-out", new { stayId, confirmDebt = true, current.Preview });
        Assert.Equal(stayId, result.GetProperty("id").GetInt32());
        Assert.Equal(1, await Read<int>(db, $"""
            SELECT COUNT(*) FROM yys.Stay s JOIN yys.Placement p ON p.StayId=s.Id AND p.EndAt=s.EndAt
            JOIN yys.vBeds b ON b.BedId=p.BedId
            WHERE s.Id={stayId} AND p.Id={current.PlacementId} AND b.[State]=N'Boş'
            """));
        Assert.Equal("İptal", await Read<string>(db, $"SELECT [Status] FROM yys.LeaveRequest WHERE Id={replacementId}"));
        Assert.Equal(699.99m, await Read<decimal>(db, $"SELECT Balance FROM yys.vBalances WHERE ChargeId={chargeId}"));
        Assert.Equal(1, await Read<int>(db, $"""
            SELECT COUNT(*) FROM yys.AuditEvent WHERE Entity=N'Stay' AND [Action]=N'UPDATE' AND RecordId={stayId}
            """));
        await Reject("Kapanan konaklamaya tekrar", current.Preview);
        output.WriteLine("H02 • Yeni onay ile tek ayrılış, boş yatak, iptal edilmiş izin ve 699,99 TL bakiye");
    }
}
