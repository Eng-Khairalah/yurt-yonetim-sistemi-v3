using Dapper;
using System.Data;

public static class Notifications
{
    public static void MapNotifications(this RouteGroupBuilder api)
    {
        api.MapGet("/notifications", async (int page, bool? unreadOnly, Db db, CancellationToken ct) =>
        {
            if (page < 1) throw new ApiError(400, "invalid", "Sayfa geçersiz.");
            await using var cn = await db.OpenAsync(ct);
            var items = await cn.QueryAsync(new CommandDefinition("yys.usp_Notifications",
                new { page, UnreadOnly = unreadOnly ?? false }, commandType: CommandType.StoredProcedure, cancellationToken: ct));
            return Results.Ok(new { items });
        });
        api.MapPost("/notifications/read-all", async (Db db, CancellationToken ct) =>
        {
            await using var cn = await db.OpenAsync(ct);
            await cn.ExecuteAsync(new CommandDefinition("yys.usp_ReadNotification",
                new { Id = 0, All = true }, commandType: CommandType.StoredProcedure, cancellationToken: ct));
            return Results.NoContent();
        });
        api.MapPost("/notifications/{id:int}/read", async (int id, Db db, CancellationToken ct) =>
        {
            await using var cn = await db.OpenAsync(ct);
            await cn.ExecuteAsync(new CommandDefinition("yys.usp_ReadNotification",
                new { Id = id }, commandType: CommandType.StoredProcedure, cancellationToken: ct));
            return Results.NoContent();
        });
    }
}
