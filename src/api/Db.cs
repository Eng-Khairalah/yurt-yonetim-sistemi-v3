using System.Security.Claims;
using System.Security.Cryptography;
using System.Text.Json;
using System.Text.RegularExpressions;
using Dapper;
using Microsoft.AspNetCore.Identity;
using Microsoft.Data.SqlClient;

public sealed class Db(IHttpContextAccessor accessor)
{
    public static readonly string Database = Environment.GetEnvironmentVariable("YYS_DATABASE")
        ?? throw new InvalidOperationException("YYS_DATABASE zorunludur.");

    static async Task<SqlConnection> Connect(CancellationToken ct)
    {
        if (!Regex.IsMatch(Database, @"^YYS_V3_(Dev|Demo|Test_[a-zA-Z0-9_]{1,50}|Demo_[a-zA-Z0-9_]{1,50})$"))
            throw new InvalidOperationException("Hedef geçersiz.");
        var cs = new SqlConnectionStringBuilder {
            DataSource = @".\SQLEXPRESS", InitialCatalog = Database, IntegratedSecurity = true,
            // EXECUTE AS bağlamı bu fiziksel bağlantıyla sona erer.
            Pooling = false, TrustServerCertificate = true, Encrypt = true, ConnectTimeout = 5, ApplicationName = "YYS V3"
        };
        var cn = new SqlConnection(cs.ConnectionString);
        try
        {
            await cn.OpenAsync(ct);
            const string verify = """
                SELECT CASE WHEN DB_NAME()=@db AND CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) COLLATE Latin1_General_100_CI_AS=@server
                AND EXISTS(SELECT 1 FROM sys.extended_properties WHERE class=0 AND name=N'YYS.Project'
                    AND CONVERT(nvarchar(128),value)=N'yurt-v3:67ac3c4d:'+@db) THEN 1 ELSE 0 END
                """;
            if (await cn.ExecuteScalarAsync<int>(new CommandDefinition(verify,
                new { db = Database, server = Environment.MachineName + @"\SQLEXPRESS" }, cancellationToken: ct)) != 1)
                throw new ApiError(503, "database", "Veritabanı kimliği doğrulanamadı.");
            return cn;
        }
        catch { await cn.DisposeAsync(); throw; }
    }

    public string PaymentMode => accessor.HttpContext?.User.IsInRole("Öğrenci")==true ? "Demo" : "Personel";

    public async Task<SqlConnection> OpenAsync(CancellationToken ct = default)
    {
        var cn = await Connect(ct);
        try
        {
            var user = accessor.HttpContext?.User;
            var id = user?.FindFirstValue(ClaimTypes.NameIdentifier);
            var version = user?.FindFirstValue("version");
            await cn.ExecuteAsync(new CommandDefinition("""
                EXEC sys.sp_set_session_context @key=N'AccountId', @value=@actor;
                EXEC sys.sp_set_session_context @key=N'AccountVersion', @value=@version;
                EXECUTE AS USER='YysApp';
                """, new { actor = id is null ? (int?)null : int.Parse(id),
                    version = version is null ? null : Convert.FromBase64String(version) }, cancellationToken: ct));
            return cn;
        }
        catch { await cn.DisposeAsync(); throw; }
    }

    // Yalnız kurulum komutundan çağrılır. Var olan hesapların parolalarını değiştirmez.
    public static async Task SeedAccounts()
    {
        var dir = Path.GetFullPath(Path.Combine(AppContext.BaseDirectory, "../../../../../.local"));
        Directory.CreateDirectory(dir);
        var path = Path.Combine(dir, Database + ".json");
        await using var cn = await Connect(default);
        using var tx = cn.BeginTransaction();
        var complete = await cn.ExecuteScalarAsync<bool>("""
            DECLARE @lock int;
            EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=15000;
            IF @lock<0 THROW 51930,N'Hesap yükleme kilidi alınamadı.',1;
            IF NOT EXISTS(SELECT 1 FROM dbo.SeedVersion WITH(UPDLOCK,HOLDLOCK)
                WHERE Id=1 AND [Profile] IN (N'Small',N'Demo') AND [Version]=1)
                THROW 51930,N'Örnek veri sürümü doğrulanamadı. Hesap oluşturulmadı.',1;
            IF EXISTS(SELECT 1 FROM dbo.SeedVersion WHERE ProvisionedAt IS NULL)
               AND EXISTS(SELECT 1 FROM yys.Account WITH(UPDLOCK,HOLDLOCK))
                THROW 51930,N'Hesaplar zaten mevcut. Erişim bilgileri değiştirilmedi.',1;
            SELECT CONVERT(bit,IIF(ProvisionedAt IS NULL,0,1)) FROM dbo.SeedVersion WHERE Id=1;
            """, transaction: tx);
        if (complete)
        {
            if (!File.Exists(path)) throw new InvalidOperationException("Hesaplar var fakat yerel erişim dosyası eksik.");
            tx.Commit();
            return;
        }
        List<object> credentials = [];
        foreach (var (username, role, staff, block, student) in new (string,string,string?,string?,string?)[] {
            ("admin","Yönetici","P01",null,null),
            ("bina-a","Bina Müdürü","P02","A",null),
            ("bina-b","Bina Müdürü","P03","B",null),
            ("ogrenci","Öğrenci",null,null,"1042"),
            ("ogrenci2","Öğrenci",null,null,"1043")
        })
        {
            var password = Convert.ToHexString(RandomNumberGenerator.GetBytes(16));
            var hash = new PasswordHasher<string>().HashPassword(username,password);
            var changed = await cn.ExecuteAsync("""
                INSERT yys.Account(StaffId,Username,PasswordHash,[Role],BlockId,StudentId,CanDecideLeave,CanDecideMove)
                VALUES ((SELECT Id FROM yys.Staff WHERE Code=@staff),@username,@hash,@role,
                    (SELECT Id FROM yys.[Block] WHERE Code=@block),
                    (SELECT Id FROM yys.Student WHERE [Number]=@student),IIF(@Role=N'Bina Müdürü',1,0),IIF(@Role=N'Bina Müdürü',1,0))
                """,new { username,hash,role,staff,block,student },tx);
            if (changed != 1) throw new InvalidOperationException("Önce gösterim personelini kurun.");
            credentials.Add(new {username,password});
        }
        await cn.ExecuteAsync("UPDATE dbo.SeedVersion SET ProvisionedAt=SYSUTCDATETIME() WHERE Id=1", transaction: tx);
        await using (var f = new FileStream(path,FileMode.CreateNew,FileAccess.Write,FileShare.None))
            await JsonSerializer.SerializeAsync(f,credentials, new JsonSerializerOptions { WriteIndented=true });
        tx.Commit();
    }
}
