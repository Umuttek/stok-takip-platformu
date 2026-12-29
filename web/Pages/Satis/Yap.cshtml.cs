using System.ComponentModel.DataAnnotations;
using System.Text.Json;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.AspNetCore.Mvc.Rendering;
using Microsoft.EntityFrameworkCore;
using StokTakip.Data;
using StokTakip.Models;

namespace StokTakip.Pages.Satis;

[Authorize]
public class YapModel : PageModel
{
    private readonly AppDbContext _db;
    private readonly UserManager<Kullanici> _userManager;

    public YapModel(AppDbContext db, UserManager<Kullanici> userManager)
    {
        _db = db;
        _userManager = userManager;
    }

    [BindProperty]
    public SatisGirdi Girdi { get; set; } = new();

    public SelectList UrunListesi { get; set; } = default!;
    public SelectList DepoListesi { get; set; } = default!;
    public bool UrunVar { get; set; }
    public bool DepoVar { get; set; }
    public string UrunStokJson { get; set; } = "[]";
    public int? KritikBildirUrunId { get; set; }
    public int? KritikBildirDepoId { get; set; }
    public string? KritikBildirUrunAdi { get; set; }

    public class SatisGirdi
    {
        [Required(ErrorMessage = "Lütfen satılan ürünü seçiniz.")]
        [Display(Name = "Ürün")]
        public int? UrunId { get; set; }

        [Required(ErrorMessage = "Lütfen satışın yapıldığı depoyu seçiniz.")]
        [Display(Name = "Depo")]
        public int? DepoId { get; set; }

        [Required(ErrorMessage = "Lütfen satış adedini giriniz.")]
        [Range(1, 100000, ErrorMessage = "Satış adedi 1 ile 100.000 arasında olmalıdır.")]
        [Display(Name = "Satış Adedi")]
        public int? Miktar { get; set; } = 1;
    }

    public async Task OnGetAsync(int? urunId, int? depoId)
    {
        if (urunId.HasValue)
            Girdi.UrunId = urunId.Value;
        if (depoId.HasValue)
            Girdi.DepoId = depoId.Value;

        if (TempData["KritikBildirUrunId"] is int kUrunId)
        {
            KritikBildirUrunId = kUrunId;
            KritikBildirDepoId = TempData["KritikBildirDepoId"] as int?;
            KritikBildirUrunAdi = TempData["KritikBildirUrunAdi"] as string;
        }

        await ListeleriDoldurAsync();
    }

    public async Task<IActionResult> OnPostAsync()
    {
        if (!ModelState.IsValid)
        {
            await ListeleriDoldurAsync();
            return Page();
        }

        var urun = await _db.Urunler.FindAsync(Girdi.UrunId!.Value);
        var depo = await _db.Depolar.FindAsync(Girdi.DepoId!.Value);
        if (urun == null || depo == null)
        {
            ModelState.AddModelError(string.Empty, "Seçilen ürün veya depo bulunamadı.");
            await ListeleriDoldurAsync();
            return Page();
        }

        int miktar = Girdi.Miktar!.Value;

        var depoHareketleri = await _db.StokHareketleri
            .AsNoTracking()
            .Where(h => h.UrunId == urun.Id && h.DepoId == depo.Id)
            .ToListAsync();

        int depodakiMiktar = Math.Max(0, depoHareketleri.Sum(h => h.HareketTuru == "Cikis" ? -h.Miktar : h.Miktar));

        if (depodakiMiktar < miktar)
        {
            ModelState.AddModelError("Girdi.Miktar",
                $"\"{depo.Ad}\" deposunda yeterli \"{urun.Ad}\" stoğu yok. Bu depodaki mevcut miktar: {depodakiMiktar} adet.");
            await ListeleriDoldurAsync();
            return Page();
        }

        urun.MevcutMiktar = Math.Max(0, urun.MevcutMiktar - miktar);

        var hareket = new StokHareketi
        {
            UrunId = urun.Id,
            DepoId = depo.Id,
            HareketTuru = "Cikis",
            Miktar = miktar,
            Tarih = DateTime.UtcNow,
            KullaniciId = _userManager.GetUserId(User),
            HareketKategorisi = "Satis",
            Aciklama = "Satış işlemi"
        };

        _db.StokHareketleri.Add(hareket);
        await _db.SaveChangesAsync();

        TempData["Basari"] = $"\"{urun.Ad}\" ürününden \"{depo.Ad}\" deposundan {miktar} adet satış kaydedildi ve stoktan düşüldü. Bu depoda kalan stok: {depodakiMiktar - miktar}.";

        var depoKritikEsigi = await KritikStokYardimcisi.DepoKritikEsigiGetirAsync(_db, urun, depo.Id);
        var kalanDepoMiktar = Math.Max(0, depodakiMiktar - miktar);
        if (depoKritikEsigi > 0 && kalanDepoMiktar <= depoKritikEsigi)
        {
            TempData["KritikBildirUrunId"] = urun.Id;
            TempData["KritikBildirDepoId"] = depo.Id;
            TempData["KritikBildirUrunAdi"] = $"{urun.Ad} ({depo.Ad} deposu: {kalanDepoMiktar}/{depoKritikEsigi})";
        }

        return RedirectToPage("./Yap", new { urunId = urun.Id, depoId = depo.Id });
    }

    private async Task ListeleriDoldurAsync()
    {
        var urunler = await _db.Urunler
            .AsNoTracking()
            .Include(u => u.Kategori)
            .OrderBy(u => u.Ad)
            .ToListAsync();

        var depolar = await _db.Depolar
            .AsNoTracking()
            .OrderBy(d => d.Ad)
            .ToListAsync();

        UrunVar = urunler.Count > 0;
        DepoVar = depolar.Count > 0;

        if (!Girdi.UrunId.HasValue && urunler.Count > 0)
            Girdi.UrunId = urunler[0].Id;

        if (!Girdi.DepoId.HasValue && depolar.Count > 0)
            Girdi.DepoId = depolar[0].Id;

        UrunListesi = new SelectList(
            urunler.Select(u => new { u.Id, Metin = $"{u.Ad} ({u.UrunKodu})" }),
            "Id",
            "Metin",
            Girdi.UrunId);

        DepoListesi = new SelectList(
            depolar.Select(d => new
            {
                d.Id,
                Metin = string.IsNullOrWhiteSpace(d.Konum) ? d.Ad : $"{d.Ad} ({d.Konum})"
            }),
            "Id",
            "Metin",
            Girdi.DepoId);

        var tumDurumlar = await KritikStokYardimcisi.TumUrunDepoDurumlariniGetirAsync(_db, urunler);

        var urunDtoListesi = urunler.Select(u =>
        {
            var durumlar = tumDurumlar.TryGetValue(u.Id, out var dl)
                ? dl
                : new List<KritikStokYardimcisi.DepoStokDurumu>();

            return new
            {
                id = u.Id,
                kod = u.UrunKodu,
                ad = u.Ad,
                kategori = u.Kategori?.Ad ?? "-",
                mevcutMiktar = u.MevcutMiktar,
                kritikSeviye = u.KritikStokSeviyesi,
                depoStoklari = durumlar.ToDictionary(x => x.DepoId.ToString(), x => x.MevcutMiktar),
                depoKritikleri = durumlar.ToDictionary(x => x.DepoId.ToString(), x => x.KritikSeviye)
            };
        });

        UrunStokJson = JsonSerializer.Serialize(urunDtoListesi);
    }
}
