using Microsoft.Data.SqlClient;
public sealed class ApiError(int status,string code,string message) : Exception(message)
{
    public int Status { get; } = status;
    public string Code { get; } = code;
    public static ApiError ReportDay() =>
        new(400, "report_day", "İstanbul saatine göre bugün veya daha eski bir gün seçin.");
    public static ApiError FromSql(int number) => number switch {
        51040 => new(409,"assignment_range","Vardiya, personelin görevlendirme tarihleri içinde olmalıdır."),
        51041 => new(409,"assigned","Önce görevlendirmeye bağlı vardiyaları iptal edin."),
        51042 => new(403,"staff_scope","Bu personel için işlem yapma yetkiniz bulunmamaktadır."),
        51043 => new(409,"shift_overlap","Personelin bu saatlerde başka bir vardiyası bulunmaktadır."),
        51044 => new(400,"future","Vardiya ileri bir tarihte başlamalıdır."),
        51001 => new(404,"not_found","Kayıt bulunamadı."),
        51002 or 2601 or 2627 => new(409,"conflict","Bu kayıt zaten var veya işlemle çakışıyor."),
        51003 => new(409,"stale","Kayıt değişti. Güncel bilgileri kontrol edin."),
        51005 => new(409,"bed_taken","Bu yatak az önce doldu. Lütfen başka bir yatak seçin."),
        51006 => new(409,"debt","Açık borcu onaylamadan ayrılış yapılamaz."),
        51007 => new(409,"overlap","Seçtiğiniz tarih aralığı başka bir kayıtla çakışıyor."),
        51008 => new(400,"amount","Tutar pozitif olmalı ve kalan borcu aşmamalı."),
        51009 => new(409,"transition","Kaydın durumu bu işleme uygun değil."),
        51012 => new(409,"request_key","Ödeme isteği farklı bilgilerle yinelendi."),
        51013 => new(409,"direction","Geçiş yönünü ve son hareketi kontrol edin."),
        51016 => new(409,"payment_intent","Ödeme isteğinin durumu değişti. Sonucu kontrol edin."),
        51015 or 51017 => new(403,"forbidden","Bu işlem için yetkiniz yok."),
        51014 or 1205 => new(409,"busy","Kayıt kullanımda. Tekrar deneyin."),
        51035 => new(409,"active","Önce açık konaklama, kabul veya bekleyen program başvurusunu sonuçlandırın."),
        51036 => new(409,"history","Konaklama, hesap, bildirim veya başvuru geçmişi olan kayıt silinemez. Arşivleyebilirsiniz."),
        51037 => new(409,"archived","Arşivdeki öğrenci için bu işlem yapılamaz."),
        51030 => new(409,"placements","Aktif veya geçmiş yerleşimi bulunan oda silinemez. Boşaldığında odayı kullanıma kapatabilirsiniz."),
        51031 => new(409,"beds","Kaldırılmış yataklar dahil yatak kaydı bulunan oda silinemez. Odayı düzenleyerek kullanıma kapatabilirsiniz."),
        51032 => new(409,"rooms","Binada oda kayıtları var. Geçmişi korumak için boş odaları kullanıma kapatabilirsiniz."),
        51033 => new(409,"staff","Hesap veya personel atama geçmişi olan bina silinemez."),
        51034 => new(409,"history","Başvuru, bildirim, program veya destek kaydı bulunan bina silinemez."),
        51026 => ReportDay(),
        51027 => new(400,"leave_limit","İzin süresi yurdun belirlediği azami süreyi aşamaz."),
        51029 => new(400,"rejection","Ret gerekçesi yazın."),
        51028 => new(409,"overlap","Seçtiğiniz tarihler başka bir izin talebiyle çakışıyor."),
        51004 or 515 or 547 or 8115 or 2628 or 241 => new(400,"invalid","Değerleri, tarih aralığını ve ilişkili kayıtları kontrol edin."),
        _ => new(503,"database","Veritabanına şu anda erişilemiyor.")
    };

    public static async Task Respond(HttpContext ctx,Exception ex)
    {
        var e = ex switch {
            ApiError known => known,
            SqlException { Number: 51043 } conflict when System.Text.RegularExpressions.Regex.IsMatch(conflict.Message,
                @"^\d{2}\.\d{2}\.\d{4} \d{2}:\d{2} – \d{2}\.\d{2}\.\d{4} \d{2}:\d{2}\z") =>
                new ApiError(409,"shift_overlap",FromSql(51043).Message+" "+conflict.Message),
            SqlException sql => FromSql(sql.Number),
            BadHttpRequestException or FormatException or ArgumentException => new ApiError(400,"invalid","Alanları kontrol edin."),
            _ => new ApiError(500,"internal","İşlem tamamlanamadı.")
        };
        ctx.RequestServices.GetRequiredService<ILogger<ApiError>>().LogWarning(
            "İstek {Trace} durum {Status} tür {Type} SQL {Number}",ctx.TraceIdentifier,e.Status,ex.GetType().Name,(ex as SqlException)?.Number);
        await Results.Problem(title:e.Message,statusCode:e.Status,extensions:new Dictionary<string,object?>
        {["code"]=e.Code,["traceId"]=ctx.TraceIdentifier}).ExecuteAsync(ctx);
    }
}
