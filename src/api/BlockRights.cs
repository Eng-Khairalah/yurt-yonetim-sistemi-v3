using Dapper;
using System.Data;

internal static class BlockRights
{
    public sealed record Change(int AccountId, byte[] Version, string Capability, bool? Granted);

    public static void MapBlockRights(this RouteGroupBuilder api, RouteGroupBuilder administration)
    {
        var building=api.MapGroup("/building").RequireAuthorization(p=>p.RequireRole("Bina Müdürü"));
        building.MapGet("/shifts", async (Db db,CancellationToken ct) =>
        {
            await using var cn=await db.OpenAsync(ct);
            using var rows=await cn.QueryMultipleAsync(new CommandDefinition("yys.usp_BlockShifts",
                commandType:CommandType.StoredProcedure,cancellationToken:ct));
            return Results.Ok(new {items=await rows.ReadAsync(),duties=await rows.ReadAsync()});
        });
        building.MapPost("/shifts", (AssignmentInput input,Db db,CancellationToken ct) =>
            new WriteService(db,ct).ScheduleLocal(input));
        building.MapGet("/operations", Operations);
        building.MapPost("/gate", RecordGate);
        var moves=building.MapGroup("/transfer").RequireAuthorization(p=>p.RequireClaim("move","1"));
        moves.MapGet("/{placementId}", async (int placementId, Db db, CancellationToken ct) =>
        {
            await using var cn=await db.OpenAsync(ct);
            return Results.Ok(await cn.QueryAsync(new CommandDefinition("yys.usp_BlockTargets",
                new {placementId},commandType:CommandType.StoredProcedure,cancellationToken:ct)));
        });
        moves.MapPost("", async (Transfer input, Db db, CancellationToken ct) =>
        {
            await using var cn=await db.OpenAsync(ct);
            return Results.Ok(await cn.QuerySingleAsync(new CommandDefinition("yys.usp_BlockTransfer",
                input,commandType:CommandType.StoredProcedure,cancellationToken:ct)));
        });
        api.MapGet("/building/rights",(Db db,CancellationToken ct)=>Read(null,db,ct))
            .RequireAuthorization(p=>p.RequireRole("Bina Müdürü"));
        administration.MapGet("/accounts/{id}/rights",(int id,Db db,CancellationToken ct)=>Read(id,db,ct));
        administration.MapPost("/accounts/rights",Save);
    }

    public sealed record Gate(int PlacementId,string Direction);
    public sealed record Transfer(int PlacementId,int BedId);
    static async Task<IResult> RecordGate(Gate input,Db db,CancellationToken ct)
    {
        if (input.PlacementId<=0 || input.Direction is not ("Giriş" or "Çıkış"))
            throw new ApiError(400,"invalid","Geçiş bilgilerini kontrol edin.");
        await using var cn=await db.OpenAsync(ct);
        return Results.Ok(await cn.QuerySingleAsync(new CommandDefinition("yys.usp_BlockGate",
            input,commandType:CommandType.StoredProcedure,cancellationToken:ct)));
    }

    static async Task<IResult> Operations(string capability,int page,string? q,Db db,CancellationToken ct)
    {
        if (capability is not ("Mali" or "Geçiş" or "Rapor") || page<1 || q?.Length>100)
            throw new ApiError(400,"invalid","İşlemi ve sayfayı kontrol edin.");
        await using var cn=await db.OpenAsync(ct);
        using var rows=await cn.QueryMultipleAsync(new CommandDefinition("yys.usp_BlockOperations",
            new {capability,page,q=string.IsNullOrWhiteSpace(q)?null:q.Trim()},commandType:CommandType.StoredProcedure,cancellationToken:ct));
        var summary=capability=="Rapor" ? await rows.ReadSingleAsync() : null;
        var items=await rows.ReadAsync();
        var details=capability=="Geçiş" ? null : await rows.ReadAsync();
        return Results.Ok(new {summary,items,details});
    }

    static async Task<IResult> Read(int? accountId,Db db,CancellationToken ct)
    {
        if(accountId is <=0) throw new ApiError(400,"invalid","Hesap geçersiz.");
        await using var cn=await db.OpenAsync(ct);
        return Results.Ok(await cn.QueryAsync(new CommandDefinition("yys.usp_BlockRights",
            new {accountId},commandType:CommandType.StoredProcedure,cancellationToken:ct)));
    }

    static async Task<IResult> Save(Change input,Db db,CancellationToken ct)
    {
        if(input.AccountId<=0 || input.Version is not {Length:8} || input.Granted==null ||
            input.Capability is not ("Mali" or "Geçiş" or "Personel" or "Rapor" or "İnternet" or "Başvuru"))
            throw new ApiError(400,"invalid","Hesabı, yetkiyi ve sürümü kontrol edin.");
        await using var cn=await db.OpenAsync(ct);
        return Results.Ok(await cn.QuerySingleAsync(new CommandDefinition("yys.usp_SetBlockRight",
            input,commandType:CommandType.StoredProcedure,cancellationToken:ct)));
    }
}
