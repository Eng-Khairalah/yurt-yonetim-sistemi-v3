using System.Data;
using System.Security.Claims;
using Dapper;
using Microsoft.AspNetCore.Authentication.Cookies;

internal class SessionIdentity
{
    public int Id { get; set; }
    public string Username { get; set; } = "";
    public string Name { get; set; } = "";
    public string Role { get; set; } = "";
    public string RoleLabel { get; set; } = "";
    public int? StudentId { get; set; }
    public int? BlockId { get; set; }
    public string? BlockName { get; set; }
    public bool CanDecideLeave { get; set; }
    public bool CanDecideMove { get; set; }
    public int? Unread { get; set; }
    public byte[] Version { get; set; } = [];

    public ClaimsPrincipal Principal()
    {
        List<Claim> claims = [
            new(ClaimTypes.NameIdentifier, Id.ToString()), new(ClaimTypes.Name, Name),
            new(ClaimTypes.Role, Role), new("username", Username), new("roleLabel", RoleLabel),
            new("database", Db.Database), new("version", Convert.ToBase64String(Version))
        ];
        if (StudentId is int student) claims.Add(new("student", student.ToString()));
        if (BlockId is int block) claims.Add(new("block", block.ToString()));
        if (BlockName is not null) claims.Add(new("blockName", BlockName));
        if (CanDecideLeave) claims.Add(new("leave","1"));
        if (CanDecideMove) claims.Add(new("move","1"));
        if (Unread is int count) claims.Add(new("unread", count.ToString()));
        return new(new ClaimsIdentity(claims, CookieAuthenticationDefaults.AuthenticationScheme));
    }

    public static object Profile(ClaimsPrincipal user) => new {
        id = int.Parse(user.FindFirstValue(ClaimTypes.NameIdentifier)!),
        name = user.Identity!.Name, username = user.FindFirstValue("username"),
        role = user.FindFirstValue(ClaimTypes.Role), roleLabel = user.FindFirstValue("roleLabel"),
        home = user.IsInRole("Yönetici") ? "/" : user.IsInRole("Bina Müdürü") ? "/bina" : "/ogrenci",
        blockName = user.FindFirstValue("blockName"),
        unread = int.TryParse(user.FindFirstValue("unread"), out var count) ? count : (int?)null,
        canDecideLeave = user.HasClaim("leave","1"), canDecideMove = user.HasClaim("move","1")
    };

    public static async Task<SessionIdentity?> Resolve(HttpContext context)
    {
        if (context.User.FindFirstValue("database") != Db.Database ||
            context.User.FindFirstValue("version") is null) return null;
        var ct = context.RequestAborted;
        await using var cn = await context.RequestServices.GetRequiredService<Db>().OpenAsync(ct);
        return await cn.QuerySingleOrDefaultAsync<SessionIdentity>(new CommandDefinition(
            "yys.usp_Session", new { IncludeUnread = context.Request.Path == "/api/session" },
            commandType: CommandType.StoredProcedure, cancellationToken: ct));
    }
}
