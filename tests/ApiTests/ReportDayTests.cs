using System.Globalization;
using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using Microsoft.Data.SqlClient;
using Xunit;

public sealed partial class ApiTests
{
    // M06 • Karşılaştırma makinenin yerel saatine değil SQL'in İstanbul gününe dayanır.
    async Task ReportDay06(HttpClient client, SqlConnection db)
    {
        DateTime today = await Read<DateTime>(db, "SELECT CONVERT(date,yys.LocalNow())");
        int blockId = await Read<int>(db, "SELECT Id FROM yys.Block WHERE Code=N'A'");
        string Day(int delta) => today.AddDays(delta).ToString("yyyy-MM-dd", CultureInfo.InvariantCulture);
        string path = $"/api/report?blockId={blockId}";

        async Task<string> Rows(string? date)
        {
            using var response = await client.GetAsync(path + (date is null ? "" : "&asOf=" + date));
            Assert.Equal(HttpStatusCode.OK, response.StatusCode);
            var rows = await response.Content.ReadFromJsonAsync<JsonElement>();
            Assert.NotEmpty(rows.EnumerateArray());
            Assert.All(rows.EnumerateArray(), row => Assert.Equal("A", row.GetProperty("bina").GetString()));
            return rows.GetRawText();
        }

        await Rows(Day(-1));
        Assert.Equal(await Rows(Day(0)), await Rows(null));
        foreach (var date in new[] { Day(1), "2099-01-01", "9999-12-31" })
        {
            using var response = await client.GetAsync(path + "&asOf=" + date);
            Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
            var problem = await response.Content.ReadFromJsonAsync<JsonElement>();
            Assert.Equal("report_day", problem.GetProperty("code").GetString());
            Assert.Equal("İstanbul saatine göre bugün veya daha eski bir gün seçin.",
                problem.GetProperty("title").GetString());
        }
        foreach (var date in new[] { "2025-02-29", "2026-2-1", "2026-01-01T00:00:00" })
        {
            using var response = await client.GetAsync(path + "&asOf=" + date);
            Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
            var problem = await response.Content.ReadFromJsonAsync<JsonElement>();
            Assert.Equal("invalid_input", problem.GetProperty("code").GetString());
        }
        output.WriteLine("M06 • Dün ve bugün uygun. Gün yoksa bugün. Gelecek ve hatalı tarihler 400.");
    }
}
