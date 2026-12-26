using System.Data;
using System.Globalization;
using Dapper;

public sealed record SearchRequest(
    string? Q = null, string? Filter = null, int? BlockId = null,
    string? Sort = null, bool Desc = false, int Page = 1, int PageSize = 20);

public static partial class ReadRoutes
{
    public static void MapReads(this RouteGroupBuilder api)
    {
        api.MapPost("/students/search", (SearchRequest request, Db db, CancellationToken ct) =>
            SearchAsync(request, false, db, ct));
        api.MapPost("/rooms/search", (SearchRequest request, Db db, CancellationToken ct) =>
            SearchAsync(request, true, db, ct));
        api.MapGet("/students/{id:int}", (int id, Db db, CancellationToken ct) => DetailsAsync(id, db, ct));
        api.MapGet("/rooms/{id:int}", async (int id, Db db, CancellationToken ct) => {
            await using var cn = await db.OpenAsync(ct);
            var row = await cn.QuerySingleOrDefaultAsync<object>(new CommandDefinition(
                $"SELECT * FROM ({RoomRows}) x WHERE x.Id=@id", new {id}, cancellationToken: ct));
            return Results.Ok(row ?? throw new ApiError(404,"not_found","Oda bulunamadı."));
        });
        api.MapGet("/data", (Db db, CancellationToken ct) => DetailsAsync(null, db, ct));
        api.MapPost("/operations/{list}/search", OperationsAsync);
        api.MapGet("/options/{kind}", OptionsAsync);
        api.MapGet("/dashboard", DashboardAsync);
        api.MapGet("/beds", BedsAsync);
        api.MapGet("/availability", AvailabilityAsync);
        api.MapGet("/report", OccupancyAsync);
        api.MapGet("/reports/{id:int}", ReportAsync);
    }

    private static ApiError Invalid(string text) => new(400, "invalid_input", text);

    // Türkçe karşılaştırmayı veritabanı yapar. Arama metni URL'ye veya SQL metnine eklenmez.
    private static string SearchTerm(string? input)
    {
        var value = (input ?? "").Trim();
        if (value.Length > 150 || value.Contains('\0'))
            throw Invalid("Arama metni en fazla 150 karakter olmalı ve geçersiz karakter içermemeli.");
        return new string(value.Select(c => c switch
        {
            >= '٠' and <= '٩' => (char)('0' + c - '٠'),
            >= '۰' and <= '۹' => (char)('0' + c - '۰'),
            _ => c
        }).ToArray());
    }

    // Bileşen içindeki \/ ile \\ kaçışlarını çöz. Yalnız kaçırılmamış / ayraçtır.
    private static string[] AddressParts(string text)
    {
        var parts = new List<string> { "" };
        for (var i = 0; i < text.Length; ++i)
        {
            if (text[i] == '/') parts.Add("");
            else
            {
                if (text[i] == '\\' && i + 1 < text.Length && text[i + 1] is '\\' or '/') ++i;
                parts[^1] += text[i];
            }
        }
        return parts.Select(part => part.Trim()).ToArray();
    }

    private const string StudentRows = """
        SELECT s.Id, s.[Number], s.FirstName, s.LastName, CONCAT(s.FirstName, N' ', s.LastName) AS [Name],
               s.BirthDate, s.Phone, s.ArchivedAt, s.[Version], t.Id AS StayId, v.PlacementId, v.BedId, v.Label,
               v.RoomId, v.BlockId, v.BlockCode, v.RoomNumber, v.BedCode,
               ISNULL(m.Balance, 0) AS Balance, ISNULL(m.StayBalance, 0) AS StayBalance
        FROM yys.Student s
        LEFT JOIN yys.Stay t ON t.StudentId = s.Id AND t.EndAt IS NULL
        LEFT JOIN yys.vBeds v ON v.StayId = t.Id
        LEFT JOIN (
            SELECT c.StudentId, SUM(c.Balance) AS Balance,
                   SUM(CASE WHEN h.EndAt IS NULL THEN c.Balance ELSE 0 END) AS StayBalance
            FROM yys.vBalances c INNER JOIN yys.Stay h ON h.Id = c.StayId
            GROUP BY c.StudentId
        ) m ON m.StudentId = s.Id
        """;

    private const string RoomRows = """
        SELECT r.Id, r.[Number], b.Id AS BlockId, b.Code AS BlockCode, yys.LocationLabel(b.Code, r.[Number], NULL) AS Label,
               r.Enabled, r.[Version], n.Capacity, n.Maintenance, n.OperationalCapacity, n.Occupied, n.Available
        FROM yys.Room r JOIN yys.[Block] b ON b.Id = r.BlockId
        CROSS APPLY (
            SELECT COUNT(CASE WHEN v.[State] <> N'Kaldırıldı' THEN 1 END) AS Capacity,
                   COUNT(CASE WHEN v.[State] = N'Bakımda' THEN 1 END) AS Maintenance,
                   COUNT(CASE WHEN v.Enabled = 1 THEN 1 END) AS OperationalCapacity,
                   COUNT(CASE WHEN v.[State] = N'Dolu' THEN 1 END) AS Occupied,
                   COUNT(CASE WHEN v.[State] = N'Boş' THEN 1 END) AS Available
            FROM yys.vBeds v WHERE v.RoomId = r.Id
        ) n
        """;

    private static async Task<IResult> SearchAsync(SearchRequest request, bool rooms, Db db, CancellationToken ct)
    {
        if (request.Page < 1 || request.PageSize is < 1 or > 100 || request.BlockId is <= 0)
            throw Invalid("Sayfa ve bina numarası pozitif, sayfa boyutu 1 ile 100 arasında olmalı.");

        var address = AddressParts(SearchTerm(request.Q));
        // A101 ve A101-02 kısa biçimleri olası tüm adresleri getirir.
        // A / 101 / 02 biçimi her bileşeni ayrı ve tam karşılaştırır.
        var match = (rooms, address.Length) switch
        {
            (true, 1) => """
                @term=N'' OR CHARINDEX(@term, CONCAT(x.BlockCode,x.[Number]))>0
                OR (CHARINDEX(N'-',@term)>0 AND EXISTS (
                    SELECT 1 FROM yys.Bed d WHERE d.RoomId=x.Id
                    AND CHARINDEX(@term, CONCAT(x.BlockCode,x.[Number],N'-',d.Code))>0))
                """,
            (false, 1) => """
                @term=N'' OR CHARINDEX(@term,x.[Number])>0 OR CHARINDEX(@term,x.[Name])>0
                OR (x.BedId IS NOT NULL
                    AND CHARINDEX(@term,CONCAT(x.BlockCode,x.RoomNumber,N'-',x.BedCode))>0)
                """,
            (true, 2 or 3) => """
                x.BlockCode=@term AND x.[Number]=@roomPart
                AND (@bedPart IS NULL OR EXISTS (
                    SELECT 1 FROM yys.Bed d WHERE d.RoomId=x.Id AND d.Code=@bedPart))
                """,
            (false, 2 or 3) =>
                "x.BlockCode=@term AND x.RoomNumber=@roomPart AND (@bedPart IS NULL OR x.BedCode=@bedPart)",
            _ => "1=0"
        };
        var filter = (rooms, request.Filter ?? "all") switch
        {
            (true, "all") => "1 = 1",
            (false, "all") => "ArchivedAt IS NULL",
            (false, "archived") => "ArchivedAt IS NOT NULL",
            (true, "available") => "Available > 0",
            (true, "occupied") => "Occupied > 0",
            (true, "full") => "Capacity > 0 AND Occupied = Capacity",
            (true, "disabled") => "Enabled = 0",
            (false, "active") => "StayId IS NOT NULL",
            (false, "inactive") => "StayId IS NULL AND ArchivedAt IS NULL",
            (false, "debt") => "Balance > 0 AND ArchivedAt IS NULL",
            _ => throw Invalid("Geçersiz liste filtresi.")
        };
        var sort = (rooms, request.Sort ?? (rooms ? "label" : "number")) switch
        {
            (_, "number") => "[Number]",
            (true, "label") or (false, "bed") => "Label",
            (true, "capacity") => "Capacity",
            (true, "occupied") => "Occupied",
            (true, "available") => "Available",
            (false, "name") => "[Name]",
            (false, "balance") => "Balance",
            _ => throw Invalid("Geçersiz sıralama alanı.")
        };

        // Aynı eşleşme kümesinden hem toplamı hem sayfayı al. Boş sayfada bile toplam korunur.
        // SQL'e yalnızca yukarıdaki sabit ifadeler yerleştirilir.
        var sql = $"""
            SELECT x.* INTO #Matched FROM ({(rooms ? RoomRows : StudentRows)}) x
            WHERE (@blockId IS NULL OR BlockId = @blockId)
              AND ({match})
              AND ({filter});
            SELECT COUNT(*) FROM #Matched;
            SELECT * FROM #Matched ORDER BY {sort} {(request.Desc ? "DESC" : "ASC")}, Id
            OFFSET @skip ROWS FETCH NEXT @take ROWS ONLY;
            """;
        var args = new
        {
            term = address[0], roomPart = address.ElementAtOrDefault(1), bedPart = address.ElementAtOrDefault(2),
            request.BlockId, skip = (request.Page - 1L) * request.PageSize, take = request.PageSize
        };
        await using var cn = await db.OpenAsync(ct);
        using var results = await cn.QueryMultipleAsync(new CommandDefinition(sql, args, cancellationToken: ct));
        var total = await results.ReadSingleAsync<int>();
        var items = await results.ReadAsync();
        return Results.Ok(new { items, total, request.Page, request.PageSize });
    }

    private const string Clock = "DECLARE @now datetime2(3) = yys.LocalNow();\n";
    private const string Overdue = "v.DueDate < CONVERT(date, @now) AND v.Balance > 0";
    private const string ActiveLeave = """
        l.[Status] = N'Onaylandı' AND l.StartAt <= @now AND @now < l.EndAt
        AND t.StartAt <= @now AND (t.EndAt IS NULL OR @now < t.EndAt)
        """;

    private static async Task<IResult> DashboardAsync(Db db, CancellationToken ct)
    {
        const string sql = Clock + $"""
            SELECT @now AS [AsOf],
                COUNT(CASE WHEN b.[State] <> N'Kaldırıldı' THEN 1 END) AS Capacity,
                   COUNT(CASE WHEN b.[State] = N'Bakımda' THEN 1 END) AS Maintenance,
                   COUNT(CASE WHEN b.Enabled = 1 THEN 1 END) AS OperationalCapacity,
                COUNT(CASE WHEN b.[State] = N'Dolu' THEN 1 END) AS Occupied,
                COUNT(CASE WHEN b.[State] = N'Boş' THEN 1 END) AS Available,
                (SELECT ISNULL(SUM(v.Balance), 0) FROM yys.vBalances v WHERE {Overdue}) AS Overdue,
                (SELECT COUNT(*) FROM yys.vBalances v WHERE {Overdue}) AS OverdueCount,
                (SELECT COUNT(*) FROM yys.LeaveRequest WHERE [Status] = N'Bekliyor') AS PendingLeaves,
                (SELECT COUNT(*) FROM yys.LeaveRequest l JOIN yys.Stay t ON t.Id = l.StayId
                 WHERE {ActiveLeave}) AS ActiveLeaves,
                (SELECT COUNT(*) FROM yys.Student WHERE ArchivedAt IS NULL) AS Students
            FROM yys.vBeds b;

            SELECT a.Id, a.Code, a.[Name], a.[Version], COUNT(CASE WHEN v.[State] <> N'Kaldırıldı' THEN 1 END) AS Physical,
                   COUNT(CASE WHEN v.[State] = N'Boş' THEN 1 END) AS Available,
                   COUNT(CASE WHEN v.[State] <> N'Kaldırıldı' THEN 1 END) AS Capacity,
                   COUNT(CASE WHEN v.[State] = N'Bakımda' THEN 1 END) AS Maintenance,
                   COUNT(CASE WHEN v.Enabled = 1 THEN 1 END) AS OperationalCapacity,
                   COUNT(CASE WHEN v.Enabled = 1 AND v.[State] = N'Dolu' THEN 1 END) AS Occupied
            FROM yys.[Block] a LEFT JOIN yys.vBeds v ON v.BlockId = a.Id
            GROUP BY a.Id, a.Code, a.[Name], a.[Version] ORDER BY a.Code, a.Id;

            SELECT TOP (4) l.Id, s.Id AS StudentId, CONCAT(s.FirstName, N' ', s.LastName) AS StudentName,
                   l.StartAt, l.EndAt, l.[Status]
            FROM yys.LeaveRequest l JOIN yys.Stay t ON t.Id = l.StayId JOIN yys.Student s ON s.Id = t.StudentId
            WHERE l.[Status] = N'Bekliyor' ORDER BY l.StartAt DESC, l.Id DESC;

            SELECT TOP (8) g.Id, s.Id AS StudentId, s.[Number] AS StudentNumber,
                   CONCAT(s.FirstName, N' ', s.LastName) AS StudentName, g.Direction, g.EventAt
            FROM yys.GateEvent g JOIN yys.Stay t ON t.Id = g.StayId JOIN yys.Student s ON s.Id = t.StudentId
            ORDER BY g.EventAt DESC, g.Id DESC;
            """;
        await using var cn = await db.OpenAsync(ct);
        using var rows = await cn.QueryMultipleAsync(new CommandDefinition(sql, cancellationToken: ct));
        IDictionary<string, object> summary = await rows.ReadSingleAsync();
        summary["blocks"] = await rows.ReadAsync();
        summary["leaves"] = await rows.ReadAsync();
        summary["gates"] = await rows.ReadAsync();
        return Results.Ok(summary);
    }

    private static async Task<IResult> BedsAsync(int? blockId, int? roomId, Db db, CancellationToken ct)
    {
        if (blockId is <= 0 || roomId is <= 0) throw Invalid("Bina ve oda numarası pozitif olmalı.");
        const string sql = """
            SELECT v.*, b.Id, b.Code, b.[Version], b.Enabled AS BedEnabled, s.[Number] AS StudentNumber,
                   CASE WHEN s.Id IS NOT NULL THEN CONCAT(s.FirstName, N' ', s.LastName) END AS StudentName
            FROM yys.vBeds v
            JOIN yys.Bed b ON b.Id = v.BedId
            LEFT JOIN yys.Student s ON s.Id = v.StudentId
            WHERE (@blockId IS NULL OR v.BlockId = @blockId) AND (@roomId IS NULL OR v.RoomId = @roomId)
            ORDER BY v.BlockCode, v.RoomNumber, v.BedCode, v.BedId;
            """;
        await using var cn = await db.OpenAsync(ct);
        var command = new CommandDefinition(sql, new { blockId, roomId }, cancellationToken: ct);
        return Results.Ok(await cn.QueryAsync(command));
    }

    private const string Lookups = """
        SELECT Id, Code, [Name], [Version] FROM yys.[Block] ORDER BY Code, Id;
        SELECT Id, [Name] FROM yys.FeeType ORDER BY [Name], Id;
        SELECT s.Id, s.Code, s.[Name], s.[Version], COUNT(d.Id) AS AssignmentCount
        FROM yys.Staff s LEFT JOIN yys.StaffDuty d ON d.StaffId = s.Id AND d.CancelledAt IS NULL
        GROUP BY s.Id, s.Code, s.[Name], s.[Version] ORDER BY s.Code, s.Id;
        SELECT Id, [Name], [Version] FROM yys.Duty ORDER BY [Name], Id;
        SELECT a.Id, a.StaffId, a.DutyId, s.[Name] AS StaffName, d.[Name] AS DutyName, a.StartAt, a.EndAt,
               a.BlockId, a.CancelledAt, a.CancelReason, a.PreviousId, a.[Version]
        FROM yys.StaffDuty a JOIN yys.Staff s ON s.Id = a.StaffId JOIN yys.Duty d ON d.Id = a.DutyId
        ORDER BY a.StartAt DESC, a.Id DESC;
        """ + StudentRows + " WHERE t.Id IS NOT NULL ORDER BY s.[Number], s.Id;";

    private const string Profile = StudentRows + " WHERE s.Id = @id;\n" + """
        SELECT t.Id, t.StudentId, t.StartAt, t.EndAt, ISNULL(SUM(v.Balance), 0) AS Balance
        FROM yys.Stay t LEFT JOIN yys.vBalances v ON v.StayId = t.Id
        WHERE t.StudentId = @id GROUP BY t.Id, t.StudentId, t.StartAt, t.EndAt
        ORDER BY t.StartAt DESC, t.Id DESC;
        """;

    // Geçmişi gösterirken bugünkü yatak sahibini değil, ilgili konaklamanın öğrencisini bağla.
    private const string PlacementsSql = """
        SELECT p.Id, p.StayId, s.Id AS StudentId, s.[Number] AS StudentNumber,
               CONCAT(s.FirstName, N' ', s.LastName) AS StudentName, p.BedId, b.RoomId, b.BlockId,
               b.Label, b.BlockCode, b.RoomNumber, b.BedCode, p.StartAt, p.EndAt
        FROM yys.Placement p JOIN yys.Stay t ON t.Id = p.StayId
        JOIN yys.Student s ON s.Id = t.StudentId JOIN yys.vBeds b ON b.BedId = p.BedId
        """;

    private const string ChargesSql = $"""
        SELECT v.ChargeId AS Id, v.ChargeId, v.StayId, v.StudentId, s.[Number] AS StudentNumber,
               CONCAT(s.FirstName, N' ', s.LastName) AS StudentName, v.FeeTypeId, f.[Name] AS FeeTypeName,
               v.[Period], v.DueDate, v.Amount, v.Paid, v.Balance,
               CONVERT(bit, CASE WHEN {Overdue} THEN 1 ELSE 0 END) AS Overdue
        FROM yys.vBalances v JOIN yys.Student s ON s.Id = v.StudentId
        JOIN yys.FeeType f ON f.Id = v.FeeTypeId
        """;

    private const string PaymentsSql = """
        SELECT p.Id, p.ChargeId, c.StayId, s.Id AS StudentId, s.[Number] AS StudentNumber,
               CONCAT(s.FirstName, N' ', s.LastName) AS StudentName, p.Amount, p.PaidAt,
               r.Id AS ReversalId, r.ReversedAt, r.Reason, origin.PaymentMode
        FROM yys.Payment p JOIN yys.vPaymentOrigin origin ON origin.Id=p.Id
        JOIN yys.Charge c ON c.Id = p.ChargeId JOIN yys.Stay t ON t.Id = c.StayId
        JOIN yys.Student s ON s.Id = t.StudentId LEFT JOIN yys.PaymentReversal r ON r.PaymentId = p.Id
        """;

    private const string LeavesSql = $"""
        SELECT l.Id, l.StayId, s.Id AS StudentId, s.[Number] AS StudentNumber,
               CONCAT(s.FirstName, N' ', s.LastName) AS StudentName, l.StartAt, l.EndAt,
               l.Reason, l.RejectionReason, l.[Status], l.[Version],
               CONVERT(bit,CASE WHEN l.EndAt<=@now AND l.Status IN(N'Taslak',N'Bekliyor') THEN 1 ELSE 0 END) AS Expired,
               CONVERT(bit, CASE WHEN {ActiveLeave} THEN 1 ELSE 0 END) AS Active
        FROM yys.LeaveRequest l JOIN yys.Stay t ON t.Id = l.StayId JOIN yys.Student s ON s.Id = t.StudentId
        """;

    private const string GatesSql = """
        SELECT g.Id, g.StayId, s.Id AS StudentId, s.[Number] AS StudentNumber,
               CONCAT(s.FirstName, N' ', s.LastName) AS StudentName, g.Direction, g.EventAt
        FROM yys.GateEvent g JOIN yys.Stay t ON t.Id = g.StayId JOIN yys.Student s ON s.Id = t.StudentId
        """;

    private const string Histories =
        PlacementsSql + " WHERE @id IS NULL OR s.Id = @id ORDER BY p.StartAt DESC, p.Id DESC;\n" +
        ChargesSql + " WHERE @id IS NULL OR s.Id = @id ORDER BY v.[Period] DESC, v.ChargeId DESC;\n" +
        PaymentsSql + " WHERE @id IS NULL OR s.Id = @id ORDER BY p.PaidAt DESC, p.Id DESC;\n" +
        LeavesSql + " WHERE @id IS NULL OR s.Id = @id ORDER BY l.StartAt DESC, l.Id DESC;\n" +
        GatesSql + " WHERE @id IS NULL OR s.Id = @id ORDER BY g.EventAt DESC, g.Id DESC;\n";

    private static async Task<IResult> DetailsAsync(int? id, Db db, CancellationToken ct)
    {
        var sql = Clock + "SELECT @now;\n" + (id is null ? Lookups : Profile + "\nEXEC yys.usp_StudentRecordOptions @id; EXEC yys.usp_AdmissionHistory @id;") + "\n" + Histories;
        await using var cn = await db.OpenAsync(ct);
        using var rows = await cn.QueryMultipleAsync(new CommandDefinition(sql, new { id }, cancellationToken: ct));
        var asOf = await rows.ReadSingleAsync<DateTime>();
        var result = new Dictionary<string, object> { ["asOf"] = asOf };
        if (id is null)
        {
            foreach (var key in new[] { "blocks", "feeTypes", "staff", "duties", "assignments", "residents" })
                result[key] = await rows.ReadAsync();
        }
        else
        {
            result["student"] = await rows.ReadSingleOrDefaultAsync<object>()
                ?? throw new ApiError(404, "not_found", "Öğrenci bulunamadı.");
            result["stays"] = await rows.ReadAsync();
            result["recordState"] = await rows.ReadSingleOrDefaultAsync<string>() ?? "Açık";
            result["admissions"] = await rows.ReadAsync();
        }
        foreach (var key in new[] { "placements", "charges", "payments", "leaves", "gates" })
            result[key] = await rows.ReadAsync();
        return Results.Ok(result);
    }

    private static async Task<IResult> AvailabilityAsync(int? blockId, Db db, CancellationToken ct)
    {
        if (blockId is <= 0) throw Invalid("Bina numarası pozitif olmalı.");
        await using var cn = await db.OpenAsync(ct);
        var cmd = new CommandDefinition("yys.usp_Availability", new { BlockId = blockId },
            commandType: CommandType.StoredProcedure, cancellationToken: ct);
        return Results.Ok(await cn.QueryAsync(cmd));
    }

    private static async Task<IResult> OccupancyAsync(string? asOf, int? blockId, Db db, CancellationToken ct)
    {
        if (blockId is <= 0) throw Invalid("Bina numarası pozitif olmalı.");
        DateTime day = default;
        if (asOf is not null && (asOf.Length != 10 || !DateTime.TryParseExact(asOf, "yyyy-MM-dd",
            CultureInfo.InvariantCulture, DateTimeStyles.None, out day)))
            throw Invalid("Rapor gününü yıl-ay-gün biçiminde girin.");
        await using var cn = await db.OpenAsync(ct);
        var today = await cn.ExecuteScalarAsync<DateTime>(new CommandDefinition(
            "SELECT CONVERT(date, yys.LocalNow())", cancellationToken: ct));
        if (asOf is null) day = today;
        if (day > today) throw ApiError.ReportDay();
        var args = new DynamicParameters();
        args.Add("AsOf", day, DbType.Date);
        args.Add("BlockId", blockId, DbType.Int32);
        var cmd = new CommandDefinition("yys.usp_Report", args,
            commandType: CommandType.StoredProcedure, cancellationToken: ct);
        return Results.Ok(await cn.QueryAsync(cmd));
    }

    private static async Task<IResult> ReportAsync(int id, Db db, CancellationToken ct)
    {
        if (id is < 1 or > 12) throw new ApiError(404, "not_found", "Rapor bulunamadı.");
        var path = Path.Combine(AppContext.BaseDirectory, "Queries", $"Q{id:00}.sql");
        var sql = await File.ReadAllTextAsync(path, ct);
        await using var cn = await db.OpenAsync(ct);
        return Results.Ok(await cn.QueryAsync(new CommandDefinition(sql, cancellationToken: ct)));
    }
}
