using System.ComponentModel.DataAnnotations;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.EntityFrameworkCore;
using StokTakip.Data;
using StokTakip.Models;

namespace StokTakip.Pages.Hesap;

public class KayitModel : PageModel
{
    private readonly AppDbContext _db;

    public KayitModel(AppDbContext db)
    {
        _db = db;
    }

    [BindProperty]
    public KayitTalepGirdi Girdi { get; set; } = new();

    public bool TalepGonderildi { get; set; }

    public class KayitTalepGirdi
    {
        [Required(ErrorMessage = "Ad soyad zorunludur.")]
        [StringLength(100, MinimumLength = 2, ErrorMessage = "Ad soyad {2}-{1} karakter arasında olmalıdır.")]
        [Display(Name = "Ad Soyad")]
        public string AdSoyad { get; set; } = string.Empty;

        [Required(ErrorMessage = "İletişim numarası zorunludur.")]
        [StringLength(30, MinimumLength = 7, ErrorMessage = "Geçerli bir iletişim numarası girin.")]
        [RegularExpression(@"^[0-9+\-\s()]{7,30}$", ErrorMessage = "Geçerli bir iletişim numarası girin.")]
        [Display(Name = "İletişim Numarası")]
        public string IletisimNumarasi { get; set; } = string.Empty;

        [Required(ErrorMessage = "E-posta adresi zorunludur.")]
        [EmailAddress(ErrorMessage = "Geçerli bir e-posta adresi girin.")]
        [StringLength(150)]
        [Display(Name = "E-posta Adresi")]
        public string Eposta { get; set; } = string.Empty;
    }

    public void OnGet()
    {
        TalepGonderildi = TempData["TalepGonderildi"] as bool? ?? false;
    }

    public async Task<IActionResult> OnPostAsync()
    {
        if (!ModelState.IsValid)
            return Page();

        var eposta = Girdi.Eposta.Trim();
        var adSoyad = Girdi.AdSoyad.Trim();
        var telefon = Girdi.IletisimNumarasi.Trim();

        var bekleyenVarMi = await _db.KayitTalepleri
            .AsNoTracking()
            .AnyAsync(t => t.Durum == "Beklemede" && t.Eposta.ToLower() == eposta.ToLower());

        if (bekleyenVarMi)
        {
            ModelState.AddModelError("Girdi.Eposta", "Bu e-posta adresiyle bekleyen bir kayıt talebi zaten bulunuyor.");
            return Page();
        }

        var talep = new KayitTalebi
        {
            AdSoyad = adSoyad,
            IletisimNumarasi = telefon,
            Eposta = eposta,
            Durum = "Beklemede",
            TalepTarihi = DateTime.UtcNow
        };

        _db.KayitTalepleri.Add(talep);
        await _db.SaveChangesAsync();

        TempData["TalepGonderildi"] = true;
        return RedirectToPage();
    }
}
