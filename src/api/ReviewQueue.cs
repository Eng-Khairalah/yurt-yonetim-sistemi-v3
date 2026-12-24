using System.Data;
using Dapper;

public static class ReviewQueue
{
    private sealed record Item(string Kind, int Id, int StudentId, DateTime EventAt,
        string Status, string Detail, string? Decision, int? ProgramId, string StudentName,
        string Number, int Total);

    public static async Task<IResult> Read(string? kind, bool? history, int? page, Db db, CancellationToken ct)
    {
        if (page is <= 0 || kind is not (null or "İzin" or "Taşıma" or "Ayrılış" or "Başvuru" or "İnternet" or "Program"))
            throw new ApiError(400, "invalid", "Tür ve sayfa seçimini kontrol edin.");
        await using var cn = await db.OpenAsync(ct);
        var items = (await cn.QueryAsync<Item>(new CommandDefinition("yys.usp_ReviewQueue",
            new { kind, history = history ?? false, page = page ?? 1 },
            commandType: CommandType.StoredProcedure, cancellationToken: ct))).AsList();
        return Results.Ok(new { items, page = page ?? 1, pageSize = 12, total = items.FirstOrDefault()?.Total ?? 0 });
    }
}
