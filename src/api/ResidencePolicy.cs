using System.Data;
using Dapper;

public sealed record ResidencePolicy(decimal AdmissionFee, int DueDays, int MaxLeaveDays, byte[] Version)
{
    public static async Task<ResidencePolicy> Read(Db db, CancellationToken ct)
    {
        await using var cn = await db.OpenAsync(ct);
        return await cn.QuerySingleAsync<ResidencePolicy>(new CommandDefinition("yys.usp_ResidencePolicy",
            commandType: CommandType.StoredProcedure, cancellationToken: ct));
    }

    public static async Task<ResidencePolicy> Save(ResidencePolicy input, Db db, CancellationToken ct)
    {
        if (input.Version is not { Length: 8 } || input.AdmissionFee is <= 0 or > 9999999999.99m ||
            decimal.Round(input.AdmissionFee, 2) != input.AdmissionFee ||
            input.DueDays is < 0 or > 365 || input.MaxLeaveDays is < 1 or > 365)
            throw new ApiError(400, "invalid", "Ücret, vade ve izin süresini kontrol edin.");
        await using var cn = await db.OpenAsync(ct);
        return await cn.QuerySingleAsync<ResidencePolicy>(new CommandDefinition("yys.usp_SaveResidencePolicy",
            input, commandType: CommandType.StoredProcedure, cancellationToken: ct));
    }
}
