using System.ComponentModel.DataAnnotations;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.EntityFrameworkCore;
using StokTakip.Data;
using StokTakip.Models;

namespace StokTakip.Pages;

public class IndexModel : PageModel
{
    private readonly AppDbContext _db;
    private readonly SignInManager<Kullanici> _signInManager;
    private readonly UserManager<Kullanici> _userManager;

    public IndexModel(AppDbContext db, SignInManager<Kullanici> signInManager, UserManager<Kullanici> userManager)
    {
        _db = db;
        _signInManager = signInManager;
        _userManager = userManager;
    }

    [BindProperty]
    public GirisGirdi Girdi { get; set; } = new();

    public string? ReturnUrl { get; set; }

    // Çalışan ana sayfası üst bilgilendirme istatistikleri
    public int KategoriSayisi { get; set; }
    public int UrunCesidiSayisi { get; set; }
    public long ToplamUrunStogu { get; set; }
    public int KritikStokUrunSayisi { get; set; }

    public class GirisGirdi
    {
        [Required(ErrorMessage = "E-posta zorunludur.")]
        [EmailAddress(ErrorMessage = "Geçerli bir e-posta girin.")]
        [Display(Name = "E-posta")]
        public string Email { get; set; } = string.Empty;

        [Required(ErrorMessage = "Şifre zorunludur.")]
        [DataType(DataType.Password)]
        [Display(Name = "Şifre")]
        public string Sifre { get; set; } = string.Empty;

        [Display(Name = "Beni hatırla")]
        public bool BeniHatirla { get; set; }
    }

    public async Task<IActionResult> OnGetAsync(string? returnUrl = null)
    {
        ReturnUrl = returnUrl;

        // Oturum açık değilse veritabanından hiçbir bilgi çekilmez, tam ekran giriş formu gösterilir.
        if (User.Identity?.IsAuthenticated != true)
            return Page();

        // Yönetici için ana sayfa doğrudan Yönetim Paneli'dir.
        if (User.IsInRole("Yonetici"))
            return RedirectToPage("/Yonetim/Index");

        // Çalışan için üst özet istatistiklerini yükle (kritik stok depo bazlı hesaplanır).
        KategoriSayisi = await _db.Kategoriler.CountAsync();
        UrunCesidiSayisi = await _db.Urunler.CountAsync();
        ToplamUrunStogu = await _db.Urunler.SumAsync(u => (long?)u.MevcutMiktar) ?? 0;
        var kritikKayitlar = await KritikStokYardimcisi.KritikDepoKayitlariniGetirAsync(_db);
        KritikStokUrunSayisi = kritikKayitlar.Select(k => k.Urun.Id).Distinct().Count();

        return Page();
    }

    public async Task<IActionResult> OnPostAsync(string? returnUrl = null)
    {
        ReturnUrl = returnUrl;

        if (!ModelState.IsValid)
            return Page();

        var sonuc = await _signInManager.PasswordSignInAsync(
            Girdi.Email.Trim(),
            Girdi.Sifre,
            Girdi.BeniHatirla,
            lockoutOnFailure: false);

        if (sonuc.Succeeded)
        {
            if (!string.IsNullOrEmpty(returnUrl) && Url.IsLocalUrl(returnUrl))
                return LocalRedirect(returnUrl);

            var kullanici = await _userManager.FindByEmailAsync(Girdi.Email.Trim());
            if (kullanici != null && await _userManager.IsInRoleAsync(kullanici, "Yonetici"))
                return RedirectToPage("/Yonetim/Index");

            return RedirectToPage("/Index");
        }

        ModelState.AddModelError(string.Empty, "E-posta veya şifre hatalı.");
        return Page();
    }
}
