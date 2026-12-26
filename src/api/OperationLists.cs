using Dapper;

public static partial class ReadRoutes
{
    private sealed record ListSpec(string Source, string Columns, string Order,
        Dictionary<string, string> Filters, string Sum = "CAST(0 AS decimal(18,2))");

    private static ListSpec ResolveList(string list) => list switch
    {
        "charges" => new(ChargesSql, "studentName feeTypeName period dueDate amount paid balance overdue",
            "[Period] DESC", new() {
                ["open"]="Balance>0", ["partial"]="Paid>0 AND Balance>0",
                ["paid"]="Balance=0", ["overdue"]="Overdue=1"
            }, "Balance"),
        "payments" => new(PaymentsSql, "studentName id paidAt amount reversedAt reason",
            "PaidAt DESC", new() {
                ["valid"]="ReversalId IS NULL", ["reversed"]="ReversalId IS NOT NULL"
            }, "CASE WHEN ReversalId IS NULL THEN Amount ELSE 0 END"),
        "placements" => new($"SELECT p.*, CONVERT(bit,CASE WHEN EndAt IS NULL THEN 1 ELSE 0 END) AS Active FROM ({PlacementsSql}) p",
            "studentName label startAt endAt active", "StartAt DESC",
            new() { ["active"]="Active=1", ["closed"]="Active=0" }),
        "leaves" => new($"""
            SELECT l.*, CONVERT(bit,CASE WHEN h.EndAt IS NULL THEN 1 ELSE 0 END) AS OpenStay
            FROM ({LeavesSql}) l JOIN yys.Stay h ON h.Id=l.StayId
            """, "studentName startAt endAt reason status", "StartAt DESC", new() {
                ["pending"]="[Status]=N'Bekliyor'", ["active"]="Active=1", ["draft"]="[Status]=N'Taslak'",
                ["accepted"]="[Status]=N'Onaylandı'", ["denied"]="[Status]=N'Reddedildi'", ["cancelled"]="[Status]=N'İptal'"
            }),
        "gates" => new(GatesSql, "studentName eventAt direction", "EventAt DESC",
            new() { ["enter"]="Direction=N'Giriş'", ["exit"]="Direction=N'Çıkış'" }),
        "staff" => new("""
            SELECT s.Id,s.Code,s.[Name],s.[Version],COUNT(d.Id) AS AssignmentCount
            FROM yys.Staff s LEFT JOIN yys.StaffDuty d ON d.StaffId=s.Id AND d.CancelledAt IS NULL
            GROUP BY s.Id,s.Code,s.[Name],s.[Version]
            """, "code name assignmentCount", "Code", new() {
                ["idle"]="AssignmentCount=0", ["assigned"]="AssignmentCount>0"
            }),
        "assignments" => new("""
            SELECT a.Id,a.StaffId,a.DutyId,s.[Name] AS StaffName,d.[Name] AS DutyName,a.StartAt,a.EndAt,
                a.BlockId,COALESCE(b.[Name],N'Genel') BlockName,a.[Version],a.CancelledAt,a.CancelReason,a.PreviousId,CONVERT(bit,IIF(a.AssignmentId IS NULL,0,1)) AS Shift,
                IIF(a.AssignmentId IS NULL,N'Görevlendirme',N'Vardiya') AS ScheduleType,
                CONVERT(bit,IIF(a.CancelledAt IS NULL AND a.StartAt>@now,1,0)) AS Editable
            FROM yys.StaffDuty a JOIN yys.Staff s ON s.Id=a.StaffId JOIN yys.Duty d ON d.Id=a.DutyId
            LEFT JOIN yys.[Block] b ON b.Id=a.BlockId
            """, "staffName dutyName blockName startAt endAt", "StartAt DESC", new() {
                ["active"]="CancelledAt IS NULL AND StartAt<=@now AND @now<EndAt",
                ["past"]="CancelledAt IS NULL AND EndAt<=@now", ["next"]="Editable=1",
                ["cancelled"]="CancelledAt IS NOT NULL"
            }),
        "duties" => new("SELECT Id,[Name],[Version] FROM yys.Duty", "name", "[Name]", new()),
        _ => throw Invalid("Geçersiz işlem listesi.")
    };

    private static async Task<IResult> OperationsAsync(string list, SearchRequest request, Db db, CancellationToken ct)
    {
        if (request.Page < 1 || request.PageSize is < 1 or > 100 ||
            (request.BlockId != null && (list != "assignments" || request.BlockId <= 0)))
            throw Invalid("Liste parametreleri geçersiz.");
        var spec = ResolveList(list);
        static string SqlName(string key) => char.ToUpperInvariant(key[0]) + key[1..];
        var fields = spec.Columns.Split(' ');
        var where = string.IsNullOrEmpty(request.Filter) ? "1=1" :
            spec.Filters.GetValueOrDefault(request.Filter) ?? throw Invalid("Liste filtresi geçersiz.");
        if (request.BlockId != null) where = $"({where}) AND BlockId=@blockId";
        var order = spec.Order;
        if (!string.IsNullOrEmpty(request.Sort))
        {
            var field = fields.FirstOrDefault(x => x == request.Sort) ?? throw Invalid("Sıralama alanı geçersiz.");
            order = $"[{SqlName(field)}] " + (request.Desc ? "DESC" : "ASC");
        }
        if (request.Sort != "id") order += ",Id DESC";
        var term = SearchTerm(request.Q);
        var parts = AddressParts(term);
        if (fields.Contains("studentName"))
            fields = list == "placements" ? ["studentName","studentNumber","label"] : ["studentName","studentNumber"];
        var search = string.Join(" OR ", fields.Select(f => $"CHARINDEX(@term,CONVERT(nvarchar(max),[{SqlName(f)}],126))>0"));
        if (list == "placements")
            search = parts.Length switch
            {
                1 => search + " OR CHARINDEX(@block,CONCAT(BlockCode,RoomNumber,N'-',BedCode))>0",
                2 or 3 => "BlockCode=@block AND RoomNumber=@room AND (@bed IS NULL OR BedCode=@bed)",
                _ => "1=0"
            };

        // Aynı sonuç kümesi hem toplam hem sayfa için kullanılır. İstemci metni yalnız parametredir.
        var sql = Clock + $"""
            SELECT * INTO #Matches FROM ({spec.Source}) x
            WHERE ({where}) AND (@term=N'' OR {search});
            DECLARE @count int=@@ROWCOUNT;
            DECLARE @current int=CASE WHEN @count=0 THEN 1 WHEN (@count-1)/@size+1 < @page
                THEN (@count-1)/@size+1 ELSE @page END;
            SELECT @count AS Total,@current AS Page,ISNULL(SUM({spec.Sum}),0) AS Amount FROM #Matches;
            SELECT * FROM #Matches ORDER BY {order}
                OFFSET (@current-1)*@size ROWS FETCH NEXT @size ROWS ONLY;
            """;
        var args = new { term, block=parts[0], room=parts.ElementAtOrDefault(1), bed=parts.ElementAtOrDefault(2),
            size=request.PageSize, request.Page, request.BlockId };
        await using var cn = await db.OpenAsync(ct);
        using var rows = await cn.QueryMultipleAsync(new CommandDefinition(sql, args, cancellationToken: ct));
        var result = await rows.ReadSingleAsync<(int Total, int Page, decimal Amount)>();
        return Results.Ok(new { result.Total, result.Page, result.Amount, items = await rows.ReadAsync() });
    }
}
