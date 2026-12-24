using System.Data;
using System.Security.Claims;
using Dapper;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Identity;

internal static class OwnPassword
{
    internal sealed record Input(string CurrentPassword, string NewPassword);

    internal static async Task<IResult> Change(Input input, HttpContext ctx, Db db, CancellationToken ct)
    {
        if (string.IsNullOrEmpty(input.CurrentPassword) || input.CurrentPassword.Length > 256 ||
            string.IsNullOrWhiteSpace(input.NewPassword) || input.NewPassword.Length is < 12 or > 256 ||
            input.CurrentPassword == input.NewPassword)
            throw new ApiError(400, "password", "Yeni parola 12–256 karakter olmalı ve mevcut paroladan farklı olmalıdır.");

        var username = ctx.User.FindFirstValue("username")!;
        await using var cn = await db.OpenAsync(ct);
        var account = await cn.QuerySingleOrDefaultAsync<Account>(new CommandDefinition(
            "yys.usp_Account", new { Username = username }, commandType: CommandType.StoredProcedure, cancellationToken: ct));
        var hasher = new PasswordHasher<string>();
        if (account is null || !ctx.User.HasClaim("version", Convert.ToBase64String(account.Version)) ||
            hasher.VerifyHashedPassword(username, account.PasswordHash, input.CurrentPassword) == PasswordVerificationResult.Failed)
            throw new ApiError(400, "credentials", "Mevcut parola doğrulanamadı.");

        await cn.QuerySingleAsync<int>(new CommandDefinition("yys.usp_ChangeOwnPassword",
            new { PasswordHash = hasher.HashPassword(username, input.NewPassword) },
            commandType: CommandType.StoredProcedure, cancellationToken: ct));
        await ctx.SignOutAsync();
        return Results.NoContent();
    }
}
