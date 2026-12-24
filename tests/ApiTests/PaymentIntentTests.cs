using System.Data;
using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using Microsoft.Data.SqlClient;
using Xunit;

public sealed partial class ApiTests
{
    async Task PaymentIntent03(SqlConnection db, Uri url, JsonElement accounts, HttpClient finance)
    {
        const string intents = "payment-intents";
        const string current = "/api/payment-intents/current";
        HttpClient Client() => new(new HttpClientHandler { AllowAutoRedirect = false }) { BaseAddress = url };
        using var first = Client();
        using var second = Client();
        await Login(first, accounts, "admin", "Yönetici");
        await Login(second, accounts, "admin", "Yönetici");
        var chargeId = await Read<int>(db, """
            SELECT v.ChargeId FROM yys.vBalances v JOIN yys.Student s ON v.StudentId=s.Id
            WHERE s.[Number]=N'2006' AND v.[Period]='20261001' AND v.Balance=1000
            """);

        async Task NoOpen(HttpClient client)
        {
            using var response = await client.GetAsync(current);
            Assert.Equal(HttpStatusCode.NoContent, response.StatusCode);
        }
        async Task<PaymentIntent> Open(HttpClient client)
        {
            var item = await client.GetFromJsonAsync<PaymentIntent>(current);
            Assert.NotNull(item);
            Assert.Equal(chargeId, item.ChargeId);
            Assert.Equal(500m, item.Amount);
            Assert.Equal("Personel", item.Mode);
            Assert.Null(item.AcknowledgedAt);
            Assert.Null(item.CancelledAt);
            Assert.Equal(TimeSpan.FromMinutes(20), item.ExpiresAt - item.CreatedAt);
            return item;
        }
        async Task Count(int receipts, decimal balance)
        {
            Assert.Equal(receipts, await Read<int>(db,
                $"SELECT COUNT(*) FROM yys.Payment WHERE ChargeId={chargeId}"));
            Assert.Equal(receipts, await Read<int>(db, $"""
                SELECT COUNT(*) FROM yys.AuditEvent a JOIN yys.Payment p ON p.Id=a.RecordId
                WHERE a.Entity=N'Payment' AND a.[Action]=N'INSERT' AND p.ChargeId={chargeId}
                """));
            Assert.Equal(balance, await Read<decimal>(db,
                $"SELECT Balance FROM yys.vBalances WHERE ChargeId={chargeId}"));
        }
        // Testte saati değiştirmeden yalnızca bu testin ürettiği tek isteği yaşlandır.
        async Task Age(Guid key)
        {
            Assert.Matches(@"^YYS_V3_Test_[a-zA-Z0-9_]{1,50}$", db.Database);
            await using var command = new SqlCommand("""
                UPDATE yys.PaymentIntent
                SET CreatedAt=DATEADD(minute,-25,CreatedAt),ExpiresAt=DATEADD(minute,-25,ExpiresAt)
                WHERE RequestKey=@key AND ChargeId=@charge AND AcknowledgedAt IS NULL AND CancelledAt IS NULL;
                """, db);
            command.Parameters.Add("@key", SqlDbType.UniqueIdentifier).Value = key;
            command.Parameters.Add("@charge", SqlDbType.Int).Value = chargeId;
            Assert.Equal(1, await command.ExecuteNonQueryAsync());
        }

        await NoOpen(first);
        await Count(0, 1000m);
        var expired = new { chargeId, amount = 500m, requestKey = Guid.NewGuid() };
        await Post(first, "payments", expired, HttpStatusCode.Forbidden);
        await Post(first, intents, expired with { amount = 1000.01m }, HttpStatusCode.BadRequest);
        await Post(first, intents, expired with { amount = 0m }, HttpStatusCode.BadRequest);
        await Post(first, intents, expired with { amount = -1m }, HttpStatusCode.BadRequest);
        await Post(first, intents, new { expired.requestKey, chargeId, expired.amount, mode = "Demo" },
            HttpStatusCode.BadRequest);
        await NoOpen(first);
        await Post(first, intents, expired);
        Assert.Equal(expired.requestKey, (await Open(second)).RequestKey);
        await Age(expired.requestKey);
        Assert.True((await Open(second)).Expired);
        await Post(second, "payments", expired, HttpStatusCode.Conflict);
        await Post(first, intents, expired, HttpStatusCode.Conflict);
        await Post(first, $"{intents}/{expired.requestKey}/cancel", new { });
        await NoOpen(second);
        await Post(second, "payments", expired, HttpStatusCode.Conflict);
        await Count(0, 1000m);

        // Aynı kullanıcı iki sekmeden aynı işi başlatıyor. Makbuz henüz yok.
        var installment = expired with { requestKey = Guid.NewGuid() };
        var keyPath = $"{intents}/{installment.requestKey}";
        var prepared = await Task.WhenAll(Post(first, intents, installment), Post(second, intents, installment));
        foreach (var item in prepared)
        {
            Assert.Equal(installment.requestKey, item.GetProperty("requestKey").GetGuid());
            Assert.Equal(JsonValueKind.Null, item.GetProperty("paymentId").ValueKind);
            Assert.False(item.GetProperty("expired").GetBoolean());
        }
        Assert.Equal(1, await Read<int>(db, $"""
            SELECT COUNT(*) FROM yys.PaymentIntent WHERE ChargeId={chargeId}
              AND AcknowledgedAt IS NULL AND CancelledAt IS NULL
            """));
        Assert.Null((await Open(second)).PaymentId);
        await Post(first, keyPath + "/acknowledge", new { }, HttpStatusCode.Conflict);
        await Post(first, intents, installment with { amount = 499.99m }, HttpStatusCode.Conflict);
        await Post(second, "payments", installment with { amount = 499.99m }, HttpStatusCode.Conflict);
        var next = installment with { requestKey = Guid.NewGuid() };
        await Post(second, intents, next, HttpStatusCode.Conflict);
        await NoOpen(finance);
        using var denied = await finance.GetAsync("/api/" + keyPath);
        Assert.Equal(HttpStatusCode.Forbidden, denied.StatusCode);
        var error = await denied.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal("forbidden", error.GetProperty("code").GetString());
        Assert.False(error.TryGetProperty("chargeId", out _));
        await Post(finance, keyPath + "/cancel", new { }, HttpStatusCode.Forbidden);
        await Post(finance, "payments", installment, HttpStatusCode.Forbidden);
        await Count(0, 1000m);

        var raced = await Task.WhenAll(Post(first, "payments", installment), Post(second, "payments", installment));
        var receipt = raced[0].GetProperty("id").GetInt32();
        Assert.Equal(receipt, raced[1].GetProperty("id").GetInt32());
        await Count(1, 500m);
        await Age(installment.requestKey);
        await Post(first, intents, next, HttpStatusCode.Conflict);
        await Post(first, keyPath + "/cancel", new { }, HttpStatusCode.Conflict);
        await Post(finance, keyPath + "/acknowledge", new { }, HttpStatusCode.Forbidden);
        await Post(finance, "payments", installment, HttpStatusCode.Forbidden);
        await Post(second, "payments", installment with { amount = 499.99m }, HttpStatusCode.Conflict);

        // Oturum kapandığında bile kaydedilen makbuz kontrol edilene kadar bulunabilir.
        await Post(first, "logout", new { }, HttpStatusCode.NoContent);
        await Login(first, accounts, "admin", "Yönetici");
        var recovered = await Open(first);
        Assert.False(recovered.Expired);
        Assert.Equal(receipt, recovered.PaymentId);
        var byKey = await first.GetFromJsonAsync<PaymentIntent>("/api/" + keyPath);
        Assert.Equal(recovered, byKey);
        await Post(first, keyPath + "/acknowledge", new { });
        await NoOpen(second);
        await Count(1, 500m);
        var acknowledged = await second.GetFromJsonAsync<PaymentIntent>("/api/" + keyPath);
        Assert.NotNull(acknowledged?.AcknowledgedAt);
        output.WriteLine("H03 • İki sekme, farklı hesap, farklı tutar, süre aşımı, yeniden oturum ve tek makbuz doğrulandı.");

        // Kullanıcı açıkça yeni bir taksit başlattı. Bakiye sıfırken tekrar ilk makbuzu da döndürür.
        await Post(second, intents, next);
        var receipt2 = (await Post(first, "payments", next)).GetProperty("id").GetInt32();
        Assert.NotEqual(receipt, receipt2);
        Assert.Equal(receipt2, (await Open(second)).PaymentId);
        await Post(second, $"{intents}/{next.requestKey}/acknowledge", new { });
        Assert.Equal(receipt2, (await Post(first, "payments", next)).GetProperty("id").GetInt32());
        Assert.Equal(receipt, (await Post(second, "payments", installment)).GetProperty("id").GetInt32());
        await NoOpen(first);
        await Count(2, 0m);
        output.WriteLine("H03 • Eşit iki taksit, iki makbuz, iki işlem izi, sıfır bakiye. Tekrarlar yeni hareket üretmedi.");
    }
}
