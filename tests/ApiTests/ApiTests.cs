using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using Microsoft.Data.SqlClient;
using Xunit;
using Xunit.Abstractions;

public sealed partial class ApiTests(ITestOutputHelper output)
{
    [Theory]
    [InlineData(51001, 404, "not_found")]
    [InlineData(51003, 409, "stale")]
    [InlineData(51005, 409, "bed_taken")]
    [InlineData(51008, 400, "amount")]
    [InlineData(51012, 409, "request_key")]
    [InlineData(51015, 403, "forbidden")]
    [InlineData(51016, 409, "payment_intent")]
    [InlineData(51017, 403, "forbidden")]
    [InlineData(51026, 400, "report_day")]
    [InlineData(2627, 409, "conflict")]
    [InlineData(1205, 409, "busy")]
    [InlineData(-2, 503, "database")]
    public void SqlHatasiGuvenliYanitUretir(int number, int status, string code)
    {
        var error = ApiError.FromSql(number);
        Assert.Equal(status, error.Status);
        Assert.Equal(code, error.Code);
        Assert.False(string.IsNullOrWhiteSpace(error.Message));
        Assert.DoesNotContain("SqlException", error.Message);
        if (number == 51005)
            Assert.Equal("Bu yatak az önce doldu. Lütfen başka bir yatak seçin.", error.Message);
    }

    [Theory]
    [InlineData("125,75")]
    [InlineData("125.75")]
    [InlineData("١٢٥٫٧٥")]
    [InlineData("۱۲۵٫۷۵")]
    public void KurusVeYerelRakamlarOkunur(string amount)
    {
        var options = new JsonSerializerOptions { Converters = { new LiraConverter() } };
        Assert.Equal(125.75m, JsonSerializer.Deserialize<decimal>(JsonSerializer.Serialize(amount), options));
    }

    static string Required(string name) => Environment.GetEnvironmentVariable(name) is { Length: > 0 } value
        ? value : throw new InvalidOperationException($"{name} tanımlanmalı.");

    static async Task<T> Read<T>(SqlConnection db, string sql)
    {
        await using var query = new SqlCommand(sql, db);
        return Assert.IsType<T>(await query.ExecuteScalarAsync());
    }

    static async Task<JsonElement> Post(HttpClient client, string route, object data,
        HttpStatusCode expected = HttpStatusCode.OK)
    {
        var csrf = await client.GetFromJsonAsync<JsonElement>("/api/csrf");
        using var request = new HttpRequestMessage(HttpMethod.Post, "/api/" + route)
        {
            Content = JsonContent.Create(data)
        };
        request.Headers.Add("X-CSRF-TOKEN", csrf.GetProperty("token").GetString());
        using var response = await client.SendAsync(request);
        Assert.True(response.StatusCode == expected, $"{route} için {expected} beklenirken {response.StatusCode} döndü.");
        if (expected == HttpStatusCode.NoContent) return default;
        return await response.Content.ReadFromJsonAsync<JsonElement>();
    }

    static async Task Login(HttpClient client, JsonElement accounts, string username, string role)
    {
        var account = accounts.EnumerateArray().Single(a => a.GetProperty("username").GetString() == username);
        var login = await Post(client, "login", new { username, password = account.GetProperty("password").GetString() });
        Assert.Equal(role, login.GetProperty("role").GetString());
        var session = await client.GetFromJsonAsync<JsonElement>("/api/session");
        Assert.Equal(username, session.GetProperty("username").GetString());
        Assert.Equal(role, session.GetProperty("role").GetString());
    }

    // Aynı taze veritabanında önce ilk durum raporları, sonra değişiklikler denetlenir.
    [Fact]
    public async Task Api01_Rep01_GercekOturumRaporYerlesimVeTahsilat()
    {
        var name = Required("YYS_TEST_DB");
        Assert.Matches(@"^YYS_V3_Test_[a-zA-Z0-9_]{1,50}$", name);
        var url = new Uri(Required("YYS_TEST_URL"));
        Assert.True(url.IsLoopback && (url.Scheme is "http" or "https") && url.UserInfo == "");
        var file = Path.GetFullPath(Required("YYS_TEST_CREDENTIALS"));
        Assert.Equal(".local", Directory.GetParent(file)?.Name);
        Assert.Equal(name + ".json", Path.GetFileName(file));
        await using var db = new SqlConnection(
            $@"Server=.\SQLEXPRESS;Database={name};Integrated Security=true;TrustServerCertificate=true;Connect Timeout=8");
        await db.OpenAsync();
        Assert.Equal(name, db.Database);
        Assert.Equal(1, await Read<int>(db, """
            SELECT COUNT(*) FROM sys.extended_properties
            WHERE class=0 AND name=N'YYS.Project' AND CONVERT(nvarchar(128),value)=N'yurt-v3:67ac3c4d:'+DB_NAME()
            """));
        Assert.Equal(304, await Read<int>(db, "SELECT COUNT(*) FROM yys.Student"));
        var accounts = JsonSerializer.Deserialize<JsonElement>(await File.ReadAllTextAsync(file));
        using var client = new HttpClient(new HttpClientHandler { AllowAutoRedirect = false }) { BaseAddress = url };
        using var guest = await client.GetAsync("/api/session");
        Assert.Equal(HttpStatusCode.Unauthorized, guest.StatusCode);
        await Login(client, accounts, "admin", "Yönetici");
        var summary = await client.GetFromJsonAsync<JsonElement>("/api/dashboard");
        Assert.Equal(242, summary.GetProperty("occupied").GetInt32());
        var lists = await client.GetFromJsonAsync<JsonElement>("/api/data");
        Assert.Equal(483,lists.GetProperty("charges").GetArrayLength());
        var students = await Post(client,"students/search",new { q="ipek şahin" });
        var first=students.GetProperty("items")[0];
        Assert.Equal("1042",first.GetProperty("number").GetString());
        var details=await client.GetFromJsonAsync<JsonElement>("/api/students/"+first.GetProperty("id").GetInt32());
        Assert.Equal("A / 101 / 02",details.GetProperty("student").GetProperty("label").GetString());
        var rooms=await Post(client,"rooms/search",new { q="B٢٠٤" });
        Assert.Equal(1,rooms.GetProperty("total").GetInt32());
        var roomId=rooms.GetProperty("items")[0].GetProperty("id").GetInt32();
        var room=await client.GetFromJsonAsync<JsonElement>("/api/rooms/"+roomId);
        Assert.Equal("B / 204",room.GetProperty("label").GetString());
        foreach(var path in new[]{"beds","availability","report"}) {
            var list=await client.GetFromJsonAsync<JsonElement>("/api/"+path);
            Assert.True(list.GetArrayLength()>0);
        }
        await CheckReports(client, db);
        await CheckLocationLabels(client);
        await CheckEditVersions(client, db, accounts);

        var studentId = await Read<int>(db, "SELECT Id FROM yys.Student WHERE [Number]='2300'");
        var bedId = await Read<int>(db, "SELECT BedId FROM yys.vBeds WHERE BlockCode=N'F' AND RoomNumber=N'121' AND BedCode=N'01' AND [State]=N'Boş'");
        var destination = await Read<int>(db, "SELECT BedId FROM yys.vBeds WHERE BlockCode=N'F' AND RoomNumber=N'121' AND BedCode=N'02' AND [State]=N'Boş'");
        var checkIn = new { studentId, bedId };
        using var noToken = await client.PostAsJsonAsync("/api/check-in", checkIn);
        Assert.Equal(HttpStatusCode.Forbidden, noToken.StatusCode);
        var problem = await noToken.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal("csrf", problem.GetProperty("code").GetString());
        await Post(client, "logout", new { }, HttpStatusCode.NoContent);
        using var ended = await client.GetAsync("/api/session");
        Assert.Equal(HttpStatusCode.Unauthorized, ended.StatusCode);
        await Login(client, accounts, "ogrenci", "Öğrenci");
        await Post(client, "check-in", checkIn, HttpStatusCode.Forbidden);
        Assert.Equal(0, await Read<int>(db, $"SELECT COUNT(*) FROM yys.Stay WHERE StudentId={studentId}"));
        await Post(client, "logout", new { }, HttpStatusCode.NoContent);
        await Login(client, accounts, "admin", "Yönetici");
        var staff = await Post(client, "staff", new { code="TEST99", name="İkinci Müdür" });
        var second = await Post(client, "accounts/manage", new { action="Yeni", username="ikinci",
            staffId=staff.GetProperty("id").GetInt32(), role="Yönetici" });
        accounts = JsonSerializer.SerializeToElement(accounts.EnumerateArray().Append(
            JsonSerializer.SerializeToElement(new { username="ikinci", password=second.GetProperty("initial").GetString() })));

        var version = await Read<byte[]>(db, $"SELECT [Version] FROM yys.Student WHERE Id={studentId}");
        var edit = new { id = studentId, number = "2300", firstName = "Kerem", lastName = "Güler",
            birthDate = "2004-09-22", phone = (string?)null, version };
        await Post(client, "students", edit);
        await Post(client, "students", edit with { lastName = "Değişmemeli" }, HttpStatusCode.Conflict);
        Assert.Equal("Güler", await Read<string>(db, $"SELECT LastName FROM yys.Student WHERE Id={studentId}"));

        var registration = await Post(client, "check-in", checkIn);
        var stayId = registration.GetProperty("id").GetInt32();
        Assert.Equal(studentId, await Read<int>(db, $"SELECT StudentId FROM yys.Stay WHERE Id={stayId} AND EndAt IS NULL"));
        var placementId = await Read<int>(db,
            $"SELECT Id FROM yys.Placement WHERE StayId={stayId} AND BedId={bedId} AND EndAt IS NULL");
        await Post(client, "transfer", new { placementId, bedId = destination });
        Assert.Equal(1, await Read<int>(db, $"""
            SELECT COUNT(*) FROM yys.Placement p JOIN yys.Placement n ON n.StayId=p.StayId
            WHERE p.Id={placementId} AND p.EndAt=n.StartAt AND n.BedId={destination} AND n.EndAt IS NULL
            """));
        Assert.Equal(0, await Read<int>(db, $"SELECT COUNT(*) FROM yys.Placement WHERE BedId={bedId} AND EndAt IS NULL"));

        var chargeId = await Read<int>(db, """
            SELECT c.Id FROM yys.Charge c JOIN yys.Stay s ON s.Id=c.StayId JOIN yys.Student u ON u.Id=s.StudentId
            WHERE u.[Number]='2003' AND c.[Period]='20261001'
            """);
        var payment = new { chargeId, amount = 125.75m, requestKey = Guid.NewGuid() };
        await Post(client, "logout", new { }, HttpStatusCode.NoContent);
        await Login(client, accounts, "bina-a", "Bina Müdürü");
        await Post(client, "payment-intents", payment, HttpStatusCode.Forbidden);
        await Post(client, "payments", payment, HttpStatusCode.Forbidden);
        await Post(client, "logout", new { }, HttpStatusCode.NoContent);
        await Login(client, accounts, "ikinci", "Yönetici");
        await Post(client, "payment-intents", payment);
        var receipt = await Post(client, "payments", payment);
        var again = await Post(client, "payments", payment);
        Assert.Equal(receipt.GetProperty("id").GetInt32(), again.GetProperty("id").GetInt32());
        await Post(client, "payments", payment with { amount = 100m }, HttpStatusCode.Conflict);
        Assert.Equal(1, await Read<int>(db, $"SELECT COUNT(*) FROM yys.Payment WHERE ChargeId={chargeId}"));
        Assert.Equal(874.25m, await Read<decimal>(db, $"SELECT Balance FROM yys.vBalances WHERE ChargeId={chargeId}"));
        await Post(client, $"payment-intents/{payment.requestKey}/acknowledge", new { });

        // Sıralı çalışır. İlk durum raporlarından önce hiçbir örnek yatak değişmemelidir.
        using var restricted = new HttpClient(new HttpClientHandler {AllowAutoRedirect=false}) {BaseAddress=url};
        await Login(restricted, accounts, "bina-a", "Bina Müdürü");
        await CheckOut02(db, url, accounts, restricted);
        await PaymentIntent03(db, url, accounts, client);
    }

    async Task CheckReports(HttpClient client, SqlConnection db)
    {
        await ReportDay06(client, db);
        // Rapor dosyaları yerine temel tablolardan bağımsız kontrol toplamları.
        string[] counts =
        [
            "SELECT COUNT(*) FROM yys.Placement WHERE EndAt IS NULL",
            "SELECT COUNT(*) FROM yys.Room",
            """
            SELECT COUNT(*) FROM yys.Room r WHERE r.Enabled=1
            AND EXISTS(SELECT 1 FROM yys.Bed b WHERE b.RoomId=r.Id AND b.Enabled=1)
            AND NOT EXISTS(SELECT 1 FROM yys.Bed b WHERE b.RoomId=r.Id AND b.Enabled=1
                           AND NOT EXISTS(SELECT 1 FROM yys.Placement p WHERE p.BedId=b.Id AND p.EndAt IS NULL))
            """,
            "SELECT (SELECT COUNT(*) FROM yys.Student)-(SELECT COUNT(*) FROM yys.Stay WHERE EndAt IS NULL)",
            "SELECT COUNT(*) FROM yys.Placement WHERE StayId IN (SELECT Id FROM yys.Stay WHERE StudentId=(SELECT Id FROM yys.Student WHERE [Number]='1043'))",
            "SELECT COUNT(*) FROM yys.Student",
            """
            SELECT COUNT(*) FROM yys.Charge c WHERE c.IssuedAt<'20261016' AND DueDate<'20261015' AND c.Amount>ISNULL((
              SELECT SUM(p.Amount) FROM yys.Payment p WHERE p.ChargeId=c.Id AND p.PaidAt<'20261016'
              AND NOT EXISTS(SELECT 1 FROM yys.PaymentReversal r WHERE r.PaymentId=p.Id AND r.ReversedAt<'20261016')),0)
            """,
            "SELECT COUNT(*) FROM (SELECT AVG(Amount) AS Ortalama FROM yys.Payment) q",
            """
            DECLARE @at datetime2(3)='2026-10-15T12:00:00';
            WITH History AS (
                SELECT LeaveRequestId,[Status],
                       ROW_NUMBER() OVER (PARTITION BY LeaveRequestId ORDER BY ChangedAt DESC, Id DESC) rn
                FROM yys.LeaveStatusHistory WHERE ChangedAt<=@at
            )
            SELECT COUNT(*) FROM History h JOIN yys.LeaveRequest l ON l.Id=h.LeaveRequestId
            JOIN yys.Stay s ON s.Id=l.StayId
            WHERE h.rn=1 AND h.[Status]=N'Onaylandı' AND l.StartAt<=@at AND @at<l.EndAt
            AND s.StartAt<=@at AND (s.EndAt IS NULL OR s.EndAt>@at)
            """,
            "SELECT COUNT(*) FROM yys.Stay WHERE EndAt IS NULL",
            "SELECT COUNT(*) FROM yys.Staff",
            """
            SELECT COUNT(*) FROM yys.Stay h WHERE EndAt>='20260901' AND EndAt<'20261101'
            AND EXISTS(SELECT 1 FROM yys.Charge c WHERE c.StayId=h.Id AND c.Amount>ISNULL((
                SELECT SUM(p.Amount) FROM yys.Payment p WHERE p.ChargeId=c.Id
                AND NOT EXISTS(SELECT 1 FROM yys.PaymentReversal r WHERE r.PaymentId=p.Id)),0))
            """
        ];
        for (var i = 1; i <= counts.Length; ++i)
        {
            var report = await client.GetFromJsonAsync<JsonElement>($"/api/reports/{i}");
            var expected = await Read<int>(db, counts[i-1]);
            output.WriteLine($"Q{i:00} SQL={expected} HTTP={report.GetArrayLength()}");
            Assert.Equal(expected, report.GetArrayLength());
            decimal Sum(string key) => report.EnumerateArray().Sum(row => row.GetProperty(key).GetDecimal());
            switch (i)
            {
                case 2:
                    Assert.Equal(242m, Sum("dolu"));
                    Assert.Equal(138m, Sum("boş"));
                    break;
                case 6:
                    Assert.Equal(await Read<decimal>(db, "SELECT SUM(Amount) FROM yys.Charge"), Sum("tahakkuk"));
                    Assert.Equal(await Read<decimal>(db, "SELECT SUM(Amount) FROM yys.Payment WHERE Id NOT IN (SELECT PaymentId FROM yys.PaymentReversal)"), Sum("net ödeme"));
                    Assert.Equal(122100m, Sum("bakiye"));
                    break;
                case 7:
                    Assert.Equal(122100m, Sum("kalan"));
                    break;
                case 8:
                    Assert.Equal(await Read<int>(db, "SELECT COUNT(*) FROM yys.Payment WHERE Id NOT IN (SELECT PaymentId FROM yys.PaymentReversal)"),
                        report[0].GetProperty("adet").GetInt32());
                    Assert.Equal(300m, Sum("enAz"));
                    Assert.Equal(1000m, Sum("enCok"));
                    break;
                case 11:
                    Assert.Equal(3m, Sum("gorevSayisi"));
                    break;
                case 12:
                    Assert.Equal(400m, Sum("kalan"));
                    break;
            }
        }
    }
}
