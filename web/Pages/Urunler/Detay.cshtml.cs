using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.EntityFrameworkCore;
using StokTakip.Data;
using StokTakip.Models;

namespace StokTakip.Pages.Urunler;

[Authorize]
public class DetayModel : PageModel
{
    private readonly AppDbContext _db;
    private readonly IWebHostEnvironment _env;

    public DetayModel(AppDbContext db, IWebHostEnvironment env)
    {
        _db = db;
        _env = env;
    }

    public Urun Urun { get; set; } = default!;
    public string? FotografBase64 { get; set; }
    public List<KritikStokYardimcisi.DepoStokDurumu> DepoStoklari { get; set; } = new();
    public List<KritikStokYardimcisi.DepoStokDurumu> KritikDepolar { get; set; } = new();
    public List<StokHareketi> SonHareketler { get; set; } = new();
    public int? VarsayilanDepoId { get; set; }

    public async Task<IActionResult> OnGetAsync(int id)
    {
        var urun = await _db.Urunler
            .AsNoTracking()
            .Include(u => u.Kategori)
            .FirstOrDefaultAsync(u => u.Id == id);

        if (urun == null)
            return NotFound();

        Urun = urun;
        FotografBase64 = UrunFormYardimcisi.FotografOku(_env, id);

        DepoStoklari = await KritikStokYardimcisi.UrunDepoDurumlariniGetirAsync(_db, urun);
        KritikDepolar = DepoStoklari.Where(d => d.KritikMi).ToList();
        VarsayilanDepoId = KritikDepolar.FirstOrDefault()?.DepoId ?? DepoStoklari.FirstOrDefault()?.DepoId;

        SonHareketler = await _db.StokHareketleri
            .AsNoTracking()
            .Include(h => h.Depo)
            .Include(h => h.Kullanici)
            .Where(h => h.UrunId == id)
            .OrderByDescending(h => h.Tarih)
            .ThenByDescending(h => h.Id)
            .Take(10)
            .ToListAsync();

        return Page();
    }

    public async Task<IActionResult> OnPostDepoKritikKaydetAsync(int id, int depoId, int kritikSeviye)
    {
        if (!User.IsInRole("Yonetici"))
            return Forbid();

        if (kritikSeviye < 0 || kritikSeviye > 1_000_000)
        {
            TempData["Hata"] = "Kritik stok seviyesi 0 ile 1.000.000 arasında olmalıdır.";
            return RedirectToPage(new { id });
        }

        var urun = await _db.Urunler.FindAsync(id);
        var depo = await _db.Depolar.FindAsync(depoId);
        if (urun == null || depo == null)
            return NotFound();

        var mevcut = await _db.UrunDepoKritikleri
            .FirstOrDefaultAsync(k => k.UrunId == id && k.DepoId == depoId);

        if (mevcut == null)
        {
            _db.UrunDepoKritikleri.Add(new UrunDepoKritik
            {
                UrunId = id,
                DepoId = depoId,
                KritikStokSeviyesi = kritikSeviye
            });
        }
        else
        {
            mevcut.KritikStokSeviyesi = kritikSeviye;
        }

        await _db.SaveChangesAsync();
        TempData["Basari"] = $"\"{depo.Ad}\" deposu için kritik stok seviyesi {kritikSeviye} adet olarak güncellendi.";
        return RedirectToPage(new { id });
    }
}
