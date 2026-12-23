using Dapper;
using System.Data;

internal static class BlockRights
{
    public sealed record Change(int AccountId, byte[] Version, string Capability, bool? Granted);

    public static void MapBlockRights(this RouteGroupBuilder api, RouteGroupBuilder administration)
    {
        api.MapGet("/building/rights",(Db db,CancellationToken ct)=>Read(null,db,ct))
            .RequireAuthorization(p=>p.RequireRole("Bina Müdürü"));
        administration.MapGet("/accounts/{id}/rights",(int id,Db db,CancellationToken ct)=>Read(id,db,ct));
        administration.MapPost("/accounts/rights",Save);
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
