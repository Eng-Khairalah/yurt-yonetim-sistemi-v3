using System.Buffers;
using System.Data;
using System.Globalization;
using System.Text;
using System.Text.Json;
using System.Text.Json.Serialization;
using Dapper;
using Microsoft.AspNetCore.Mvc;

public static class WriteEndpoints
{
    public static void MapWrites(this RouteGroupBuilder api)
    {
        const string admin = "Yönetici", operations = "Operasyon", finance = "Muhasebe";

        void Map<T>(string path, string role, Func<WriteService, T, Task<WriteResult>> handle) where T : class
        {
            string[] roles = role == admin ? [admin] : [admin, role];
            api.MapPost(path, ([FromBody] T input, Db db, CancellationToken ct) =>
                handle(new WriteService(db, ct), input))
                .RequireAuthorization(policy => policy.RequireRole(roles))
                .Produces<WriteResult>()
                .ProducesProblem(400).ProducesProblem(401).ProducesProblem(403)
                .ProducesProblem(404).ProducesProblem(409).ProducesProblem(503);
        }

        Map<StudentInput>("/students", operations, (s, r) => s.Student(r));
        Map<StudentRecordInput>("/students/record", admin, (s, r) => s.StudentRecord(r));
        Map<RemoveLocationInput>("/locations/remove", admin, (s, r) => s.RemoveLocation(r));
        Map<BlockInput>("/blocks", operations, (s, r) => s.Block(r));
        Map<RoomInput>("/rooms", operations, (s, r) => s.Room(r));
        Map<BedInput>("/beds", operations, (s, r) => s.Bed(r));
        Map<StaffInput>("/staff", admin, (s, r) => s.Staff(r));
        Map<DutyInput>("/duties", admin, (s, r) => s.Duty(r));
        Map<AssignmentInput>("/assignments", admin, (s, r) => s.Assign(r));
        Map<CheckInInput>("/check-in", operations, (s, r) => s.CheckIn(r));
        Map<TransferInput>("/transfer", operations, (s, r) => s.Transfer(r));
        api.MapCheckOut(admin, operations);
        Map<ChargeInput>("/charges", finance, (s, r) => s.Charge(r));
        api.MapPaymentIntents(admin, finance);
        Map<PaymentInput>("/payments", finance, (s, r) => s.Payment(r));
        Map<ReverseInput>("/reverse", finance, (s, r) => s.Reverse(r));
        Map<LeaveInput>("/leaves", operations, (s, r) => s.Leave(r));
        Map<DecisionInput>("/decide", operations, (s, r) => s.Decide(r));
        Map<DraftInput>("/delete-draft", operations, (s, r) => s.DeleteDraft(r));
        Map<GateInput>("/gate", operations, (s, r) => s.Gate(r));
    }
}

public sealed record WriteResult(int Id);
public sealed record StudentInput(string Number, string FirstName, string LastName, DateOnly BirthDate,
    string? Phone = null, int? Id = null, string? Version = null, int? AdmissionBlockId = null);
public sealed record BlockInput(string Code, string Name, int? Id = null, string? Version = null);
public sealed record StudentRecordInput(int Id, string Version, bool? Archive);
public sealed record RemoveLocationInput(string Kind, int Id, string Version);
public sealed record RoomInput(int BlockId, string Number, bool Enabled = true, int? Id = null, string? Version = null, int InitialCapacity = 0);
public sealed record BedInput(int RoomId, string Code, bool Enabled = true, int? Id = null, string? Version = null);
public sealed record StaffInput(string Code, string Name, int? Id = null, string? Version = null);
public sealed record DutyInput(string Name, int? Id = null, string? Version = null);
public sealed record AssignmentInput(int StaffId, int DutyId, DateTime StartAt, DateTime EndAt,
    int? BlockId = null, int? Id = null, string? Version = null, string? Reason = null, bool Cancel = false, bool Shift = false);
public sealed record CheckInInput(int StudentId, int BedId);
public sealed record TransferInput(int PlacementId, int BedId);
public sealed record CheckOutInput(int StayId, bool ConfirmDebt = false, string? Preview = null);
public sealed record ChargeInput(int StayId, int FeeTypeId, DateOnly Period, DateOnly DueDate,
    [property: JsonConverter(typeof(LiraConverter))] decimal Amount);
[JsonUnmappedMemberHandling(JsonUnmappedMemberHandling.Disallow)]
public sealed record PaymentInput(int ChargeId,
    [property: JsonConverter(typeof(LiraConverter))] decimal Amount, Guid RequestKey);
public sealed record ReverseInput(int PaymentId, string Reason);
public sealed record LeaveInput(int StayId, DateTime StartAt, DateTime EndAt, string Reason);
public sealed record DecisionInput(int Id, string Status, string Version, string? RejectionReason = null);
public sealed record DraftInput(int Id);
public sealed record GateInput(int StayId, string Direction);

// İstemciden gelen tutarı SQL'e ulaşmadan denetle. Kuruş altını yuvarlama.
public sealed class LiraConverter : JsonConverter<decimal>
{
    public override decimal Read(ref Utf8JsonReader reader, Type typeToConvert, JsonSerializerOptions options)
    {
        var text = reader.TokenType switch
        {
            JsonTokenType.Number => reader.HasValueSequence
                ? Encoding.UTF8.GetString(reader.ValueSequence.ToArray())
                : Encoding.UTF8.GetString(reader.ValueSpan),
            JsonTokenType.String => reader.GetString(),
            _ => null
        };
        var raw = WriteService.Digits(text?.Trim() ?? "").Replace(',', '.').Replace('٫', '.');
        var dot = raw.IndexOf('.');
        if (raw.Length is 0 or > 13 || dot == 0 || (dot >= 0 && raw.Length - dot is not (2 or 3))
            || raw.Any(c => !char.IsAsciiDigit(c) && c != '.')
            || !decimal.TryParse(raw, NumberStyles.AllowDecimalPoint, CultureInfo.InvariantCulture, out var value))
            throw new ApiError(400, "amount", "Tutarı binlik ayırıcı olmadan en fazla iki ondalık basamakla girin.");
        return value;
    }

    public override void Write(Utf8JsonWriter writer, decimal value, JsonSerializerOptions options) =>
        writer.WriteNumberValue(value);
}

internal sealed class WriteService(Db db, CancellationToken ct)
{
    private static ApiError Invalid(string message) => new(400, "validation", message);

    internal static string Digits(string value) => string.Create(value.Length, value, (target, source) =>
    {
        for (var i = 0; i < source.Length; i++)
            target[i] = source[i] switch
            {
                >= '٠' and <= '٩' => (char)('0' + source[i] - '٠'),
                >= '۰' and <= '۹' => (char)('0' + source[i] - '۰'),
                _ => source[i]
            };
    });

    private static string Text(string? value, int max, string label)
    {
        if (string.IsNullOrWhiteSpace(value) || value.Trim().Length > max || value.Contains('\0'))
            throw Invalid($"{label} alanını doldurun. En fazla {max} karakter kullanın.");
        return value.Trim();
    }

    private static string StudentName(string? value, string label)
    {
        var name = Text(value, 60, label);
        bool letter = false;
        foreach (var rune in value!.EnumerateRunes())
        {
            if (Rune.IsLetter(rune)) { letter = true; continue; }
            if (letter && Rune.GetUnicodeCategory(rune) is UnicodeCategory.NonSpacingMark
                or UnicodeCategory.SpacingCombiningMark or UnicodeCategory.EnclosingMark) continue;
            if (rune.Value is ' ' or '-' or '‐' or '‑' or '\'' or 0x2019) { letter = false; continue; }
            throw Invalid($"{label} yalnızca harf, boşluk, kesme işareti ve kısa çizgi içerebilir.");
        }
        if (!name.EnumerateRunes().Any(Rune.IsLetter)) throw Invalid($"{label} en az bir harf içermelidir.");
        return name;
    }

    private static string? Phone(string? value)
    {
        if (string.IsNullOrWhiteSpace(value)) return null;
        var phone = Digits(Text(value, 24, "Telefon"));
        if (!System.Text.RegularExpressions.Regex.IsMatch(phone, @"\A(?:0?[2-5][0-9]{9}|\+[1-9][0-9]{7,14})\z"))
            throw Invalid("Telefon numarasını 05XXXXXXXXX veya uluslararası +ülke kodu biçiminde girin.");
        return phone;
    }

    private static int Key(int id) => id > 0 ? id : throw Invalid("Geçerli bir kayıt seçin.");
    private static int? Existing(int? id) => id is null ? null : Key(id.Value);

    private static byte[]? Version(int? id, string? value)
    {
        if (id is null && value is null) return null;
        var buffer = new byte[8];
        if (id is null || value is null || value.Length != 12 ||
            !Convert.TryFromBase64String(value, buffer, out var length) || length != 8)
            throw Invalid("Güncel kayıt sürümü gerekli. Kaydı yeniden açın.");
        return buffer;
    }

    private static decimal Money(decimal amount) => amount is > 0 and <= 9999999999.99m
        ? amount : throw Invalid("Tutar 0,01 ile 9.999.999.999,99 TL arasında olmalıdır.");

    private static DynamicParameters Interval(DateTime start, DateTime end, object fields)
    {
        if (start == default || end <= start || start.Kind != DateTimeKind.Unspecified
            || end.Kind != DateTimeKind.Unspecified || start.Ticks % TimeSpan.TicksPerMillisecond != 0
            || end.Ticks % TimeSpan.TicksPerMillisecond != 0)
            throw Invalid("İstanbul yerel saatini kullanın. Bitiş başlangıçtan sonra olmalıdır.");
        var args = new DynamicParameters(fields);
        args.Add("StartAt", start, DbType.DateTime2, scale: 3);
        args.Add("EndAt", end, DbType.DateTime2, scale: 3);
        return args;
    }

    private async Task<WriteResult> Execute(string proc, object parameters)
    {
        await using var connection = await db.OpenAsync(ct);
        var command = new CommandDefinition(proc, parameters, commandType: CommandType.StoredProcedure,
            cancellationToken: ct);
        return new WriteResult(await connection.QuerySingleAsync<int>(command));
    }

    public Task<WriteResult> Student(StudentInput r)
    {
        var today = DateOnly.FromDateTime(TimeZoneInfo.ConvertTimeBySystemTimeZoneId(DateTime.UtcNow, "Turkey Standard Time"));
        if (r.BirthDate.Year < 1900 || r.BirthDate >= today)
            throw Invalid("Doğum tarihi 1900 yılından itibaren ve bugünden önce olmalıdır.");
        var args = new DynamicParameters(new
        {
            Number = Digits(Text(r.Number, 20, "Öğrenci numarası")),
            FirstName = StudentName(r.FirstName, "Ad"),
            LastName = StudentName(r.LastName, "Soyad"),
            Phone = Phone(r.Phone),
            Id = Existing(r.Id), Version = Version(r.Id, r.Version)
        });
        args.Add("BirthDate", r.BirthDate.ToDateTime(TimeOnly.MinValue), DbType.Date);
        if (r.AdmissionBlockId is int block)
        {
            if (r.Id != null) throw Invalid("Mevcut öğrenci için kabul atamasını kullanın.");
            args.Add("BlockId", Key(block));
            return Execute("yys.usp_AssignAdmission", args);
        }
        return Execute("yys.usp_Student", args);
    }

    public Task<WriteResult> Block(BlockInput r) => Execute("yys.usp_Block", new
    {
        Code = Digits(Text(r.Code, 12, "Bina kodu")), Name = Text(r.Name, 80, "Bina adı"),
        Id = Existing(r.Id), Version = Version(r.Id, r.Version)
    });

    public Task<WriteResult> StudentRecord(StudentRecordInput r) => Execute("yys.usp_StudentRecord", new
    {
        Id = Key(r.Id), Version = Version(r.Id, r.Version), Archive = r.Archive ?? throw Invalid("Kayıt işlemi gerekli.")
    });

    public Task<WriteResult> RemoveLocation(RemoveLocationInput r) => Execute("yys.usp_RemoveLocation", new
    {
        Kind = r.Kind is "Room" or "Block" ? r.Kind : throw Invalid("Kayıt türü geçersiz."),
        Id = Key(r.Id), Version = Version(r.Id, r.Version)
    });

    public Task<WriteResult> Room(RoomInput r) => Execute("yys.usp_Room", new
    {
        BlockId = Key(r.BlockId), Number = Digits(Text(r.Number, 12, "Oda numarası")),
        InitialCapacity = r.InitialCapacity is >= 0 and <= 500 && (r.Id is null || r.InitialCapacity == 0)
            ? r.InitialCapacity : throw new ApiError(400,"capacity","Başlangıç kapasitesi 0 ile 500 arasında olmalıdır."),
        r.Enabled, Id = Existing(r.Id), Version = Version(r.Id, r.Version)
    });

    public Task<WriteResult> Bed(BedInput r) => Execute("yys.usp_Bed", new
    {
        RoomId = Key(r.RoomId), Code = Digits(Text(r.Code, 12, "Yatak kodu")),
        r.Enabled, Id = Existing(r.Id), Version = Version(r.Id, r.Version)
    });

    public Task<WriteResult> Staff(StaffInput r) => Execute("yys.usp_Staff", new
    {
        Code = Digits(Text(r.Code, 20, "Personel kodu")), Name = Text(r.Name, 100, "Ad soyad"),
        Id = Existing(r.Id), Version = Version(r.Id, r.Version)
    });

    public Task<WriteResult> Duty(DutyInput r) => Execute("yys.usp_Duty", new
    {
        Name = Text(r.Name, 80, "Görev adı"),
        Id = Existing(r.Id), Version = Version(r.Id, r.Version)
    });

    public Task<WriteResult> Assign(AssignmentInput r) => Schedule(r, false);
    public Task<WriteResult> ScheduleLocal(AssignmentInput r) => Schedule(r, true);

    private Task<WriteResult> Schedule(AssignmentInput r, bool local)
    {
        if (local && r.BlockId != null) throw Invalid("Bina oturumdan belirlenir.");
        var proc = local ? "yys.usp_BlockShift" : "yys.usp_Assign";
        var id = Existing(r.Id);
        var version = Version(id, r.Version);
        if (id is null && (r.Cancel || r.Reason != null))
            throw Invalid("Değiştirilecek görevi seçin.");
        var reason = id.HasValue ? Text(r.Reason, 240, "Gerekçe") : null;
        if (r.Cancel)
            return Execute(proc, new { Id=id, Version=version, Reason=reason, r.Cancel });
        if (r.StartAt >= r.EndAt) throw Invalid("Başlangıç tarihi bitiş tarihinden önce olmalıdır.");
        var args = Interval(r.StartAt, r.EndAt, new {
            StaffId = Key(r.StaffId), DutyId = Key(r.DutyId), Id=id, Version=version, Reason=reason
        });
        if (!local) { args.Add("BlockId", Existing(r.BlockId), DbType.Int32); args.Add("Shift",r.Shift); }
        return Execute(proc, args);
    }

    public Task<WriteResult> CheckIn(CheckInInput r) => Execute("yys.usp_CheckIn",
        new { StudentId = Key(r.StudentId), BedId = Key(r.BedId) });

    public Task<WriteResult> Transfer(TransferInput r) => Execute("yys.usp_TransferBed",
        new { PlacementId = Key(r.PlacementId), BedId = Key(r.BedId) });

    public Task<WriteResult> CheckOut(CheckOutInput r, byte[] stamp) => Execute("yys.usp_CheckOut",
        new { StayId = Key(r.StayId), r.ConfirmDebt, Preview = stamp });

    public Task<WriteResult> Charge(ChargeInput r)
    {
        if (r.Period == default || r.Period.Day != 1 || r.DueDate < r.Period)
            throw Invalid("Dönemi ayın ilk günü olarak seçin. Vade dönemden önce olamaz.");
        var args = new DynamicParameters(new { StayId = Key(r.StayId), FeeTypeId = Key(r.FeeTypeId) });
        args.Add("Period", r.Period.ToDateTime(TimeOnly.MinValue), DbType.Date);
        args.Add("DueDate", r.DueDate.ToDateTime(TimeOnly.MinValue), DbType.Date);
        args.Add("Amount", Money(r.Amount), DbType.Decimal, precision: 12, scale: 2);
        return Execute("yys.usp_Charge", args);
    }

    // Hazırlık ve tahsilat aynı tutar, kayıt ve anahtar doğrulamasını kullanır.
    internal static DynamicParameters PaymentParameters(PaymentInput r)
    {
        if (r.RequestKey == Guid.Empty) throw Invalid("Ödeme istek anahtarı gerekli.");
        var args = new DynamicParameters(new { ChargeId = Key(r.ChargeId), r.RequestKey });
        args.Add("Amount", Money(r.Amount), DbType.Decimal, precision: 12, scale: 2);
        return args;
    }

    public Task<WriteResult> Payment(PaymentInput r)
    {
        var args=PaymentParameters(r);
        args.Add("Mode",db.PaymentMode);
        return Execute("yys.usp_Payment",args);
    }

    public Task<WriteResult> Reverse(ReverseInput r) => Execute("yys.usp_Reverse",
        new { PaymentId = Key(r.PaymentId), Reason = Text(r.Reason, 240, "İptal gerekçesi") });

    public Task<WriteResult> Leave(LeaveInput r) => Execute("yys.usp_Leave",
        Interval(r.StartAt, r.EndAt, new { StayId = Key(r.StayId), Reason = Text(r.Reason, 240, "İzin gerekçesi") }));

    public Task<WriteResult> Decide(DecisionInput r)
    {
        if (r.Status is not ("Bekliyor" or "Onaylandı" or "Reddedildi" or "İptal"))
            throw Invalid("Geçerli bir izin durumu seçin.");
        return Execute("yys.usp_Decide", new { Id = Key(r.Id), r.Status, Version = Version(r.Id, r.Version),
            RejectionReason = PortalLeaves.Rejection(r.Status, r.RejectionReason) });
    }

    public Task<WriteResult> DeleteDraft(DraftInput r) => Execute("yys.usp_DeleteLeaveDraft", new { Id = Key(r.Id) });

    public Task<WriteResult> Gate(GateInput r)
    {
        if (r.Direction is not ("Çıkış" or "Giriş")) throw Invalid("Giriş veya çıkış yönünü seçin.");
        return Execute("yys.usp_Gate", new { StayId = Key(r.StayId), r.Direction });
    }
}
