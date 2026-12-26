using Dapper;
using System.Data;
using System.Text.Json.Serialization;

public static class PortalLeaves
{
    [JsonUnmappedMemberHandling(JsonUnmappedMemberHandling.Disallow)]
    public sealed record Command(string Action,int? Id,string? Version,DateTime? StartAt,DateTime? EndAt,string? Reason,string? RejectionReason);

    public static string? Rejection(string action, string? reason)
    {
        if (action == "Reddedildi" ? string.IsNullOrWhiteSpace(reason) || reason.Length > 240 : reason != null)
            throw new ApiError(400, "rejection", "Yalnız ret kararında 1–240 karakterlik gerekçe yazın.");
        return reason?.Trim();
    }

    public sealed record Managed(string Action, int? PlacementId, int? StayId, int? Id, string? Version,
        DateTime? StartAt, DateTime? EndAt, string? Reason);

    private static async Task<IResult> Drafts(int placementId, Db db, CancellationToken ct)
    {
        await using var cn = await db.OpenAsync(ct);
        return Results.Ok(await cn.QueryAsync(new CommandDefinition("yys.usp_ResidentDrafts",
            new { placementId }, commandType: CommandType.StoredProcedure, cancellationToken: ct)));
    }

    private static async Task<IResult> Manage(Managed input, Db db, CancellationToken ct)
    {
        var version = input.Version is null ? null : Convert.FromBase64String(input.Version);
        if (input.Action is not ("Taslak" or "Gönder" or "İptal") || input.Id is <=0 ||
            (input.Id is null) != (version is null) || version is {Length:not 8} ||
            input.Action != "İptal" && (input.StartAt?.Kind != DateTimeKind.Unspecified ||
            input.EndAt?.Kind != DateTimeKind.Unspecified || input.Reason?.Length > 240 ||
            string.IsNullOrWhiteSpace(input.Reason)))
            throw new ApiError(400,"invalid","İzin bilgilerini kontrol edin.");
        await using var cn = await db.OpenAsync(ct);
        var args = new DynamicParameters(new { input.Action, input.PlacementId, input.StayId, input.Id,
            version, Reason = input.Reason?.Trim() });
        args.Add("StartAt", input.StartAt, DbType.DateTime2, scale:3);
        args.Add("EndAt", input.EndAt, DbType.DateTime2, scale:3);
        return Results.Ok(await cn.QuerySingleAsync(new CommandDefinition("yys.usp_ManagedLeave",
            args, commandType:CommandType.StoredProcedure, cancellationToken:ct)));
    }

    public static void MapPortalLeaves(this RouteGroupBuilder api)
    {
        api.MapGet("/leave-policy", async (Db db, CancellationToken ct) =>
        {
            await using var cn = await db.OpenAsync(ct);
            return Results.Ok(await cn.QuerySingleAsync(new CommandDefinition("yys.usp_LeavePolicy",
                commandType: CommandType.StoredProcedure, cancellationToken: ct)));
        });
        api.MapGet("/building/drafts",Drafts).RequireAuthorization(p=>p.RequireRole("Bina Müdürü"));
        api.MapPost("/managed-leaves",Manage).RequireAuthorization(p=>p.RequireRole("Yönetici","Bina Müdürü"));
        var routes=api.MapGroup("/portal/leaves").RequireAuthorization(p=>p.RequireRole("Öğrenci","Bina Müdürü"));
        routes.MapGet("",List);
        routes.MapPost("",Save);
    }

    private static async Task<IResult> List(int page,string? q,string? status,DateTime? first,DateTime? last,Db db,CancellationToken ct)
    {
        if(page<1 || q?.Length>100 || first>last || status is not (null or "Bekliyor" or "Taslak" or "İptal" or "Onaylandı" or "Reddedildi"))
            throw new ApiError(400,"invalid","Sayfayı ve izin filtrelerini kontrol edin.");
        await using var cn=await db.OpenAsync(ct);
        using var rows=await cn.QueryMultipleAsync(new CommandDefinition("yys.usp_PortalLeaves",
            new {page,q=string.IsNullOrWhiteSpace(q)?null:q.Trim(),status,first,last},commandType:CommandType.StoredProcedure,cancellationToken:ct));
        return Results.Ok(new {items=await rows.ReadAsync(),timeline=await rows.ReadAsync()});
    }

    private static async Task<IResult> Save(Command input,Db db,CancellationToken ct)
    {
        var version=input.Version is null?null:Convert.FromBase64String(input.Version);
        if(input.Action is not ("Sil" or "Gönder" or "Geri çek" or "Taslak" or "Onaylandı" or "Reddedildi")
           || input.Id is <=0 || input.Reason?.Length>240 || version is {Length:not 8}
           || (input.Id==null ? input.StartAt?.Kind!=DateTimeKind.Unspecified || input.EndAt?.Kind!=DateTimeKind.Unspecified ||
               string.IsNullOrWhiteSpace(input.Reason) || version!=null :
               input.StartAt!=null || input.EndAt!=null || input.Reason!=null || version==null))
            throw new ApiError(400,"invalid","Talep bilgilerini kontrol edin.");
        await using var cn=await db.OpenAsync(ct);
        return Results.Ok(await cn.QuerySingleAsync(new CommandDefinition("yys.usp_PortalLeave",
            new {input.Action,input.Id,version,input.StartAt,input.EndAt,Reason=input.Reason?.Trim(),
                RejectionReason=Rejection(input.Action,input.RejectionReason)},
            commandType:CommandType.StoredProcedure,cancellationToken:ct)));
    }
}
