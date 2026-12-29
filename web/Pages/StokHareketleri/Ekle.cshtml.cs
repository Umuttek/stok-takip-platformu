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

namespace StokTakip.Pages.StokHareketleri;

[Authorize(Roles = "Yonetici")]
public class EkleModel : PageModel
{
    private readonly AppDbContext _context;
    private readonly UserManager<Kullanici> _userManager;

    public EkleModel(AppDbContext context, UserManager<Kullanici> userManager)
    {
        _context = context;
        _userManager = userManager;
    }

    [BindProperty]
    public HareketGirdi Girdi { get; set; } = new();

    public SelectList UrunListesi { get; set; } = default!;
    public SelectList DepoListesi { get; set; } = default!;
    public SelectList KaynakDepoListesi { get; set; } = default!;
    public bool UrunVar { get; set; }
    public bool DepoVar { get; set; }
    public int DepoSayisi { get; set; }
    public string UrunStokJson { get; set; } = "[]";
    public List<StokHareketi> SonHareketler { get; set; } = new();

    public class HareketGirdi
    {
        [Required(ErrorMessage = "Lütfen bir ürün seçiniz.")]
        [Display(Name = "Ürün")]
        public int? UrunId { get; set; }

        [Required(ErrorMessage = "Lütfen depo seçiniz.")]
        [Display(Name = "Depo")]
        public int? DepoId { get; set; }

        [Display(Name = "Ürünün Alınacağı Depo")]
        public int? KaynakDepoId { get; set; }

        [Required(ErrorMessage = "Hareket türü seçiniz.")]
        [Display(Name = "Hareket Türü")]
        public string HareketTuru { get; set; } = "Giris";

        /// <summary>"DisTicaret" veya "Transfer"</summary>
        [Display(Name = "Stok Giriş Kategorisi")]
        public string GirisKategorisi { get; set; } = "DisTicaret";

        [Required(ErrorMessage = "Lütfen miktar giriniz.")]
        [Range(1, 100000, ErrorMessage = "Miktar 1 ile 100.000 arasında olmalıdır.")]
        [Display(Name = "Miktar (Adet)")]
        public int? Miktar { get; set; } = 1;
    }

    public async Task OnGetAsync(string? tur, int? urunId, int? depoId, string? kategori, int? kaynakDepoId)
    {
        Girdi.HareketTuru = string.Equals(tur, "Cikis", StringComparison.OrdinalIgnoreCase) ? "Cikis" : "Giris";
        Girdi.GirisKategorisi = string.Equals(kategori, "Transfer", StringComparison.OrdinalIgnoreCase) ? "Transfer" : "DisTicaret";
        if (urunId.HasValue)
            Girdi.UrunId = urunId.Value;
        if (depoId.HasValue)
            Girdi.DepoId = depoId.Value;
        if (kaynakDepoId.HasValue)
            Girdi.KaynakDepoId = kaynakDepoId.Value;

        await ListeleriDoldurAsync();
    }

    public async Task<IActionResult> OnPostAsync(string? devam)
    {
        if (Girdi.HareketTuru != "Giris" && Girdi.HareketTuru != "Cikis")
            ModelState.AddModelError("Girdi.HareketTuru", "Geçersiz hareket türü. Giriş veya Çıkış seçiniz.");

        var transferMi = Girdi.HareketTuru == "Giris" && Girdi.GirisKategorisi == "Transfer";

        if (Girdi.HareketTuru == "Giris" &&
            Girdi.GirisKategorisi != "DisTicaret" &&
            Girdi.GirisKategorisi != "Transfer")
        {
            ModelState.AddModelError("Girdi.GirisKategorisi", "Lütfen Dış Ticaretten Alım veya Depolar Arası Transfer seçiniz.");
        }

        if (transferMi)
        {
            if (!Girdi.KaynakDepoId.HasValue)
                ModelState.AddModelError("Girdi.KaynakDepoId", "Lütfen ürünün alınacağı depoyu seçiniz.");
            else if (Girdi.DepoId.HasValue && Girdi.KaynakDepoId.Value == Girdi.DepoId.Value)
                ModelState.AddModelError("Girdi.DepoId", "Ürünün alınacağı depo ile verileceği depo aynı olamaz.");
        }

        if (!ModelState.IsValid)
        {
            await ListeleriDoldurAsync();
            return Page();
        }

        var urun = await _context.Urunler.FindAsync(Girdi.UrunId!.Value);
        var hedefDepo = await _context.Depolar.FindAsync(Girdi.DepoId!.Value);
        if (urun == null || hedefDepo == null)
        {
            ModelState.AddModelError(string.Empty, "Seçilen ürün veya depo bulunamadı.");
            await ListeleriDoldurAsync();
            return Page();
        }

        int miktar = Girdi.Miktar!.Value;
        var kullaniciId = _userManager.GetUserId(User);

        if (transferMi)
        {
            var kaynakDepo = await _context.Depolar.FindAsync(Girdi.KaynakDepoId!.Value);
            if (kaynakDepo == null)
            {
                ModelState.AddModelError("Girdi.KaynakDepoId", "Seçilen alınacak depo bulunamadı.");
                await ListeleriDoldurAsync();
                return Page();
            }

            var kaynakHareketleri = await _context.StokHareketleri
                .AsNoTracking()
                .Where(h => h.UrunId == urun.Id && h.DepoId == kaynakDepo.Id)
                .ToListAsync();

            int kaynakDepodakiMiktar = Math.Max(0, kaynakHareketleri.Sum(h => h.HareketTuru == "Cikis" ? -h.Miktar : h.Miktar));
            if (kaynakDepodakiMiktar < miktar)
            {
                ModelState.AddModelError("Girdi.Miktar",
                    $"\"{kaynakDepo.Ad}\" deposunda transfer için yeterli \"{urun.Ad}\" stoğu yok. Bu depodaki mevcut miktar: {kaynakDepodakiMiktar} adet.");
                await ListeleriDoldurAsync();
                return Page();
            }

            var islemZamani = DateTime.UtcNow;
            var aciklama = $"{kaynakDepo.Ad} → {hedefDepo.Ad}";

            // Alınan depodan çıkış, verilen depoya giriş kaydı oluşturulur (toplam şirket stoğu değişmez).
            _context.StokHareketleri.AddRange(
                new StokHareketi
                {
                    UrunId = urun.Id,
                    DepoId = kaynakDepo.Id,
                    HareketTuru = "Cikis",
                    Miktar = miktar,
                    Tarih = islemZamani,
                    KullaniciId = kullaniciId,
                    HareketKategorisi = "Transfer",
                    Aciklama = aciklama
                },
                new StokHareketi
                {
                    UrunId = urun.Id,
                    DepoId = hedefDepo.Id,
                    HareketTuru = "Giris",
                    Miktar = miktar,
                    Tarih = islemZamani,
                    KullaniciId = kullaniciId,
                    HareketKategorisi = "Transfer",
                    Aciklama = aciklama
                });

            await _context.SaveChangesAsync();

            TempData["Basari"] = $"\"{urun.Ad}\" ürünü için \"{kaynakDepo.Ad}\" deposundan \"{hedefDepo.Ad}\" deposuna {miktar} adet depolar arası transfer kaydedildi.";

            if (string.Equals(devam, "yeni", StringComparison.OrdinalIgnoreCase))
            {
                return RedirectToPage("./Ekle", new
                {
                    tur = "Giris",
                    kategori = "Transfer",
                    kaynakDepoId = Girdi.KaynakDepoId,
                    depoId = Girdi.DepoId,
                    urunId = Girdi.UrunId
                });
            }

            return RedirectToPage("./Index");
        }

        // Dış ticaretten alım (Giriş) veya normal Stok Çıkışı
        var depoHareketleri = await _context.StokHareketleri
            .AsNoTracking()
            .Where(h => h.UrunId == urun.Id && h.DepoId == hedefDepo.Id)
            .ToListAsync();

        int depodakiMiktar = Math.Max(0, depoHareketleri.Sum(h => h.HareketTuru == "Cikis" ? -h.Miktar : h.Miktar));

        if (Girdi.HareketTuru == "Cikis")
        {
            if (depodakiMiktar < miktar)
            {
                ModelState.AddModelError("Girdi.Miktar",
                    $"\"{hedefDepo.Ad}\" deposunda yeterli \"{urun.Ad}\" stoğu yok. Bu depodaki mevcut miktar: {depodakiMiktar} adet.");
                await ListeleriDoldurAsync();
                return Page();
            }

            urun.MevcutMiktar = Math.Max(0, urun.MevcutMiktar - miktar);
        }
        else
        {
            urun.MevcutMiktar += miktar;
        }

        var hareket = new StokHareketi
        {
            UrunId = urun.Id,
            DepoId = hedefDepo.Id,
            HareketTuru = Girdi.HareketTuru,
            Miktar = miktar,
            Tarih = DateTime.UtcNow,
            KullaniciId = kullaniciId,
            HareketKategorisi = Girdi.HareketTuru == "Giris" ? "DisTicaret" : null,
            Aciklama = Girdi.HareketTuru == "Giris" ? "Dış ticaretten alım" : null
        };

        _context.StokHareketleri.Add(hareket);
        await _context.SaveChangesAsync();

        string islem = Girdi.HareketTuru == "Giris" ? "dış ticaretten alım ile stok girişi (+)" : "stok çıkışı (-)";
        TempData["Basari"] = $"\"{urun.Ad}\" ürünü için \"{hedefDepo.Ad}\" deposuna {miktar} adet {islem} kaydedildi. Güncel toplam stok: {urun.MevcutMiktar}.";

        if (urun.MevcutMiktar <= urun.KritikStokSeviyesi)
        {
            TempData["Uyari"] = $"Kritik Stok Uyarısı: \"{urun.Ad}\" kritik stok seviyesinde veya altında! (Mevcut: {urun.MevcutMiktar}, Kritik Seviye: {urun.KritikStokSeviyesi})";
        }

        if (string.Equals(devam, "yeni", StringComparison.OrdinalIgnoreCase))
        {
            return RedirectToPage("./Ekle", new
            {
                tur = Girdi.HareketTuru,
                kategori = Girdi.GirisKategorisi,
                depoId = Girdi.DepoId,
                urunId = Girdi.UrunId
            });
        }

        return RedirectToPage("./Index");
    }

    private async Task ListeleriDoldurAsync()
    {
        var urunler = await _context.Urunler
            .AsNoTracking()
            .Include(u => u.Kategori)
            .OrderBy(u => u.Ad)
            .ToListAsync();

        var depolar = await _context.Depolar
            .AsNoTracking()
            .OrderBy(d => d.Ad)
            .ToListAsync();

        UrunVar = urunler.Count > 0;
        DepoVar = depolar.Count > 0;
        DepoSayisi = depolar.Count;

        if (!Girdi.DepoId.HasValue && depolar.Count > 0)
            Girdi.DepoId = depolar[0].Id;

        if (!Girdi.KaynakDepoId.HasValue && depolar.Count > 0)
            Girdi.KaynakDepoId = depolar.FirstOrDefault(d => d.Id != Girdi.DepoId)?.Id ?? depolar[0].Id;

        if (!Girdi.UrunId.HasValue && urunler.Count > 0)
            Girdi.UrunId = urunler[0].Id;

        UrunListesi = new SelectList(
            urunler.Select(u => new
            {
                u.Id,
                Metin = $"{u.Ad} ({u.UrunKodu})"
            }),
            "Id",
            "Metin",
            Girdi.UrunId);

        var depoSecenekleri = depolar.Select(d => new
        {
            d.Id,
            Metin = string.IsNullOrWhiteSpace(d.Konum) ? d.Ad : $"{d.Ad} ({d.Konum})"
        }).ToList();

        DepoListesi = new SelectList(depoSecenekleri, "Id", "Metin", Girdi.DepoId);
        KaynakDepoListesi = new SelectList(depoSecenekleri, "Id", "Metin", Girdi.KaynakDepoId);

        var depoStokGruplari = await _context.StokHareketleri
            .AsNoTracking()
            .GroupBy(h => new { h.UrunId, h.DepoId })
            .Select(g => new
            {
                g.Key.UrunId,
                g.Key.DepoId,
                NetMiktar = g.Sum(h => h.HareketTuru == "Cikis" ? -h.Miktar : h.Miktar)
            })
            .ToListAsync();

        var urunDtoListesi = urunler.Select(u => new
        {
            id = u.Id,
            kod = u.UrunKodu,
            ad = u.Ad,
            kategori = u.Kategori?.Ad ?? "-",
            mevcutMiktar = u.MevcutMiktar,
            kritikSeviye = u.KritikStokSeviyesi,
            depoStoklari = depoStokGruplari
                .Where(x => x.UrunId == u.Id)
                .ToDictionary(x => x.DepoId.ToString(), x => Math.Max(0, x.NetMiktar))
        });

        UrunStokJson = JsonSerializer.Serialize(urunDtoListesi);

        SonHareketler = await _context.StokHareketleri
            .AsNoTracking()
            .Include(h => h.Urun)
            .Include(h => h.Depo)
            .Include(h => h.Kullanici)
            .OrderByDescending(h => h.Tarih)
            .ThenByDescending(h => h.Id)
            .Take(6)
            .ToListAsync();
    }
}
