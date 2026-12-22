using System.Data;
using System.Security.Cryptography;
using Dapper;
using Microsoft.AspNetCore.DataProtection;
using Microsoft.AspNetCore.WebUtilities;

public static class LocalDeparture
{
    private sealed record Snapshot(string Name,string Label,int LeaveCount,bool PendingMove,bool HasInternet,bool NeedsReview,byte[] Stamp);
    public sealed record Request(int PlacementId,string Reason,string Preview);
    private static ITimeLimitedDataProtector Protector(IDataProtectionProvider provider) =>
        provider.CreateProtector("YYS.LocalDeparture.v1").ToTimeLimitedDataProtector();

    public static void MapDepartures(this RouteGroupBuilder api)
    {
        var local=api.MapGroup("/building").RequireAuthorization(p=>p.RequireRole("Bina Müdürü"));
        local.MapGet("/departure/{id:int}", Preview);
        local.MapPost("/departure", Submit);
        api.MapGet("/departures", Pending).RequireAuthorization(p=>p.RequireRole("Yönetici"));
    }

    private static async Task<IResult> Preview(int id,Db db,IDataProtectionProvider provider,CancellationToken ct)
    {
        await using var cn=await db.OpenAsync(ct);
        var row=await cn.QuerySingleAsync<Snapshot>(new CommandDefinition("yys.usp_LocalDeparture",
            new {PlacementId=id},commandType:CommandType.StoredProcedure,cancellationToken:ct));
        var preview=WebEncoders.Base64UrlEncode(Protector(provider).Protect(row.Stamp,TimeSpan.FromMinutes(10)));
        return Results.Ok(new {row.Name,row.Label,row.LeaveCount,row.PendingMove,row.HasInternet,row.NeedsReview,preview});
    }

    private static async Task<IResult> Submit(Request input,Db db,IDataProtectionProvider provider,CancellationToken ct)
    {
        if (string.IsNullOrWhiteSpace(input.Reason) || input.Reason.Length>400 ||
            string.IsNullOrEmpty(input.Preview) || input.Preview.Length>512)
            throw new ApiError(400,"invalid","Gerekçe ve güncel önizleme gerekli.");
        byte[] stamp;
        try { stamp=Protector(provider).Unprotect(WebEncoders.Base64UrlDecode(input.Preview),out _); }
        catch(Exception e) when(e is CryptographicException or FormatException)
        { throw new ApiError(409,"stale","Önizlemeyi yenileyin."); }
        await using var cn=await db.OpenAsync(ct);
        return Results.Ok(await cn.QuerySingleAsync(new CommandDefinition("yys.usp_LocalDeparture",
            new {input.PlacementId,Commit=true,Reason=input.Reason.Trim(),Preview=stamp},
            commandType:CommandType.StoredProcedure,cancellationToken:ct)));
    }

    private static async Task<IResult> Pending(int page,Db db,CancellationToken ct)
    {
        if(page<1) throw new ApiError(400,"invalid","Sayfa numarası geçersiz.");
        await using var cn=await db.OpenAsync(ct);
        return Results.Ok(await cn.QueryAsync(new CommandDefinition("yys.usp_PendingDepartures",
            new {Skip=(page-1L)*20},commandType:CommandType.StoredProcedure,cancellationToken:ct)));
    }
}
