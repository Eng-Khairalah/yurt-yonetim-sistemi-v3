using System.Data;
using System.Security.Cryptography;
using System.Text.Json;
using Dapper;
using Microsoft.AspNetCore.DataProtection;
using Microsoft.AspNetCore.WebUtilities;

public sealed record CheckOutLeave(int Id, string Status, DateTime StartAt, DateTime EndAt, byte[] Version);
public sealed record CheckOutPreview(int StayId, int StudentId, DateTime StartAt, int PlacementId, int BedId,
    int BlockId, string BlockCode, string RoomNumber, string BedCode, string Label,
    decimal StayBalance, decimal Balance, CheckOutLeave[] Leaves, string? Preview = null, int? MoveId = null, string? InternetStatus = null);

public static class CheckOutEndpoints
{
    private sealed record Snapshot(string Facts, byte[] Stamp);

    public static void MapCheckOut(this RouteGroupBuilder api, params string[] roles)
    {
        api.MapGet("/check-out/{stayId:int}/preview", Preview)
            .RequireAuthorization(p => p.RequireRole(roles))
            .ProducesProblem(400).ProducesProblem(401).ProducesProblem(403)
            .ProducesProblem(409).ProducesProblem(503);

        api.MapPost("/check-out", Commit)
            .RequireAuthorization(p => p.RequireRole(roles))
            .ProducesProblem(400).ProducesProblem(401).ProducesProblem(403)
            .ProducesProblem(409).ProducesProblem(503);
    }

    // SQL özeti işlemi yapan hesapla ve konaklama ile bağlıdır.
    // Tarayıcı yalnızca bu amaç ve veritabanına özgü, süreli bir onay anahtarı görür.
    private static ITimeLimitedDataProtector Protector(IDataProtectionProvider provider) =>
        provider.CreateProtector("Yys.CheckOut.v1", Db.Database).ToTimeLimitedDataProtector();

    private static async Task<CheckOutPreview> Preview(int stayId, Db db, IDataProtectionProvider provider,
        CancellationToken ct)
    {
        if (stayId <= 0) throw new ApiError(400, "validation", "Geçerli bir konaklama seçin.");
        await using var cn = await db.OpenAsync(ct);
        var row = await cn.QuerySingleAsync<Snapshot>(new CommandDefinition("yys.usp_CheckOutPreview",
            new { StayId = stayId }, commandType: CommandType.StoredProcedure, cancellationToken: ct));
        var facts = JsonSerializer.Deserialize<CheckOutPreview>(row.Facts)
            ?? throw new ApiError(503, "database", "Ayrılış bilgileri okunamadı.");
        var token = Protector(provider).Protect(row.Stamp, TimeSpan.FromMinutes(15));
        // FOR JSON PATH boş alt sorgunun özelliğini atlayabilir.
        return facts with { Leaves = facts.Leaves ?? [], Preview = WebEncoders.Base64UrlEncode(token) };
    }

    private static Task<WriteResult> Commit(CheckOutInput input, Db db, IDataProtectionProvider provider,
        CancellationToken ct)
    {
        if (string.IsNullOrWhiteSpace(input.Preview) || input.Preview.Length > 512)
            throw new ApiError(400, "validation", "Ayrılış önizlemesini açıp kontrol edin.");
        byte[] stamp;
        try
        {
            stamp = Protector(provider).Unprotect(WebEncoders.Base64UrlDecode(input.Preview), out _);
        }
        catch (Exception e) when (e is CryptographicException or FormatException)
        {
            throw new ApiError(409, "stale", "Ayrılış önizlemesini yenileyip tekrar onaylayın.");
        }
        return new WriteService(db, ct).CheckOut(input, stamp);
    }
}
