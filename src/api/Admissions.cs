using System.Data;
using System.Text.Json.Serialization;
using Dapper;

public static class Admissions
{
    [JsonUnmappedMemberHandling(JsonUnmappedMemberHandling.Disallow)]
    public sealed record Assign(int Id, string Version, int BlockId);
    [JsonUnmappedMemberHandling(JsonUnmappedMemberHandling.Disallow)]
    public sealed record Admit(int Id, string Version, int BedId);

    [JsonUnmappedMemberHandling(JsonUnmappedMemberHandling.Disallow)]
    public sealed record Reject(int Id, string Version, string Reason);

    public static void MapAdmissions(this RouteGroupBuilder api)
    {
        api.MapPost("/admissions", async (Assign input, Db db, CancellationToken ct) =>
        {
            var version = Parse(input.Id, input.BlockId, input.Version);
            await using var cn = await db.OpenAsync(ct);
            return Results.Ok(await cn.QuerySingleAsync(new CommandDefinition("yys.usp_AssignAdmission",
                new { input.Id, input.BlockId, Version = version }, commandType: CommandType.StoredProcedure, cancellationToken: ct)));
        }).RequireAuthorization(p => p.RequireRole("Yönetici"));

        var local = api.MapGroup("/building/admissions").RequireAuthorization(p => p.RequireRole("Bina Müdürü"));
        local.MapGet("", async (int page, Db db, CancellationToken ct) =>
        {
            if (page < 1) throw new ApiError(400,"invalid","Sayfa geçersiz.");
            await using var cn = await db.OpenAsync(ct);
            using var rows = await cn.QueryMultipleAsync(new CommandDefinition("yys.usp_Admissions",
                new { Page = page }, commandType: CommandType.StoredProcedure, cancellationToken: ct));
            return Results.Ok(new { items = await rows.ReadAsync(), beds = await rows.ReadAsync() });
        });
        local.MapGet("/student", async (int? admissionId, int? placementId, Db db, CancellationToken ct) =>
        {
            if ((admissionId == null) == (placementId == null) || admissionId is <=0 || placementId is <=0)
                throw new ApiError(400,"invalid","Tek bir kabul veya yerleşim seçin.");
            await using var cn = await db.OpenAsync(ct);
            var student = await cn.QuerySingleOrDefaultAsync<object>(new CommandDefinition("yys.usp_LocalStudent",
                new { admissionId, placementId }, commandType: CommandType.StoredProcedure, cancellationToken: ct));
            return Results.Ok(student ?? throw new ApiError(403,"forbidden","Öğrenci kapsam dışında."));
        });
        local.MapPost("/reject", async (Reject input, Db db, CancellationToken ct) =>
        {
            var version = Parse(input.Id, input.Id, input.Version);
            if (string.IsNullOrWhiteSpace(input.Reason) || input.Reason.Length>300)
                throw new ApiError(400,"invalid","Ret gerekçesi 1–300 karakter olmalıdır.");
            await using var cn = await db.OpenAsync(ct);
            return Results.Ok(await cn.QuerySingleAsync(new CommandDefinition("yys.usp_RejectAdmission",
                new { input.Id, Version = version, Reason = input.Reason.Trim() }, commandType: CommandType.StoredProcedure, cancellationToken: ct)));
        });
        local.MapPost("", async (Admit input, Db db, CancellationToken ct) =>
        {
            var version = Parse(input.Id, input.BedId, input.Version);
            await using var cn = await db.OpenAsync(ct);
            return Results.Ok(await cn.QuerySingleAsync(new CommandDefinition("yys.usp_Admit",
                new { input.Id, input.BedId, Version = version }, commandType: CommandType.StoredProcedure, cancellationToken: ct)));
        });
    }

    static byte[] Parse(int id, int target, string? input)
    {
        byte[] version = new byte[8];
        if (id <= 0 || target <= 0 || input is not { Length: 12 } ||
            !Convert.TryFromBase64String(input, version, out var length) || length != 8)
            throw new ApiError(400, "invalid", "Seçimi ve kayıt sürümünü kontrol edin.");
        return version;
    }
}
