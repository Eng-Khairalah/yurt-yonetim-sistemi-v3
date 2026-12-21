using Microsoft.AspNetCore.Authentication.Cookies;

public static class SessionOptions
{
    public static void Configure(CookieAuthenticationOptions o)
    {
        o.Cookie.Name = "yys.session";
        o.Cookie.HttpOnly = true;
        o.Cookie.SameSite = SameSiteMode.Strict;
        o.ExpireTimeSpan = TimeSpan.FromMinutes(40);
        o.Events.OnRedirectToLogin = c => ApiError.Respond(c.HttpContext,new ApiError(401,"session","Oturum açın veya oturumunuzu yenileyin."));
        o.Events.OnRedirectToAccessDenied = c => ApiError.Respond(c.HttpContext,new ApiError(403,"forbidden","Bu işlem için yetkiniz yok."));
    }
}
