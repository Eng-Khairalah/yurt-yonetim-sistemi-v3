using Dapper;

public static class Portals
{
    public static void MapPortals(this RouteGroupBuilder api)
    {
        var local=api.MapGroup("/building").RequireAuthorization(p=>p.RequireRole("Bina Müdürü"));
        local.MapGet("/rooms",Rooms);
        api.MapPost("/building/capacity",Capacity).RequireAuthorization(p=>p.RequireRole("Yönetici","Bina Müdürü"));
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

    public sealed record SelectedBed(int Id, string Version);
    public sealed record CapacityInput(int RoomId, string RoomVersion, int Expected, int Target,
        SelectedBed[] Selection, string? Reason, bool? Maintenance);

    private static async Task<IResult> Capacity(CapacityInput input, Db db, CancellationToken ct)
    {
        static byte[] Version(string value)
        {
            var bytes = Convert.FromBase64String(value);
            return bytes.Length == 8 ? bytes : throw new ApiError(400, "invalid", "Sürüm geçersiz.");
        }
        if (input.RoomId <= 0 || input.Expected < 0 || input.Target < 0 ||
            Math.Abs(input.Target - input.Expected) > 500 || input.Selection is null or { Length: > 500 } ||
            input.Selection.Any(b => b is null || b.Id <= 0) ||
            input.Selection.DistinctBy(b => b.Id).Count() != input.Selection.Length ||
            input.Reason?.Length > 240 || (input.Target < input.Expected && string.IsNullOrWhiteSpace(input.Reason)))
            throw new ApiError(400, "capacity", "Kapasiteyi, yatak seçimini ve gerekçeyi kontrol edin.");
        var selection = System.Text.Json.JsonSerializer.Serialize(input.Selection.Select(b =>
            new { id = b.Id, rev = Convert.ToHexString(Version(b.Version)) }));
        await using var cn = await db.OpenAsync(ct);
        return Results.Ok(await cn.QuerySingleAsync(new CommandDefinition("yys.usp_RoomCapacity",
            new { input.RoomId, RoomVersion = Version(input.RoomVersion), input.Expected, input.Target,
                selection, Reason = input.Reason?.Trim(), input.Maintenance },
            commandType: System.Data.CommandType.StoredProcedure, cancellationToken: ct)));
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

    private static async Task<IResult> Rooms(int page,int? roomId,bool? summary,string? q,Db db,CancellationToken ct)
    {
        if(page<1) throw new ApiError(400,"invalid","Sayfa geçersiz.");
        await using var cn=await db.OpenAsync(ct);
        if (q?.Length>50 || roomId is <=0) throw new ApiError(400,"invalid","Oda seçimini kontrol edin.");
        using var rows=await cn.QueryMultipleAsync(new CommandDefinition("yys.usp_LocalRooms",
            new {page,roomId,summary=summary??false,Q=q?.Trim()??""},commandType:System.Data.CommandType.StoredProcedure,cancellationToken:ct));
        return Results.Ok(new {rooms=await rows.ReadAsync(),beds=await rows.ReadAsync()});
    }

    public sealed record ResidentSearch(string? Q, int Page = 1, bool Overview=false, bool History=false, bool Directory=false);

    private static async Task<IResult> Building(ResidentSearch input, Db db, CancellationToken ct)
    {
        var term = input.Q?.Trim() ?? "";
        if (term.Length > 100 || input.Page < 1 || term.Contains('\0'))
            throw new ApiError(400,"invalid","Arama metni veya sayfa geçersiz.");
        await using var cn = await db.OpenAsync(ct);
        using var result = await cn.QueryMultipleAsync(new CommandDefinition("yys.usp_BuildingHome",
            new { q=term, skip=(input.Page-1L)*20,input.Overview,input.History }, commandType:System.Data.CommandType.StoredProcedure, cancellationToken:ct));
        if(input.Overview) return Results.Ok(new {summary=await result.ReadSingleAsync(),recent=await result.ReadAsync()});
        var summary=await result.ReadSingleAsync();
        var total=await result.ReadSingleAsync<int>();
        var rows=await result.ReadAsync();
        if(!input.Directory && !input.History)
            return Results.Ok(new {summary,total,items=rows.Select(r=>new {r.PlacementId,r.Label,r.Number,r.Name,r.PendingDeparture})});
        return Results.Ok(new {summary,total,items=rows});
    }

    private static async Task<IResult> Student(Db db, CancellationToken ct)
    {
        await using var cn = await db.OpenAsync(ct);
        using var result = await cn.QueryMultipleAsync(new CommandDefinition("yys.usp_StudentHome",
            commandType:System.Data.CommandType.StoredProcedure, cancellationToken:ct));
        return Results.Ok(new { summary=await result.ReadSingleAsync(), leaves=await result.ReadAsync(), charges=await result.ReadAsync() });
    }
}
