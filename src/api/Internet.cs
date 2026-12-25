using Dapper;
using System.Data;
using System.Text.Json.Serialization;

public static class Internet
{
    [JsonUnmappedMemberHandling(JsonUnmappedMemberHandling.Disallow)]
    public sealed record Change(string Status, int? Id, string? Version, string? Reason, string? TermsVersion);

    public static void MapInternet(this RouteGroupBuilder api)
    {
        Register(api.MapGroup("/internet").RequireAuthorization(p => p.RequireRole("Yönetici","Öğrenci")),false);
        Register(api.MapGroup("/building/internet").RequireAuthorization(p => p.RequireRole("Bina Müdürü")),true);
    }

    private static void Register(RouteGroupBuilder group,bool local)
    {
        group.MapGet("", async (int page, string? q, int? blockId, string? status, DateOnly? from, DateOnly? until,
            System.Security.Claims.ClaimsPrincipal user, Db db, CancellationToken ct) =>
        {
            if (page < 1) throw new ApiError(400,"invalid","Sayfa geçersiz.");
            await using var cn = await db.OpenAsync(ct);
            if (!user.IsInRole("Öğrenci"))
            {
                if (q?.Length > 100 || blockId is <= 0 || status?.Length > 20 || from > until)
                    throw new ApiError(400,"invalid","Arama, bina ve tarih aralığını kontrol edin.");
                var args = new { page, Q = q?.Trim() ?? "", blockId, status,
                    From = from?.ToDateTime(TimeOnly.MinValue), Until = until?.ToDateTime(TimeOnly.MinValue) };
                using var desk = await cn.QueryMultipleAsync(new CommandDefinition("yys.usp_InternetDesk",
                    args, commandType: CommandType.StoredProcedure, cancellationToken: ct));
                return Results.Ok(new {
                    eligibility = await desk.ReadSingleAsync(), items = await desk.ReadAsync(),
                    events = await desk.ReadAsync(), blocks = await desk.ReadAsync(),
                    report = await desk.ReadAsync(), issueCounts = await desk.ReadSingleAsync(),
                    issues = await desk.ReadAsync(), replies = await desk.ReadAsync()
                });
            }
            using var rows = await cn.QueryMultipleAsync(new CommandDefinition(local ? "yys.usp_BlockInternetList" : "yys.usp_InternetList",
                new { Page = page }, commandType: CommandType.StoredProcedure, cancellationToken: ct));
            return Results.Ok(new { eligibility = await rows.ReadSingleAsync(), items = await rows.ReadAsync(), events = await rows.ReadAsync() });
        });
        group.MapPost("", async (Change input, Db db, CancellationToken ct) =>
        {
            var version = input.Version == null ? null : Convert.FromBase64String(input.Version);
            if (input.Id == null ? local || input.TermsVersion != "demo-1" || input.Status != "Bekliyor" || input.Reason != null || version != null :
                input.Id <= 0 || input.TermsVersion != null || version is not {Length:8} ||
                input.Status is not ("Etkin" or "Askıda" or "İptal" or "Reddedildi") ||
                string.IsNullOrWhiteSpace(input.Reason) || input.Reason.Length > 400)
                throw new ApiError(400,"invalid","Kullanım koşullarını ve işlem bilgilerini kontrol edin.");
            await using var cn = await db.OpenAsync(ct);
            return Results.Ok(await cn.QuerySingleAsync(new CommandDefinition(local ? "yys.usp_BlockInternet" : "yys.usp_Internet",
                new { input.Id, Version = version, input.Status, Reason = input.Reason?.Trim(), input.TermsVersion },
                commandType: CommandType.StoredProcedure, cancellationToken: ct)));
        });
    }
}
