using System.Data;
using System.Text.Json.Serialization;
using Dapper;
using Microsoft.AspNetCore.Http.HttpResults;

public sealed record PaymentIntent(Guid RequestKey, int ChargeId, decimal Amount, string Mode,
    DateTime CreatedAt, DateTime ExpiresAt, DateTime? AcknowledgedAt, DateTime? CancelledAt,
    int? PaymentId, bool Expired);

public static class PaymentIntentEndpoints
{
    [JsonUnmappedMemberHandling(JsonUnmappedMemberHandling.Disallow)]
    public sealed record EmptyCommand;

    public static void MapPaymentIntents(this RouteGroupBuilder api, params string[] roles)
    {
        var intents = api.MapGroup("/payment-intents")
            .RequireAuthorization(p => p.RequireRole(roles));
        intents.MapPost("", Prepare);
        intents.MapGet("/current", Current);
        intents.MapGet("/{key:guid}", (Guid key, Db db, CancellationToken ct) =>
            ByKey("lookup", key, db, ct));
        intents.MapPost("/{key:guid}/acknowledge", (Guid key, EmptyCommand body, Db db, CancellationToken ct) =>
            ByKey("acknowledge", key, db, ct));
        intents.MapPost("/{key:guid}/cancel", (Guid key, EmptyCommand body, Db db, CancellationToken ct) =>
            ByKey("cancel", key, db, ct));
    }

    // Hesap SESSION_CONTEXT üzerinden, işlem türü ise yalnızca sunucu tarafından belirlenir.
    private static async Task<PaymentIntent?> Execute(string action, DynamicParameters args,
        Db db, CancellationToken ct)
    {
        args.Add("Action", action, DbType.String, size: 20);
        args.Add("Mode", db.PaymentMode);
        await using var cn = await db.OpenAsync(ct);
        return await cn.QuerySingleOrDefaultAsync<PaymentIntent>(new CommandDefinition(
            "yys.usp_PaymentIntent", args, commandType: CommandType.StoredProcedure, cancellationToken: ct));
    }

    private static async Task<Results<Ok<PaymentIntent>, NoContent>> Current(Db db, CancellationToken ct)
    {
        var item = await Execute("lookup", new DynamicParameters(), db, ct);
        return item is null ? TypedResults.NoContent() : TypedResults.Ok(item);
    }

    private static async Task<PaymentIntent> Prepare(PaymentInput input, Db db, CancellationToken ct) =>
        await Execute("prepare", WriteService.PaymentParameters(input), db, ct)
        ?? throw new ApiError(409, "payment_intent", "Ödeme isteğini kontrol edin.");

    private static async Task<PaymentIntent> ByKey(string action, Guid key, Db db, CancellationToken ct)
    {
        if (key == Guid.Empty) throw new ApiError(400, "validation", "Ödeme istek anahtarı gerekli.");
        var args = new DynamicParameters(new { RequestKey = key });
        return await Execute(action, args, db, ct)
            ?? throw new ApiError(403, "forbidden", "Bu işlem için yetkiniz yok.");
    }
}
