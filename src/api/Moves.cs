using Dapper;
using System.Data;
using System.Text.Json.Serialization;

public static class Moves
{
    [JsonUnmappedMemberHandling(JsonUnmappedMemberHandling.Disallow)]
    public sealed record Command(string Action, string Reason, int? Id, string? Version, int? PlacementId, int? BedId);

    public static void MapMoves(this RouteGroupBuilder api)
    {
        api.MapGet("/moves", async (int page, int? source, Db db, CancellationToken ct) =>
        {
            if (page < 1) throw new ApiError(400, "invalid", "Sayfa geçersiz.");
            await using var cn = await db.OpenAsync(ct);
            using var rows = await cn.QueryMultipleAsync(new CommandDefinition("yys.usp_Moves",
                new { Page = page, source }, commandType: CommandType.StoredProcedure, cancellationToken: ct));
            return Results.Ok(new { current = await rows.ReadSingleAsync(), items = await rows.ReadAsync(), beds = await rows.ReadAsync(), rooms = await rows.ReadAsync() });
        });
        api.MapPost("/moves", async (Command input, Db db, CancellationToken ct) =>
        {
            var version = input.Version == null ? null : Convert.FromBase64String(input.Version);
            if (string.IsNullOrWhiteSpace(input.Reason) || input.Reason.Length > 400 ||
                (input.Action == "Gönder" ? input.Id != null || version != null || input.PlacementId is not > 0 || input.BedId is not > 0 :
                 input.Action is not ("Geri çekildi" or "Onaylandı" or "Reddedildi") || input.Id is not > 0 ||
                 version is not { Length: 8 } || input.PlacementId != null || input.BedId != null))
                throw new ApiError(400, "invalid", "Yatak seçimini ve gerekçeyi kontrol edin.");
            await using var cn = await db.OpenAsync(ct);
            return Results.Ok(await cn.QuerySingleAsync(new CommandDefinition("yys.usp_Move",
                new { input.Action, Reason = input.Reason.Trim(), input.Id, Version = version, input.PlacementId, input.BedId },
                commandType: CommandType.StoredProcedure, cancellationToken: ct)));
        });
    }
}
