using System.Data;
using System.Security.Cryptography;
using Dapper;
using Microsoft.AspNetCore.Identity;

public static class AccountManagement
{
    public sealed record DirectoryInput(string Kind, string? Q, int Page = 1, int? BlockId = null);
    public sealed record Change(string Action, int? Id, string? Version, string? Username, int? StaffId,
        int? StudentId, string? Role, int? BlockId, bool? CanDecideLeave, bool? CanDecideMove);

    public static void MapAccounts(this RouteGroupBuilder administration)
    {
        administration.MapPost("/accounts/search", Search);
        administration.MapPost("/accounts/manage", Manage);
    }

    private static async Task<IResult> Search(DirectoryInput input, Db db, CancellationToken ct)
    {
        var q = input.Q?.Trim() ?? "";
        if (input.Kind is not ("hesap" or "personel" or "ogrenci") || q.Length > 100 || input.Page < 1
            || (input.BlockId.HasValue && (input.Kind != "hesap" || input.BlockId <= 0)))
            throw new ApiError(400,"invalid","Liste türü, arama veya sayfa geçersiz.");
        await using var cn = await db.OpenAsync(ct);
        var rows = (await cn.QueryAsync(new CommandDefinition("yys.usp_AccountDirectory",
            new { input.Kind, q, skip=(input.Page-1L)*20, input.BlockId }, commandType:CommandType.StoredProcedure, cancellationToken:ct))).AsList();
        return Results.Ok(new { items=rows.Take(20), more=rows.Count>20 });
    }

    private static async Task<IResult> Manage(Change input, Db db, CancellationToken ct)
    {
        var create = input.Action == "Yeni";
        var username = input.Username?.Trim();
        if (input.Action is not ("Yeni" or "Atama" or "Yetki" or "Askıya al" or "Etkinleştir" or "Parola")
            || (create && (string.IsNullOrWhiteSpace(username) || username.Length>50 || username.Any(char.IsControl)
                || input.Id != null || input.Version != null || (input.StaffId == null) == (input.StudentId == null)))
            || (!create && (input.Id is not >0 || input.Username != null || input.StaffId != null || input.StudentId != null))
            || ((input.Action is "Yeni" or "Atama") ?
                input.Role is not ("Yönetici" or "Bina Müdürü" or "Öğrenci") || (input.Role=="Bina Müdürü")!=(input.BlockId!=null)
                : input.Role != null || input.BlockId != null)
            || (input.Action=="Yetki" ? input.CanDecideLeave==null || input.CanDecideMove==null :
                input.CanDecideLeave!=null || input.CanDecideMove!=null))
            throw new ApiError(400,"invalid","Hesap işlemi için gerekli alanları kontrol edin.");
        byte[]? version = null;
        if (!create)
        {
            version = Convert.FromBase64String(input.Version ?? "");
            if (version.Length!=8) throw new ApiError(400,"invalid","Hesap sürümü gerekli.");
        }
        var initial = create || input.Action=="Parola" ? Convert.ToHexString(RandomNumberGenerator.GetBytes(16)) : null;
        var hash = initial is null ? null : new PasswordHasher<string>().HashPassword(username ?? "", initial);
        await using var cn = await db.OpenAsync(ct);
        var id = await cn.QuerySingleAsync<int>(new CommandDefinition("yys.usp_ManageAccount",
            new {input.Action,input.Id,version,username,passwordHash=hash,input.StaffId,input.StudentId,
                input.Role,input.BlockId,input.CanDecideLeave,input.CanDecideMove},
            commandType:CommandType.StoredProcedure,cancellationToken:ct));
        return Results.Ok(new { id, initial });
    }
}
