using Dapper;
using System.Data;
using System.Text.Json.Serialization;

public static class Tickets
{
    [JsonUnmappedMemberHandling(JsonUnmappedMemberHandling.Disallow)]
    public sealed record Ticket(string Body, string? Kind, string? Category, string? Subject, int? Id, string? Version, string? Status, string? Share = null);

    public static void MapTickets(this RouteGroupBuilder api)
    {
        Register(api.MapGroup("/tickets").RequireAuthorization(p => p.RequireRole("Yönetici", "Öğrenci")), false);
        Register(api.MapGroup("/building/tickets").RequireAuthorization(p => p.RequireRole("Bina Müdürü")), true);
    }

    private static void Register(RouteGroupBuilder group, bool local)
    {
        group.MapGet("", async (int page, Db db, CancellationToken ct) =>
        {
            if (page < 1) throw new ApiError(400,"invalid","Sayfa geçersiz.");
            await using var cn = await db.OpenAsync(ct);
            using var rows = await cn.QueryMultipleAsync(new CommandDefinition(local ? "yys.usp_BlockTickets" : "yys.usp_Tickets",
                new { Page = page }, commandType: CommandType.StoredProcedure, cancellationToken: ct));
            return Results.Ok(new { items = await rows.ReadAsync(), replies = await rows.ReadAsync() });
        });
        group.MapPost("", async (Ticket t, Db db, CancellationToken ct) =>
        {
            var version = t.Version == null ? null : Convert.FromBase64String(t.Version);
            if ((local && t.Id == null) || (t.Share != null && (t.Share != "Bina" || t.Id != null)) ||
                string.IsNullOrWhiteSpace(t.Body) || t.Body.Length > 2000 ||
                (t.Id == null ? version != null || t.Status != null || t.Kind is not ("Şikâyet" or "Öneri" or "Arıza Bildirimi") ||
                    string.IsNullOrWhiteSpace(t.Category) || t.Category.Length > 40 || string.IsNullOrWhiteSpace(t.Subject) || t.Subject.Length > 120 :
                    t.Id <= 0 || version is not { Length: 8 } || t.Status is not ("Alındı" or "İşlemde" or "Çözüldü" or "Kapandı") ||
                    t.Kind != null || t.Subject != null || t.Category != null))
                throw new ApiError(400,"invalid","Başvuru bilgilerini kontrol edin.");
            await using var cn = await db.OpenAsync(ct);
            var args = new DynamicParameters(new { t.Id, Version = version, t.Status, t.Kind,
                Category = t.Category?.Trim(), Subject = t.Subject?.Trim(), Body = t.Body.Trim() });
            if (!local) args.Add("Share", t.Share == "Bina");
            return Results.Ok(await cn.QuerySingleAsync(new CommandDefinition(local ? "yys.usp_BlockTicket" : "yys.usp_Ticket",
                args,
                commandType: CommandType.StoredProcedure, cancellationToken: ct)));
        });
    }
}
