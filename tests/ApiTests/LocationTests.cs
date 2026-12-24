using System.Net.Http.Json;
using System.Text.Json;
using Xunit;

public sealed partial class ApiTests
{
    static async Task CheckLocationLabels(HttpClient client)
    {
        async Task<int> Add(string path, object fields) =>
            (await Post(client, path, fields)).GetProperty("id").GetInt32();

        async Task<JsonElement[]> Search(string resource, string q)
        {
            var result = await Post(client, resource + "/search", new { q });
            return result.GetProperty("items").EnumerateArray().ToArray();
        }

        var blockId = await Add("blocks", new { code = "A1", name = "Etiket denemesi" });
        var roomId = await Add("rooms", new { blockId, number = "01" });
        var bedId = await Add("beds", new { roomId, code = "02" });
        foreach (var term in new[] { "A101", "A101-02", "A١٠١" })
            Assert.Equal(2, (await Search("rooms", term)).Length);
        var room = Assert.Single(await Search("rooms", "A1 / 01 / 02"));
        Assert.Equal(roomId, room.GetProperty("id").GetInt32());
        Assert.Equal("A1 / 01", room.GetProperty("label").GetString());
        Assert.Empty(await Search("rooms", "A1/01/03"));
        Assert.Equal("A / 101", Assert.Single(await Search("rooms", "A/101"))
            .GetProperty("label").GetString());

        var special = await Add("blocks", new { code = "A / B", name = "Ayraç denemesi" });
        var specialRoom = await Add("rooms", new { blockId = special, number = @"C\1" });
        var specialBed = await Add("beds", new { roomId = specialRoom, code = "0/2" });
        var escaped = Assert.Single(await Search("rooms", @"A \/ B / C\\1 / 0\/2"));
        Assert.Equal(specialRoom, escaped.GetProperty("id").GetInt32());
        Assert.Equal(@"A \/ B / C\\1", escaped.GetProperty("label").GetString());
        var beds = await client.GetFromJsonAsync<JsonElement>("/api/beds?roomId=" + specialRoom);
        var item = Assert.Single(beds.EnumerateArray());
        Assert.Equal(specialBed, item.GetProperty("bedId").GetInt32());
        Assert.Equal(@"A \/ B / C\\1 / 0\/2", item.GetProperty("label").GetString());

        var student = Assert.Single(await Search("students", "2173"));
        var placementId = student.GetProperty("placementId").GetInt32();
        await Post(client, "transfer", new { placementId, bedId });
        Assert.Equal(2, (await Search("students", "A101-02")).Length);
        var first = Assert.Single(await Search("students", "A / 101 / 02"));
        var other = Assert.Single(await Search("students", "A1/01/02"));
        Assert.Equal("1042", first.GetProperty("number").GetString());
        Assert.Equal("2173", other.GetProperty("number").GetString());
        Assert.Equal("A1 / 01 / 02", other.GetProperty("label").GetString());
        Assert.Equal(bedId, other.GetProperty("bedId").GetInt32());
        Assert.NotEqual(bedId, first.GetProperty("bedId").GetInt32());

        var rows = await client.GetFromJsonAsync<JsonElement>("/api/reports/1");
        foreach (var (number, building, roomCode) in new[] { ("1042", "A", "101"), ("2173", "A1", "01") })
        {
            var row = rows.EnumerateArray().Single(r => r.GetProperty("öğrenci no").GetString() == number);
            Assert.Equal(building, row.GetProperty("bina").GetString());
            Assert.Equal(roomCode, row.GetProperty("oda").GetString());
            Assert.Equal("02", row.GetProperty("yatak").GetString());
        }
    }
}
