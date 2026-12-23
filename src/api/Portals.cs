using Dapper;

public static class Portals
{
    public static void MapPortals(this RouteGroupBuilder api)
    {
        var local=api.MapGroup("/building").RequireAuthorization(p=>p.RequireRole("Bina Müdürü"));
        local.MapGet("/rooms",Rooms);
        api.MapPost("/building/beds",ChangeBed).RequireAuthorization(p=>p.RequireRole("Yönetici"));
        var personal=api.MapGroup("/student").RequireAuthorization(p=>p.RequireRole("Öğrenci"));
        personal.MapPaymentIntents("Öğrenci");
        personal.MapPost("/payments", (PaymentInput input,Db db,CancellationToken ct)=>new WriteService(db,ct).Payment(input));
        personal.MapGet("/ledger", Ledger);
        api.MapPost("/building/residents", Building).RequireAuthorization(p => p.RequireRole("Bina Müdürü"));
        api.MapGet("/student/home", Student).RequireAuthorization(p => p.RequireRole("Öğrenci"));
    }

    private static async Task<IResult> Ledger(int page,Db db,CancellationToken ct)
    {
        if(page<1) throw new ApiError(400,"invalid","Sayfa geçersiz.");
        await using var cn=await db.OpenAsync(ct);
        using var rows=await cn.QueryMultipleAsync(new CommandDefinition("yys.usp_StudentLedger",
            new {Skip=(page-1L)*20},commandType:System.Data.CommandType.StoredProcedure,cancellationToken:ct));
        return Results.Ok(new {summary=await rows.ReadSingleAsync(),charges=await rows.ReadAsync(),receipts=await rows.ReadAsync()});
    }

    public sealed record BedAction(int RoomId,int? BedId,string? Code,string? Version,string? Reason);

    private static async Task<IResult> ChangeBed(BedAction input,Db db,CancellationToken ct)
    {
        var version=input.Version is null?null:Convert.FromBase64String(input.Version);
        if(input.RoomId<=0 || input.Code?.Length>12 || input.Reason?.Length>240 ||
           version is {Length:not 8} || (input.BedId is null ? string.IsNullOrWhiteSpace(input.Code) :
            string.IsNullOrWhiteSpace(input.Reason) || version==null))
            throw new ApiError(400,"invalid","Oda, yatak kodu ve gerekçeyi kontrol edin.");
        await using var cn=await db.OpenAsync(ct);
        return Results.Ok(await cn.QuerySingleAsync(new CommandDefinition("yys.usp_LocalBed",
            new {input.RoomId,input.BedId,Code=input.Code?.Trim(),version,Reason=input.Reason?.Trim()},
            commandType:System.Data.CommandType.StoredProcedure,cancellationToken:ct)));
    }

    private static async Task<IResult> Rooms(int page,Db db,CancellationToken ct)
    {
        if(page<1) throw new ApiError(400,"invalid","Sayfa geçersiz.");
        await using var cn=await db.OpenAsync(ct);
        using var rows=await cn.QueryMultipleAsync(new CommandDefinition("yys.usp_LocalRooms",
            new {page},commandType:System.Data.CommandType.StoredProcedure,cancellationToken:ct));
        return Results.Ok(new {rooms=await rows.ReadAsync(),beds=await rows.ReadAsync()});
    }

    public sealed record ResidentSearch(string? Q, int Page = 1);

    private static async Task<IResult> Building(ResidentSearch input, Db db, CancellationToken ct)
    {
        var term = input.Q?.Trim() ?? "";
        if (term.Length > 100 || input.Page < 1 || term.Contains('\0'))
            throw new ApiError(400,"invalid","Arama metni veya sayfa geçersiz.");
        await using var cn = await db.OpenAsync(ct);
        using var result = await cn.QueryMultipleAsync(new CommandDefinition("yys.usp_BuildingHome",
            new { q=term, skip=(input.Page-1L)*20 }, commandType:System.Data.CommandType.StoredProcedure, cancellationToken:ct));
        return Results.Ok(new { summary=await result.ReadSingleAsync(), total=await result.ReadSingleAsync<int>(), items=await result.ReadAsync() });
    }

    private static async Task<IResult> Student(Db db, CancellationToken ct)
    {
        await using var cn = await db.OpenAsync(ct);
        using var result = await cn.QueryMultipleAsync(new CommandDefinition("yys.usp_StudentHome",
            commandType:System.Data.CommandType.StoredProcedure, cancellationToken:ct));
        return Results.Ok(new { summary=await result.ReadSingleAsync(), leaves=await result.ReadAsync(), charges=await result.ReadAsync() });
    }
}
