using Dapper;
using System.Data;
using System.Text.Json;
using System.Text.Json.Serialization;
using System.Buffers.Binary;

public static class Programs
{
    [JsonUnmappedMemberHandling(JsonUnmappedMemberHandling.Disallow)]
    public sealed record Edit(string Action, int? Id, byte[]? Version, string? Name, string? Organizer,
        string? Description, string? Location, DateTime? StartsAt, DateTime? OpensAt, DateTime? ClosesAt,
        int? Capacity, int[]? Blocks, byte[]? Png, string? AltText, bool RemovePoster = false);
    [JsonUnmappedMemberHandling(JsonUnmappedMemberHandling.Disallow)]
    public sealed record Apply(int ProgramId, string Action, int? Id, byte[]? Version, string? Reason);

    static ApiError Invalid() => new(400,"invalid","Program bilgilerini, tarihleri ve görseli kontrol edin.");

    static void ValidatePoster(byte[] png)
    {
        if (png.Length is < 67 or > 524288 ||
            !png.AsSpan(0,8).SequenceEqual(new byte[]{137,80,78,71,13,10,26,10})) throw Invalid();
        var offset = 8;
        var hasData = false;
        while (offset <= png.Length-12)
        {
            int size = BinaryPrimitives.ReadInt32BigEndian(png.AsSpan(offset));
            if (size < 0 || size > png.Length-offset-12) throw Invalid();
            uint crc = 0xffffffff;
            foreach (byte value in png.AsSpan(offset+4,size+4))
            {
                crc ^= value;
                for (int bit=0;bit<8;bit++) crc=(crc>>1)^((crc&1)==0?0u:0xedb88320u);
            }
            if (~crc != BinaryPrimitives.ReadUInt32BigEndian(png.AsSpan(offset+8+size))) throw Invalid();
            var type = png.AsSpan(offset+4,4);
            if (offset == 8)
            {
                if (size != 13 || !type.SequenceEqual("IHDR"u8) ||
                    BinaryPrimitives.ReadInt32BigEndian(png.AsSpan(16)) is < 1 or > 1600 ||
                    BinaryPrimitives.ReadInt32BigEndian(png.AsSpan(20)) is < 1 or > 1600) throw Invalid();
            }
            else if (type.SequenceEqual("IDAT"u8)) hasData |= size > 0;
            else if (type.SequenceEqual("IEND"u8))
            {
                if (!hasData || size != 0 || offset+12 != png.Length) throw Invalid();
                return;
            }
            else if (type.SequenceEqual("IHDR"u8) || type.SequenceEqual("acTL"u8)) throw Invalid();
            offset += size+12;
        }
        throw Invalid();
    }

    public static void MapPrograms(this RouteGroupBuilder api)
    {
        var group = api.MapGroup("/programs").RequireAuthorization(p=>p.RequireRole("Öğrenci","Yönetici"));
        group.MapGet("", async (int page, bool? mine, string? q, string? filter, int? id, string? applicant, string? decision, int? part, int? focus, Db db, CancellationToken ct) =>
        {
            if (part is <=0 || focus is <=0 || applicant?.Length>100 || decision?.Length>20 || page<1 || q?.Length>100 || filter?.Length>20 || id is <=0) throw Invalid();
            await using var cn = await db.OpenAsync(ct);
            using var rows = await cn.QueryMultipleAsync(new CommandDefinition("yys.usp_Programs",
                new {Page=page, Mine=mine??false, Q=q?.Trim()??"", Filter=filter??"", Id=id, Applicant=applicant?.Trim()??"", Decision=decision??"", Part=part??1, Focus=focus},
                commandType:CommandType.StoredProcedure,cancellationToken:ct));
            return Results.Ok(new {items=await rows.ReadAsync(),applications=await rows.ReadAsync(),audience=await rows.ReadAsync()});
        });
        group.MapGet("/{id:int}/poster", async (int id, Db db, HttpContext ctx, CancellationToken ct) =>
        {
            await using var cn = await db.OpenAsync(ct);
            var bytes = await cn.QuerySingleOrDefaultAsync<byte[]>(new CommandDefinition("yys.usp_ProgramPoster",
                new {Id=id}, commandType:CommandType.StoredProcedure,cancellationToken:ct));
            ctx.Response.Headers.CacheControl="private, no-store";
            ctx.Response.Headers.XContentTypeOptions="nosniff";
            return bytes==null ? Results.NotFound() : Results.Bytes(bytes,"image/png");
        });
        group.MapPost("/apply", async (Apply input, Db db, CancellationToken ct) =>
        {
            if (input.ProgramId<1 || (input.Action=="Başvur" ? input.Id!=null || input.Version!=null || input.Reason!=null :
                input.Action is not ("Onaylandı" or "Reddedildi" or "Geri çekildi") || input.Id is not >0 ||
                input.Version is not {Length:8} || string.IsNullOrWhiteSpace(input.Reason) || input.Reason.Length>400)) throw Invalid();
            await using var cn=await db.OpenAsync(ct);
            return Results.Ok(await cn.QuerySingleAsync(new CommandDefinition("yys.usp_ProgramApply",
                input,commandType:CommandType.StoredProcedure,cancellationToken:ct)));
        });
        group.MapPost("", Save).RequireAuthorization(p=>p.RequireRole("Yönetici"));
    }
    static async Task<IResult> Save(Edit input, Db db, CancellationToken ct)
    {
        if (input.Action is not ("Kaydet" or "Yayınla" or "İptal" or "Arşiv") ||
            (input.Id==null ? input.Action!="Kaydet" || input.Version!=null : input.Id<1 || input.Version is not {Length:8}))
            throw Invalid();
        if (input.Action=="Kaydet")
        {
            static bool Bad(string? value,int max) => string.IsNullOrWhiteSpace(value) || value.Length>max;
            if (Bad(input.Name,100) || Bad(input.Description,600) || Bad(input.Organizer,100) || Bad(input.Location,120) ||
                input.Capacity is not (>=1 and <=10000) || input.StartsAt?.Kind!=DateTimeKind.Unspecified ||
                input.OpensAt?.Kind!=DateTimeKind.Unspecified || input.ClosesAt?.Kind!=DateTimeKind.Unspecified ||
                input.OpensAt>=input.ClosesAt || input.ClosesAt>input.StartsAt || input.Blocks==null ||
                input.Blocks.Length>500 || input.Blocks.Any(x=>x<1) || input.Blocks.Distinct().Count()!=input.Blocks.Length)
                throw Invalid();
            if (input.Png!=null)
            {
                if (input.RemovePoster || Bad(input.AltText,160)) throw Invalid();
                ValidatePoster(input.Png);
            }
        }
        var args=new DynamicParameters(new {input.Action,input.Id,input.Version,Name=input.Name?.Trim(),
            Organizer=input.Organizer?.Trim(),Description=input.Description?.Trim(),Location=input.Location?.Trim(),
            input.Capacity,Blocks=JsonSerializer.Serialize(input.Blocks),input.Png,AltText=input.AltText?.Trim(),input.RemovePoster});
        args.Add("StartsAt",input.StartsAt,DbType.DateTime2,scale:3);
        args.Add("OpensAt",input.OpensAt,DbType.DateTime2,scale:3);
        args.Add("ClosesAt",input.ClosesAt,DbType.DateTime2,scale:3);
        await using var cn=await db.OpenAsync(ct);
        return Results.Ok(await cn.QuerySingleAsync(new CommandDefinition("yys.usp_ProgramSave",
            args,commandType:CommandType.StoredProcedure,cancellationToken:ct)));
    }
}
