using System.Text;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.EntityFrameworkCore;
using StokTakip.Data;
using StokTakip.Models;

namespace StokTakip.Pages.Yonetim;

[Authorize(Roles = "Yonetici")]
public class TaleplerModel : PageModel
{
    private readonly AppDbContext _db;
    private readonly UserManager<Kullanici> _userManager;

    public TaleplerModel(AppDbContext db, UserManager<Kullanici> userManager)
    {
        _db = db;
        _userManager = userManager;
    }

    public string AktifSekme { get; set; } = "stok";
    public string? DurumFiltre { get; set; }

    // Stok Talepleri
    public List<StokIstegi> StokTalepleri { get; set; } = new();
    public int BekleyenStokSayisi { get; set; }
    public int OnaylananStokSayisi { get; set; }
    public int ReddedilenStokSayisi { get; set; }

    // Yeni Kayıt Talepleri
    public List<KayitTalebi> KayitTalepleri { get; set; } = new();
    public int BekleyenKayitSayisi { get; set; }
    public int OnaylananKayitSayisi { get; set; }
    public int ReddedilenKayitSayisi { get; set; }
    public KayitTalebi? SonOnaylananKayit { get; set; }

    public async Task OnGetAsync(string? sekme, string? durum)
    {
        DurumFiltre = (durum == "Beklemede" || durum == "Onaylandi" || durum == "Reddedildi") ? durum : null;

        var tumStokTalepleri = await _db.StokIstekleri
            .AsNoTracking()
            .Include(t => t.Urun)
                .ThenInclude(u => u!.Kategori)
            .Include(t => t.Depo)
            .Include(t => t.TalepSahibi)
            .OrderBy(t => t.Durum == "Beklemede" ? 0 : (t.Durum == "Onaylandi" ? 1 : 2))
            .ThenByDescending(t => t.TalepTarihi)
            .ToListAsync();

        var tumKayitTalepleri = await _db.KayitTalepleri
            .AsNoTracking()
            .OrderBy(t => t.Durum == "Beklemede" ? 0 : (t.Durum == "Onaylandi" ? 1 : 2))
            .ThenByDescending(t => t.TalepTarihi)
            .ToListAsync();

        BekleyenStokSayisi = tumStokTalepleri.Count(t => t.Durum == "Beklemede");
        OnaylananStokSayisi = tumStokTalepleri.Count(t => t.Durum == "Onaylandi");
        ReddedilenStokSayisi = tumStokTalepleri.Count(t => t.Durum == "Reddedildi");

        BekleyenKayitSayisi = tumKayitTalepleri.Count(t => t.Durum == "Beklemede");
        OnaylananKayitSayisi = tumKayitTalepleri.Count(t => t.Durum == "Onaylandi");
        ReddedilenKayitSayisi = tumKayitTalepleri.Count(t => t.Durum == "Reddedildi");

        if (string.Equals(sekme, "kayit", StringComparison.OrdinalIgnoreCase))
            AktifSekme = "kayit";
        else if (string.Equals(sekme, "stok", StringComparison.OrdinalIgnoreCase))
            AktifSekme = "stok";
        else
            AktifSekme = (BekleyenStokSayisi == 0 && BekleyenKayitSayisi > 0) ? "kayit" : "stok";

        StokTalepleri = string.IsNullOrEmpty(DurumFiltre)
            ? tumStokTalepleri
            : tumStokTalepleri.Where(t => t.Durum == DurumFiltre).ToList();

        KayitTalepleri = string.IsNullOrEmpty(DurumFiltre)
            ? tumKayitTalepleri
            : tumKayitTalepleri.Where(t => t.Durum == DurumFiltre).ToList();

        if (TempData["SonOnaylananKayitId"] is int sonKayitId)
        {
            SonOnaylananKayit = tumKayitTalepleri.FirstOrDefault(t => t.Id == sonKayitId);
            AktifSekme = "kayit";
        }
    }

    public async Task<IActionResult> OnPostStokOnaylaAsync(int id)
    {
        var talep = await _db.StokIstekleri
            .Include(t => t.Urun)
            .Include(t => t.Depo)
            .FirstOrDefaultAsync(t => t.Id == id);

        if (talep == null)
        {
            TempData["Hata"] = "Stok talebi bulunamadı.";
            return RedirectToPage(new { sekme = "stok" });
        }

        if (talep.Durum != "Beklemede")
        {
            TempData["Uyari"] = "Bu stok talebi için daha önce işlem yapılmış.";
            return RedirectToPage(new { sekme = "stok" });
        }

        if (talep.Urun == null || talep.Depo == null)
        {
            TempData["Hata"] = "Talebe ait ürün veya depo kaydı bulunamadı.";
            return RedirectToPage(new { sekme = "stok" });
        }

        talep.Durum = "Onaylandi";
        talep.Urun.MevcutMiktar += talep.Miktar;

        _db.StokHareketleri.Add(new StokHareketi
        {
            UrunId = talep.UrunId,
            DepoId = talep.DepoId,
            HareketTuru = "Giris",
            Miktar = talep.Miktar,
            Tarih = DateTime.UtcNow,
            KullaniciId = _userManager.GetUserId(User),
            HareketKategorisi = "DisTicaret",
            Aciklama = "Stok talebi onayı"
        });

        await _db.SaveChangesAsync();

        TempData["Basari"] = $"Stok talebi onaylandı: \"{talep.Urun.Ad}\" ürünü için \"{talep.Depo.Ad}\" deposuna +{talep.Miktar} adet stok eklendi.";
        return RedirectToPage(new { sekme = "stok" });
    }

    public async Task<IActionResult> OnPostStokReddetAsync(int id)
    {
        var talep = await _db.StokIstekleri
            .Include(t => t.Urun)
            .FirstOrDefaultAsync(t => t.Id == id);

        if (talep == null)
        {
            TempData["Hata"] = "Stok talebi bulunamadı.";
            return RedirectToPage(new { sekme = "stok" });
        }

        if (talep.Durum != "Beklemede")
        {
            TempData["Uyari"] = "Bu stok talebi için daha önce işlem yapılmış.";
            return RedirectToPage(new { sekme = "stok" });
        }

        talep.Durum = "Reddedildi";
        await _db.SaveChangesAsync();

        TempData["Uyari"] = $"\"{talep.Urun?.Ad ?? "Ürün"}\" için stok talebi reddedildi.";
        return RedirectToPage(new { sekme = "stok" });
    }

    public async Task<IActionResult> OnPostKayitOnaylaAsync(int id)
    {
        var talep = await _db.KayitTalepleri.FindAsync(id);
        if (talep == null)
        {
            TempData["Hata"] = "Kayıt talebi bulunamadı.";
            return RedirectToPage(new { sekme = "kayit" });
        }

        if (talep.Durum != "Beklemede")
        {
            TempData["Uyari"] = "Bu kayıt talebi için daha önce işlem yapılmış.";
            return RedirectToPage(new { sekme = "kayit" });
        }

        var temelOnEk = KullaniciAdiOnEkiUret(talep.AdSoyad);
        var kullaniciOnEki = temelOnEk;
        var kullaniciAdi = $"{kullaniciOnEki}@stoktakip.com";
        int sayac = 2;

        while (await _userManager.FindByEmailAsync(kullaniciAdi) != null ||
               await _userManager.FindByNameAsync(kullaniciAdi) != null)
        {
            kullaniciOnEki = $"{temelOnEk}{sayac}";
            kullaniciAdi = $"{kullaniciOnEki}@stoktakip.com";
            sayac++;
        }

        var varsayilanSifre = $"{kullaniciOnEki}123";
        if (varsayilanSifre.Length < 6)
            varsayilanSifre = varsayilanSifre.PadRight(6, '0');

        var yeniKullanici = new Kullanici
        {
            UserName = kullaniciAdi,
            Email = kullaniciAdi,
            AdSoyad = talep.AdSoyad,
            PhoneNumber = talep.IletisimNumarasi,
            EmailConfirmed = true
        };

        var sonuc = await _userManager.CreateAsync(yeniKullanici, varsayilanSifre);
        if (!sonuc.Succeeded)
        {
            TempData["Hata"] = "Hesap oluşturulamadı: " + string.Join(" ", sonuc.Errors.Select(e => e.Description));
            return RedirectToPage(new { sekme = "kayit" });
        }

        await _userManager.AddToRoleAsync(yeniKullanici, "Calisan");

        talep.Durum = "Onaylandi";
        talep.OlusturulanKullaniciAdi = kullaniciAdi;
        talep.OlusturulanVarsayilanSifre = varsayilanSifre;
        talep.IslemTarihi = DateTime.UtcNow;
        await _db.SaveChangesAsync();

        TempData["Basari"] = $"\"{talep.AdSoyad}\" için hesap otomatik olarak oluşturuldu ({kullaniciAdi}).";
        TempData["SonOnaylananKayitId"] = talep.Id;
        return RedirectToPage(new { sekme = "kayit" });
    }

    public async Task<IActionResult> OnPostKayitReddetAsync(int id)
    {
        var talep = await _db.KayitTalepleri.FindAsync(id);
        if (talep == null)
        {
            TempData["Hata"] = "Kayıt talebi bulunamadı.";
            return RedirectToPage(new { sekme = "kayit" });
        }

        if (talep.Durum != "Beklemede")
        {
            TempData["Uyari"] = "Bu kayıt talebi için daha önce işlem yapılmış.";
            return RedirectToPage(new { sekme = "kayit" });
        }

        talep.Durum = "Reddedildi";
        talep.IslemTarihi = DateTime.UtcNow;
        await _db.SaveChangesAsync();

        TempData["Uyari"] = $"\"{talep.AdSoyad}\" kullanıcısının kayıt talebi reddedildi.";
        return RedirectToPage(new { sekme = "kayit" });
    }

    public string GmailLinkOlustur(KayitTalebi talep)
    {
        var konu = "Stok Takip Uygulaması - Hesap Giriş Bilgileriniz";
        var govde =
            $"Merhaba {talep.AdSoyad},\n\n" +
            $"Stok Takip Uygulaması için göndermiş olduğunuz kayıt talebi onaylanmıştır. Aşağıdaki bilgilerle sisteme giriş yapabilirsiniz:\n\n" +
            $"Kullanıcı Adı: {talep.OlusturulanKullaniciAdi}\n" +
            $"Şifre: {talep.OlusturulanVarsayilanSifre}\n\n" +
            $"ÖNEMLİ UYARI: İlk şifrenizi mutlaka değiştirin, varsayılan kolay şifre oluşturulmuştur.\n\n" +
            $"İyi çalışmalar dileriz.";

        return $"https://mail.google.com/mail/?view=cm&fs=1&to={Uri.EscapeDataString(talep.Eposta)}&su={Uri.EscapeDataString(konu)}&body={Uri.EscapeDataString(govde)}";
    }

    private static string KullaniciAdiOnEkiUret(string adSoyad)
    {
        var sb = new StringBuilder();
        foreach (var ch in adSoyad.Trim())
        {
            var donusturulmus = ch switch
            {
                'Ç' or 'ç' => 'c',
                'Ğ' or 'ğ' => 'g',
                'İ' or 'I' or 'ı' => 'i',
                'Ö' or 'ö' => 'o',
                'Ş' or 'ş' => 's',
                'Ü' or 'ü' => 'u',
                _ => char.ToLowerInvariant(ch)
            };

            if ((donusturulmus >= 'a' && donusturulmus <= 'z') ||
                (donusturulmus >= '0' && donusturulmus <= '9'))
            {
                sb.Append(donusturulmus);
            }
        }

        var sonuc = sb.ToString();
        if (string.IsNullOrEmpty(sonuc) || !sonuc.Any(c => c >= 'a' && c <= 'z'))
            return "kullanici";

        return sonuc;
    }
}
