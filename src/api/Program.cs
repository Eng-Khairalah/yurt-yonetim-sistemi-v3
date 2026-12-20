using System.Data;
using System.Security.Claims;
using System.Text.Json;
using System.Threading.RateLimiting;
using Dapper;
using Microsoft.AspNetCore.Antiforgery;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Authentication.Cookies;
using Microsoft.AspNetCore.Identity;
using Microsoft.Extensions.FileProviders;

if (args.Contains("--provision")) { await Db.SeedAccounts(); return; }
var builder = WebApplication.CreateBuilder(args);
builder.Services.Configure<RouteHandlerOptions>(o => o.ThrowOnBadRequest=true);
builder.Services.ConfigureHttpJsonOptions(o => o.SerializerOptions.DictionaryKeyPolicy=JsonNamingPolicy.CamelCase);
builder.Services.AddHttpContextAccessor();
builder.Services.AddScoped<Db>();
builder.Services.AddOpenApi();
builder.Services.AddAuthentication(CookieAuthenticationDefaults.AuthenticationScheme).AddCookie(o => {
    o.Cookie.Name = "yys.session";
    o.Cookie.HttpOnly = true;
    o.Cookie.SameSite = SameSiteMode.Strict;
    o.ExpireTimeSpan = TimeSpan.FromMinutes(40);
    o.Events.OnRedirectToLogin = c => ApiError.Respond(c.HttpContext,new ApiError(401,"session","Oturum açın veya oturumunuzu yenileyin."));
    o.Events.OnRedirectToAccessDenied = c => ApiError.Respond(c.HttpContext,new ApiError(403,"forbidden","Bu işlem için yetkiniz yok."));
});
builder.Services.AddAuthorization();
builder.Services.AddAntiforgery(o => { o.HeaderName="X-CSRF-TOKEN"; o.Cookie.Name="yys.csrf"; });
builder.Services.AddRateLimiter(o => {
    o.AddPolicy("login",c=>RateLimitPartition.GetFixedWindowLimiter(c.Connection.RemoteIpAddress?.ToString()??"local",
        _ => new FixedWindowRateLimiterOptions { PermitLimit=40,Window=TimeSpan.FromMinutes(1) }));
    o.OnRejected = async (c,_)=>await ApiError.Respond(c.HttpContext,new ApiError(429,"rate","Çok sayıda istek. Bir dakika bekleyin."));
});
var app = builder.Build();
app.Use(async (ctx,next) => {
    ctx.Response.Headers["X-Content-Type-Options"]="nosniff";
    ctx.Response.Headers["X-Frame-Options"]="DENY";
    if(ctx.Request.Path.StartsWithSegments("/api")) ctx.Response.Headers.CacheControl="no-store";
    try { await next(); }
    catch(OperationCanceledException) when(ctx.RequestAborted.IsCancellationRequested) { }
    catch(Exception e) when(!ctx.Response.HasStarted) { await ApiError.Respond(ctx,e); }
});
var web = Path.GetFullPath(Path.Combine(AppContext.BaseDirectory,"../../../../web/dist"));
if (Directory.Exists(web)) app.UseStaticFiles(new StaticFileOptions { FileProvider=new PhysicalFileProvider(web) });
app.UseRouting();
app.UseRateLimiter();
app.UseAuthentication();
app.UseAuthorization();
app.Use(async (ctx,next) => {
    if (!HttpMethods.IsGet(ctx.Request.Method) && ctx.Request.Path.StartsWithSegments("/api")
        && !await ctx.RequestServices.GetRequiredService<IAntiforgery>().IsRequestValidAsync(ctx))
        throw new ApiError(403,"csrf","Güvenlik bilgisi yenilenmeli. Sayfayı yeniden açın.");
    await next();
});
app.MapOpenApi();
app.MapGet("/api/identity",(ClaimsPrincipal u)=>new { user=u.Identity?.IsAuthenticated==true?Profile(u):null });
app.MapGet("/api/ready",async (Db db,CancellationToken ct) => {
    await using var cn=await db.OpenAsync(ct);
    await cn.ExecuteScalarAsync<int>("SELECT COUNT(*) FROM yys.Block");
    return new {ready=true};
});
app.MapGet("/api/csrf",(HttpContext ctx,IAntiforgery csrf)=>new {token=csrf.GetAndStoreTokens(ctx).RequestToken});
app.MapPost("/api/login",async (Login input,HttpContext ctx,Db db,CancellationToken ct)=>{
    if(string.IsNullOrWhiteSpace(input.Username)||input.Username.Length>50||string.IsNullOrEmpty(input.Password)||input.Password.Length>256)
        throw new ApiError(400,"invalid","Kullanıcı adı ve parolayı girin.");
    await using var cn=await db.OpenAsync(ct);
    var row=await cn.QuerySingleOrDefaultAsync<Account>("yys.usp_Account",new { input.Username },commandType:CommandType.StoredProcedure);
    if(row==null || new PasswordHasher<string>().VerifyHashedPassword(row.Username,row.PasswordHash,input.Password)==PasswordVerificationResult.Failed)
        throw new ApiError(401,"credentials","Kullanıcı adı veya parola hatalı.");
    var user=new ClaimsPrincipal(new ClaimsIdentity(new[] {
        new Claim(ClaimTypes.NameIdentifier,row.Id.ToString()),new Claim(ClaimTypes.Name,row.Name),
        new Claim(ClaimTypes.Role,row.Role),new Claim("username",row.Username)
    },CookieAuthenticationDefaults.AuthenticationScheme));
    await ctx.SignInAsync(user);
    return Profile(user);
}).RequireRateLimiting("login");
var api=app.MapGroup("/api").RequireAuthorization();
api.MapGet("/session",(ClaimsPrincipal u)=>Profile(u));
api.MapPost("/logout",async (HttpContext ctx)=>{await ctx.SignOutAsync();return Results.NoContent();});
api.MapReads();
api.MapWrites();
app.MapFallback("/api/{**path}",()=>Results.Problem(statusCode:404,title:"Adres bulunamadı.")).ExcludeFromDescription();
if (Directory.Exists(web)) app.MapFallbackToFile("index.html",new StaticFileOptions { FileProvider=new PhysicalFileProvider(web) });
app.Run();

static object Profile(ClaimsPrincipal u)=>new { id=int.Parse(u.FindFirstValue(ClaimTypes.NameIdentifier)!),
    name=u.Identity!.Name,role=u.FindFirstValue(ClaimTypes.Role),username=u.FindFirstValue("username") };
record Login(string Username,string Password);
sealed class Account {
    public int Id {get;set;}
    public string Username {get;set;}="";
    public string Name {get;set;}="";
    public string Role {get;set;}="";
    public string PasswordHash {get;set;}="";
}
