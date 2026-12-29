using System.ComponentModel.DataAnnotations;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.AspNetCore.Mvc.Rendering;
using Microsoft.EntityFrameworkCore;
using StokTakip.Data;
using StokTakip.Models;

namespace StokTakip.Pages.StokTalepleri;

[Authorize]
public class OlusturModel : PageModel
{
    private readonly AppDbContext _db;
    private readonly UserManager<Kullanici> _userManager;

    public OlusturModel(AppDbContext db, UserManager<Kullanici> userManager)
    {
        _db = db;
        _userManager = userManager;
    }

    [BindProperty]
    public StokTalepGirdi Girdi { get; set; } = new();

    public SelectList KritikUrunListesi { get; set; } = default!;
    public SelectList DepoListesi { get; set; } = default!;
    public List<KritikStokYardimcisi.KritikKayit> KritikKayitlar { get; set; } = new();
    public List<StokIstegi> Taleplerim { get; set; } = new();
    public bool DepoVar { get; set; }

    public class StokTalepGirdi
    {
        [Required(ErrorMessage = "Lütfen kritik stoktaki bir ürünü seçiniz.")]
        [Display(Name = "Kritik Stoktaki Ürün")]
        public int? UrunId { get; set; }

        [Required(ErrorMessage = "Lütfen stok talep edilen depoyu seçiniz.")]
        [Display(Name = "Talep Edilen Depo")]
        public int? DepoId { get; set; }

        [Required(ErrorMessage = "Lütfen talep edilen adedi giriniz.")]
        [Range(1, 100000, ErrorMessage = "Talep adedi 1 ile 100.000 arasında olmalıdır.")]
        [Display(Name = "Talep Edilen Adet")]
        public int? Miktar { get; set; } = 10;
    }

    public async Task OnGetAsync(int? urunId, int? depoId)
    {
        if (urunId.HasValue)
            Girdi.UrunId = urunId.Value;
        if (depoId.HasValue)
            Girdi.DepoId = depoId.Value;

        await VerileriYukleAsync();
    }

    public async Task<IActionResult> OnPostAsync()
    {
        if (!ModelState.IsValid)
        {
            await VerileriYukleAsync();
            return Page();
        }

        var urun = await _db.Urunler.FindAsync(Girdi.UrunId!.Value);
        var depo = await _db.Depolar.FindAsync(Girdi.DepoId!.Value);
        if (urun == null || depo == null)
        {
            ModelState.AddModelError(string.Empty, "Seçilen ürün veya depo bulunamadı.");
            await VerileriYukleAsync();
            return Page();
        }

        var talep = new StokIstegi
        {
            UrunId = urun.Id,
            DepoId = depo.Id,
            Miktar = Girdi.Miktar!.Value,
            Durum = "Beklemede",
            TalepTarihi = DateTime.UtcNow,
            TalepSahibiId = _userManager.GetUserId(User)
        };

        _db.StokIstekleri.Add(talep);
        await _db.SaveChangesAsync();

        TempData["Basari"] = $"\"{urun.Ad}\" ürünü için \"{depo.Ad}\" deposuna {talep.Miktar} adet stok talebiniz yöneticiye bildirildi.";
        return RedirectToPage("./Olustur");
    }

    private async Task VerileriYukleAsync()
    {
        KritikKayitlar = await KritikStokYardimcisi.KritikDepoKayitlariniGetirAsync(_db);

        var depolar = await _db.Depolar
            .AsNoTracking()
            .OrderBy(d => d.Ad)
            .ToListAsync();

        DepoVar = depolar.Count > 0;

        var benzersizUrunler = KritikKayitlar
            .GroupBy(k => k.Urun.Id)
            .Select(g => new
            {
                Id = g.Key,
                Metin = $"{g.First().Urun.Ad} ({g.First().Urun.UrunKodu}) — Kritik: {string.Join(", ", g.Select(x => $"{x.DepoAdi} ({x.MevcutMiktar}/{x.KritikSeviye})"))}"
            })
            .ToList();

        if (!Girdi.UrunId.HasValue && KritikKayitlar.Count > 0)
        {
            Girdi.UrunId = KritikKayitlar[0].Urun.Id;
            if (!Girdi.DepoId.HasValue)
                Girdi.DepoId = KritikKayitlar[0].DepoId;
        }
        else if (!Girdi.DepoId.HasValue && depolar.Count > 0)
        {
            Girdi.DepoId = depolar[0].Id;
        }

        KritikUrunListesi = new SelectList(benzersizUrunler, "Id", "Metin", Girdi.UrunId);

        DepoListesi = new SelectList(
            depolar.Select(d => new
            {
                d.Id,
                Metin = string.IsNullOrWhiteSpace(d.Konum) ? d.Ad : $"{d.Ad} ({d.Konum})"
            }),
            "Id",
            "Metin",
            Girdi.DepoId);

        var kullaniciId = _userManager.GetUserId(User);
        Taleplerim = await _db.StokIstekleri
            .AsNoTracking()
            .Include(t => t.Urun)
            .Include(t => t.Depo)
            .Where(t => t.TalepSahibiId == kullaniciId)
            .OrderByDescending(t => t.TalepTarihi)
            .Take(10)
            .ToListAsync();
    }
}
