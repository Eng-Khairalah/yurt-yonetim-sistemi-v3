using System.Net;
using System.Net.Http.Json;
using System.Security.Claims;
using System.Text.Json;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Authentication.Cookies;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.DataProtection;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Http;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;
using Xunit;
using Xunit.Abstractions;

public sealed class SessionTests(ITestOutputHelper output)
{
    sealed class TestSaati : TimeProvider
    {
        DateTimeOffset now = new(2026, 10, 1, 9, 0, 0, TimeSpan.Zero);
        public override DateTimeOffset GetUtcNow() => now;
        public void Ilerle(TimeSpan duration) => now += duration;
    }

    [Fact]
    public async Task Api01_KirkDakikaBosKalanOturumSonaErer_EtkinOturumYenilenir()
    {
        var clock = new TestSaati();
        var builder = WebApplication.CreateBuilder();
        builder.WebHost.UseUrls("http://127.0.0.1:0");
        builder.Logging.ClearProviders();
        builder.Services.AddDataProtection().UseEphemeralDataProtectionProvider();
        const string scheme = CookieAuthenticationDefaults.AuthenticationScheme;
        builder.Services.AddAuthentication(scheme).AddCookie(SessionOptions.Configure);
        builder.Services.PostConfigure<CookieAuthenticationOptions>(scheme, o => o.TimeProvider = clock);
        builder.Services.AddAuthorization();
        await using var app = builder.Build();
        app.UseAuthentication();
        app.UseAuthorization();
        app.MapPost("/oturum", (HttpContext ctx) =>
            ctx.SignInAsync(new ClaimsPrincipal(new ClaimsIdentity(scheme))));
        app.MapGet("/api/session", () => Results.Ok()).RequireAuthorization();
        await app.StartAsync();

        // İki ayrı istemci aynı anda giriş yapar. Birinin çerezi kullanım sırasında yenilenir.
        var url = new Uri(app.Urls.Single());
        var idleCookies = new CookieContainer();
        HttpClient Client(CookieContainer cookies) => new(new HttpClientHandler
        {
            CookieContainer = cookies, AllowAutoRedirect = false, UseProxy = false
        }) { BaseAddress = url };
        using var idle = Client(idleCookies);
        using var active = Client(new CookieContainer());
        foreach (var client in new[] { idle, active })
        {
            using var login = await client.PostAsync("/oturum", null);
            login.EnsureSuccessStatusCode();
            using var first = await client.GetAsync("/api/session");
            Assert.Equal(HttpStatusCode.OK, first.StatusCode);
        }
        clock.Ilerle(TimeSpan.FromMinutes(40) - TimeSpan.FromSeconds(1));
        using var renewal = await active.GetAsync("/api/session");
        Assert.Equal(HttpStatusCode.OK, renewal.StatusCode);
        clock.Ilerle(TimeSpan.FromSeconds(2));
        Assert.NotNull(idleCookies.GetCookies(url)["yys.session"]);
        using var expired = await idle.GetAsync("/api/session");
        Assert.Equal(HttpStatusCode.Unauthorized, expired.StatusCode);
        var error = await expired.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal("session", error.GetProperty("code").GetString());
        Assert.False(string.IsNullOrWhiteSpace(error.GetProperty("title").GetString()));
        using var valid = await active.GetAsync("/api/session");
        Assert.Equal(HttpStatusCode.OK, valid.StatusCode);
        output.WriteLine("API01 Kestrel ve denetimli saat. 39:59 etkin 200, 40:01 boşta 401 (session), yenilenmiş 200.");
    }
}
