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
using StokTakip.Pages.Urunler;

namespace StokTakip.Pages.Yonetim;

[Authorize(Roles = "Yonetici")]
public class TalepDetayModel : PageModel
{
    private readonly AppDbContext _db;
    private readonly UserManager<Kullanici> _userManager;
    private readonly IWebHostEnvironment _env;

    public TalepDetayModel(AppDbContext db, UserManager<Kullanici> userManager, IWebHostEnvironment env)
    {
        _db = db;
        _userManager = userManager;
        _env = env;
    }

    public StokIstegi Talep { get; set; } = default!;
    public string? FotografBase64 { get; set; }
    public List<KritikStokYardimcisi.DepoStokDurumu> TumDepoDurumlari { get; set; } = new();
    public KritikStokYardimcisi.DepoStokDurumu? TalepEdilenDepoDurumu { get; set; }
    public List<KritikStokYardimcisi.DepoStokDurumu> TransferKaynakDepolar { get; set; } = new();
    public SelectList KaynakDepoListesi { get; set; } = default!;
    public string KaynakDepoJson { get; set; } = "[]";

    [BindProperty]
    public TeminGirdi Girdi { get; set; } = new();

    public class TeminGirdi
    {
        /// <summary>"Transfer" veya "DisTicaret"</summary>
        [Required(ErrorMessage = "Lütfen temin yöntemini seçiniz.")]
        public string TeminYontemi { get; set; } = "DisTicaret";

        [Display(Name = "Transfer Edilecek Kaynak Depo")]
        public int? KaynakDepoId { get; set; }

        [Required(ErrorMessage = "Lütfen temin edilecek miktarı giriniz.")]
        [Range(1, 100000, ErrorMessage = "Miktar 1 ile 100.000 arasında olmalıdır.")]
        [Display(Name = "Temin Edilecek Adet")]
        public int Miktar { get; set; } = 1;
    }

    public async Task<IActionResult> OnGetAsync(int id)
    {
        if (!await VerileriYukleAsync(id))
            return NotFound();

        Girdi.Miktar = Talep.Miktar;
        var enIyiKaynak = TransferKaynakDepolar
            .OrderByDescending(d => d.IhtiyacFazlasi)
            .ThenByDescending(d => d.MevcutMiktar)
            .FirstOrDefault();

        // Başka bir depoda ihtiyaç fazlası varsa varsayılan olarak Depolar Arası Transfer önerilir
        if (enIyiKaynak != null && enIyiKaynak.IhtiyacFazlasi > 0)
        {
            Girdi.TeminYontemi = "Transfer";
            Girdi.KaynakDepoId = enIyiKaynak.DepoId;
        }
        else
        {
            Girdi.TeminYontemi = "DisTicaret";
            Girdi.KaynakDepoId = enIyiKaynak?.DepoId;
        }

        KaynakDepoListesi = new SelectList(
            TransferKaynakDepolar.Select(d => new
            {
                d.DepoId,
                Metin = $"{d.DepoAdi} — Mevcut: {d.MevcutMiktar} adet (İhtiyaç Fazlası: {d.IhtiyacFazlasi} adet)"
            }),
            "DepoId",
            "Metin",
            Girdi.KaynakDepoId);

        return Page();
    }

    public async Task<IActionResult> OnPostTeminEtAsync(int id)
    {
        if (!await VerileriYukleAsync(id))
            return NotFound();

        if (Talep.Durum != "Beklemede")
        {
            TempData["Uyari"] = "Bu stok talebi için daha önce işlem yapılmış.";
            return RedirectToPage(new { id });
        }

        if (Girdi.TeminYontemi != "Transfer" && Girdi.TeminYontemi != "DisTicaret")
            ModelState.AddModelError("Girdi.TeminYontemi", "Geçersiz temin yöntemi.");

        if (Girdi.TeminYontemi == "Transfer")
        {
            if (!Girdi.KaynakDepoId.HasValue)
            {
                ModelState.AddModelError("Girdi.KaynakDepoId", "Lütfen ürünün alınacağı kaynak depoyu seçin.");
            }
            else if (Girdi.KaynakDepoId.Value == Talep.DepoId)
            {
                ModelState.AddModelError("Girdi.KaynakDepoId", "Kaynak depo talep edilen depo ile aynı olamaz.");
            }
            else
            {
                var kaynakDurum = TransferKaynakDepolar.FirstOrDefault(d => d.DepoId == Girdi.KaynakDepoId.Value);
                if (kaynakDurum == null || kaynakDurum.MevcutMiktar < Girdi.Miktar)
                {
                    var mevcut = kaynakDurum?.MevcutMiktar ?? 0;
                    ModelState.AddModelError("Girdi.Miktar",
                        $"Seçilen kaynak depoda yeterli stok yok. Mevcut stok: {mevcut} adet.");
                }
            }
        }

        if (!ModelState.IsValid)
            return Page();

        var talepKaydi = await _db.StokIstekleri
            .Include(t => t.Urun)
            .Include(t => t.Depo)
            .FirstAsync(t => t.Id == id);

        var urun = talepKaydi.Urun!;
        var hedefDepo = talepKaydi.Depo!;
        var kullaniciId = _userManager.GetUserId(User);
        var simdi = DateTime.UtcNow;

        if (Girdi.TeminYontemi == "Transfer")
        {
            var kaynakDepo = await _db.Depolar.FindAsync(Girdi.KaynakDepoId!.Value);
            if (kaynakDepo == null)
            {
                ModelState.AddModelError("Girdi.KaynakDepoId", "Seçilen kaynak depo bulunamadı.");
                return Page();
            }

            var aciklama = $"{kaynakDepo.Ad} → {hedefDepo.Ad} (Talep #{talepKaydi.Id})";

            _db.StokHareketleri.AddRange(
                new StokHareketi
                {
                    UrunId = urun.Id,
                    DepoId = kaynakDepo.Id,
                    HareketTuru = "Cikis",
                    Miktar = Girdi.Miktar,
                    Tarih = simdi,
                    KullaniciId = kullaniciId,
                    HareketKategorisi = "Transfer",
                    Aciklama = aciklama
                },
                new StokHareketi
                {
                    UrunId = urun.Id,
                    DepoId = hedefDepo.Id,
                    HareketTuru = "Giris",
                    Miktar = Girdi.Miktar,
                    Tarih = simdi,
                    KullaniciId = kullaniciId,
                    HareketKategorisi = "Transfer",
                    Aciklama = aciklama
                });

            talepKaydi.Durum = "Onaylandi";
            await _db.SaveChangesAsync();

            TempData["Basari"] = $"Stok talebi depolar arası transfer ile karşılandı: \"{urun.Ad}\" ({Girdi.Miktar} adet) \"{kaynakDepo.Ad}\" deposundan \"{hedefDepo.Ad}\" deposuna aktarıldı.";
        }
        else
        {
            urun.MevcutMiktar += Girdi.Miktar;
            _db.StokHareketleri.Add(new StokHareketi
            {
                UrunId = urun.Id,
                DepoId = hedefDepo.Id,
                HareketTuru = "Giris",
                Miktar = Girdi.Miktar,
                Tarih = simdi,
                KullaniciId = kullaniciId,
                HareketKategorisi = "DisTicaret",
                Aciklama = $"Dış ticaretten alım (Talep #{talepKaydi.Id})"
            });

            talepKaydi.Durum = "Onaylandi";
            await _db.SaveChangesAsync();

            TempData["Basari"] = $"Stok talebi dış ticaretten alım ile karşılandı: \"{urun.Ad}\" için \"{hedefDepo.Ad}\" deposuna +{Girdi.Miktar} adet eklendi.";
        }

        return RedirectToPage("/Yonetim/Talepler", new { sekme = "stok" });
    }

    public async Task<IActionResult> OnPostReddetAsync(int id)
    {
        var talep = await _db.StokIstekleri
            .Include(t => t.Urun)
            .FirstOrDefaultAsync(t => t.Id == id);

        if (talep == null)
            return NotFound();

        if (talep.Durum != "Beklemede")
        {
            TempData["Uyari"] = "Bu stok talebi için daha önce işlem yapılmış.";
            return RedirectToPage(new { id });
        }

        talep.Durum = "Reddedildi";
        await _db.SaveChangesAsync();

        TempData["Uyari"] = $"\"{talep.Urun?.Ad ?? "Ürün"}\" için stok talebi reddedildi.";
        return RedirectToPage("/Yonetim/Talepler", new { sekme = "stok" });
    }

    private async Task<bool> VerileriYukleAsync(int id)
    {
        var talep = await _db.StokIstekleri
            .AsNoTracking()
            .Include(t => t.Urun)
                .ThenInclude(u => u!.Kategori)
            .Include(t => t.Depo)
            .Include(t => t.TalepSahibi)
            .FirstOrDefaultAsync(t => t.Id == id);

        if (talep == null || talep.Urun == null || talep.Depo == null)
            return false;

        Talep = talep;
        FotografBase64 = UrunFormYardimcisi.FotografOku(_env, talep.UrunId);

        TumDepoDurumlari = await KritikStokYardimcisi.UrunDepoDurumlariniGetirAsync(_db, talep.Urun);
        TalepEdilenDepoDurumu = TumDepoDurumlari.FirstOrDefault(d => d.DepoId == talep.DepoId);

        TransferKaynakDepolar = TumDepoDurumlari
            .Where(d => d.DepoId != talep.DepoId && d.MevcutMiktar > 0)
            .OrderByDescending(d => d.IhtiyacFazlasi)
            .ThenByDescending(d => d.MevcutMiktar)
            .ToList();

        KaynakDepoListesi = new SelectList(
            TransferKaynakDepolar.Select(d => new
            {
                d.DepoId,
                Metin = $"{d.DepoAdi} — Mevcut: {d.MevcutMiktar} adet (İhtiyaç Fazlası: {d.IhtiyacFazlasi} adet)"
            }),
            "DepoId",
            "Metin",
            Girdi.KaynakDepoId);

        KaynakDepoJson = JsonSerializer.Serialize(TransferKaynakDepolar.Select(d => new
        {
            depoId = d.DepoId,
            depoAdi = d.DepoAdi,
            mevcut = d.MevcutMiktar,
            kritik = d.KritikSeviye,
            fazla = d.IhtiyacFazlasi
        }));

        return true;
    }
}
