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
builder.Services.AddAuthentication(CookieAuthenticationDefaults.AuthenticationScheme).AddCookie(SessionOptions.Configure);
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
app.Use(async (ctx,next) => {
    if (ctx.User.Identity?.IsAuthenticated == true && ctx.Request.Path.StartsWithSegments("/api"))
    {
        var current = await SessionIdentity.Resolve(ctx);
        if (current is null)
        {
            await ctx.SignOutAsync();
            ctx.User = new ClaimsPrincipal(new ClaimsIdentity());
        }
        else ctx.User = current.Principal();
    }
    await next();
});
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
    var user=row.Principal();
    await ctx.SignInAsync(user);
    return Profile(user);
}).RequireRateLimiting("login");
var api=app.MapGroup("/api").RequireAuthorization();
api.MapPost("/account/password", OwnPassword.Change).RequireRateLimiting("login");
api.MapGet("/session",(ClaimsPrincipal u)=>Profile(u));
api.MapPost("/logout",async (HttpContext ctx)=>{await ctx.SignOutAsync();return Results.NoContent();});
var administration = api.MapGroup("").RequireAuthorization(p=>p.RequireRole("Yönetici"));
api.MapPortals();
api.MapPortalLeaves();
api.MapNotifications();
api.MapAdmissions();
api.MapMoves();
api.MapTickets();
api.MapInternet();
api.MapPrograms();
api.MapDepartures();
administration.MapAccounts();
api.MapBlockRights(administration);
administration.MapGet("/residence-policy", ResidencePolicy.Read);
administration.MapPost("/residence-policy", ResidencePolicy.Save);
administration.MapGet("/review-queue", ReviewQueue.Read);
administration.MapReads();
administration.MapWrites();
app.MapFallback("/api/{**path}",()=>Results.Problem(statusCode:404,title:"Adres bulunamadı.")).ExcludeFromDescription();
if (Directory.Exists(web)) app.MapFallbackToFile("index.html",new StaticFileOptions { FileProvider=new PhysicalFileProvider(web) });
app.Run();

static object Profile(ClaimsPrincipal u)=> SessionIdentity.Profile(u);
record Login(string Username,string Password);
sealed class Account : SessionIdentity {
    public string PasswordHash {get;set;}="";
}
