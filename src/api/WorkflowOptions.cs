using Dapper;

public static partial class ReadRoutes
{
    private static async Task<IResult> OptionsAsync(string kind, int? id, Db db, CancellationToken ct)
    {
        const string staff = "SELECT Id,Code,[Name],[Version] FROM yys.Staff ";
        const string duties = "SELECT Id,[Name],[Version] FROM yys.Duty ";
        var queries = new Dictionary<string, string>();
        switch (kind)
        {
            case "charges":
                queries["feeTypes"] = "SELECT Id,[Name] FROM yys.FeeType ORDER BY [Name],Id";
                break;
            case "assignments":
                queries["staff"] = staff + "ORDER BY Code,Id";
                queries["duties"] = duties + "ORDER BY [Name],Id";
                break;
            case "staff" when id > 0:
                queries["staff"] = staff + "WHERE Id=@id";
                break;
            case "duties" when id > 0:
                queries["duties"] = duties + "WHERE Id=@id";
                break;
            case "reverse" when id > 0:
                queries["payments"] = "SELECT p.Id,r.Id AS ReversalId FROM yys.Payment p LEFT JOIN yys.PaymentReversal r ON r.PaymentId=p.Id WHERE p.Id=@id";
                break;
            case "decide" or "delete-draft" when id > 0:
                queries["leaves"] = "SELECT Id,[Version] FROM yys.LeaveRequest WHERE Id=@id";
                break;
            case "transfer" or "check-in":
                queries["beds"] = """
                    SELECT BedId,BlockId,RoomId,BlockCode,RoomNumber,BedCode,Label,[State]
                    FROM yys.vBeds ORDER BY BlockCode,RoomNumber,BedCode,BedId
                    """;
                break;
            default:
                throw Invalid("İşlem veya kayıt numarası geçersiz.");
        }
        await using var cn = await db.OpenAsync(ct);
        using var rows = await cn.QueryMultipleAsync(new CommandDefinition(
            string.Join(";\n", queries.Values), new { id }, cancellationToken: ct));
        var result = new Dictionary<string, object>();
        foreach (var key in queries.Keys) result[key] = await rows.ReadAsync();
        return Results.Ok(result);
    }
}
