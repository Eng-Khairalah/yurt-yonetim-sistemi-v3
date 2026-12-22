using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using Microsoft.Data.SqlClient;
using Xunit;

public sealed partial class ApiTests
{
    // M02. Raporların başlangıç ölçümleri bittikten sonra benzersiz test kayıtları ekle.
    static async Task CheckEditVersions(HttpClient first, SqlConnection db, JsonElement accounts)
    {
        using var second = new HttpClient(new HttpClientHandler { AllowAutoRedirect = false })
        {
            BaseAddress = first.BaseAddress
        };
        var session = await first.GetFromJsonAsync<JsonElement>("/api/session");
        await Login(second, accounts, "admin", session.GetProperty("role").GetString()!);
        var tag = "M02" + Guid.NewGuid().ToString("N")[..9];
        foreach (var (path, table) in new[] { ("blocks", "Block"), ("staff", "Staff"), ("duties", "Duty") })
        {
            var edit = new Dictionary<string, object> { ["name"] = tag };
            if (table != "Duty") edit["code"] = tag;
            var created = await Post(first, path, edit);
            var id = created.GetProperty("id").GetInt32();
            edit["id"] = id;
            edit["name"] = tag + " ilk";
            var data = await second.GetFromJsonAsync<JsonElement>("/api/data");
            var version = data.GetProperty(path).EnumerateArray()
                .Single(r => r.GetProperty("id").GetInt32() == id).GetProperty("version").GetString()!;
            var versionSql = $"SELECT [Version] FROM yys.[{table}] WHERE Id={id}";
            Assert.Equal(Convert.FromBase64String(version), await Read<byte[]>(db, versionSql));
            await Post(second, path, edit, HttpStatusCode.BadRequest);
            edit["version"] = "eksik";
            await Post(second, path, edit, HttpStatusCode.BadRequest);
            edit["version"] = version;
            await Post(first, path, edit);
            var current = await Read<byte[]>(db, versionSql);
            Assert.NotEqual(version, Convert.ToBase64String(current));
            edit["name"] = tag + " eski";
            await Post(second, path, edit, HttpStatusCode.Conflict);
            Assert.Equal(current, await Read<byte[]>(db, versionSql));
            Assert.Equal(tag + " ilk", await Read<string>(db, $"SELECT [Name] FROM yys.[{table}] WHERE Id={id}"));
            Assert.Equal(1, await Read<int>(db, $"""
                SELECT COUNT(*) FROM yys.AuditEvent
                WHERE Entity=N'{table}' AND RecordId={id} AND [Action]=N'UPDATE'
                """));
        }
    }
}
