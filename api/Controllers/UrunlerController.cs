using System.Security.Claims;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Microsoft.IdentityModel.Tokens;
using StokTakip.Api.Dtos;
using StokTakip.Data;
using StokTakip.Models;

namespace StokTakip.Api.Controllers;

[ApiController]
[Route("api/urunler")]
[Authorize]
public class UrunlerController : ControllerBase
{
    private const long BarkodBaslangicDegeri = 8690000000000L;
    private readonly AppDbContext _db;
    private readonly string _gorselKlasoru;

    public UrunlerController(AppDbContext db, IWebHostEnvironment env)
    {
        _db = db;
        _gorselKlasoru = Path.Combine(env.ContentRootPath, "UrunGorselleri");
    }

    [HttpGet("sonraki-kod")]
    public async Task<ActionResult<object>> SonrakiKod()
    {
        var kod = await SonrakiUrunKodunuUretAsync();
        return Ok(new { urunKodu = kod });
    }

    [HttpGet]
    public async Task<ActionResult<List<UrunCevabi>>> Listele([FromQuery] string? arama)
    {
        var sorgu = _db.Urunler
            .AsNoTracking()
            .Include(u => u.Kategori)
            .AsQueryable();

        if (!string.IsNullOrWhiteSpace(arama))
        {
            var desen = $"%{arama.Trim()}%";
            sorgu = sorgu.Where(u =>
                EF.Functions.ILike(u.Ad, desen) ||
                EF.Functions.ILike(u.UrunKodu, desen));
        }

        var urunler = await sorgu.OrderBy(u => u.Ad).ToListAsync();
        var durumlar = await KritikStokYardimcisi.TumUrunDepoDurumlariniGetirAsync(_db, urunler);

        var cevap = urunler
            .Select(u => UrunCevabiOlustur(u, durumlar.GetValueOrDefault(u.Id, new List<KritikStokYardimcisi.DepoStokDurumu>())))
            .ToList();
        return Ok(cevap);
    }
    [HttpGet("kritik")]
    public async Task<ActionResult<List<UrunCevabi>>> KritikStoktakiler()
    {
        var urunler = await _db.Urunler
            .AsNoTracking()
            .Include(u => u.Kategori)
            .OrderBy(u => u.MevcutMiktar)
            .ToListAsync();

        var durumlar = await KritikStokYardimcisi.TumUrunDepoDurumlariniGetirAsync(_db, urunler);

        var cevap = urunler
            .Select(u => UrunCevabiOlustur(u, durumlar.GetValueOrDefault(u.Id, new List<KritikStokYardimcisi.DepoStokDurumu>())))
            .Where(u => u.KritikMi)
            .ToList();

        return Ok(cevap);
    }
    [HttpGet("{id:int}")]
    public async Task<ActionResult<UrunCevabi>> Getir(int id)
    {
        var urun = await _db.Urunler
            .AsNoTracking()
            .Include(u => u.Kategori)
            .FirstOrDefaultAsync(u => u.Id == id);

        if (urun == null)
            return NotFound(new { mesaj = "Ürün bulunamadı." });

        var durumlar = await KritikStokYardimcisi.UrunDepoDurumlariniGetirAsync(_db, urun);

        return Ok(UrunCevabiOlustur(urun, durumlar));
    }

    [HttpPost]
    [Authorize(Roles = "Yonetici")]
    public async Task<ActionResult<UrunCevabi>> Ekle(UrunEkleIstegi istek)
    {
        var ad = istek.Ad.Trim();

        var kategori = await _db.Kategoriler.FindAsync(istek.KategoriId);
        if (kategori == null)
            return BadRequest(new { mesaj = "Seçilen kategori bulunamadı." });

        var depo = await _db.Depolar.FindAsync(istek.DepoId);
        if (depo == null)
            return BadRequest(new { mesaj = "Seçilen depo bulunamadı." });

        var otomatikKod = await SonrakiUrunKodunuUretAsync();

        var urun = new Urun
        {
            UrunKodu = otomatikKod,
            Ad = ad,
            Aciklama = string.IsNullOrWhiteSpace(istek.Aciklama) ? null : istek.Aciklama.Trim(),
            KategoriId = istek.KategoriId,
            KritikStokSeviyesi = istek.KritikStokSeviyesi,
            MevcutMiktar = istek.MevcutMiktar
        };

        _db.Urunler.Add(urun);
        await _db.SaveChangesAsync();

        if (!string.IsNullOrWhiteSpace(istek.FotografBase64))
        {
            await FotografKaydetAsync(urun.Id, istek.FotografBase64);
        }

        // Eklenen ürün stoğunu seçilen depoya zimmetle ve o depo için kritik stok eşiğini kaydet
        var hareket = new StokHareketi
        {
            UrunId = urun.Id,
            DepoId = depo.Id,
            HareketTuru = "Giris",
            Miktar = istek.MevcutMiktar,
            Tarih = DateTime.UtcNow,
            KullaniciId = User.FindFirstValue(ClaimTypes.NameIdentifier)
        };
        _db.StokHareketleri.Add(hareket);
        _db.UrunDepoKritikleri.Add(new UrunDepoKritik
        {
            UrunId = urun.Id,
            DepoId = depo.Id,
            KritikStokSeviyesi = istek.KritikStokSeviyesi
        });
        await _db.SaveChangesAsync();

        urun.Kategori = kategori;
        var durumlar = await KritikStokYardimcisi.UrunDepoDurumlariniGetirAsync(_db, urun);

        return CreatedAtAction(
            nameof(Getir),
            new { id = urun.Id },
            UrunCevabiOlustur(urun, durumlar));
    }
    [HttpPut("{id:int}")]
    [Authorize(Roles = "Yonetici")]
    public async Task<ActionResult<UrunCevabi>> Guncelle(int id, UrunGuncelleIstegi istek)
    {
        var urun = await _db.Urunler.FindAsync(id);
        if (urun == null)
            return NotFound(new { mesaj = "Ürün bulunamadı." });

        var kategori = await _db.Kategoriler.FindAsync(istek.KategoriId);
        if (kategori == null)
            return BadRequest(new { mesaj = "Seçilen kategori bulunamadı." });

        urun.Ad = istek.Ad.Trim();
        urun.Aciklama = string.IsNullOrWhiteSpace(istek.Aciklama) ? null : istek.Aciklama.Trim();
        urun.KategoriId = istek.KategoriId;
        urun.KritikStokSeviyesi = istek.KritikStokSeviyesi;

        // Depo bazlı kritik stok seviyelerini kaydet (web Duzenle ile birebir uyumlu)
        if (istek.DepoKritikleri != null && istek.DepoKritikleri.Count > 0)
        {
            var mevcutlar = await _db.UrunDepoKritikleri
                .Where(k => k.UrunId == id)
                .ToListAsync();
            var mevcutMap = mevcutlar.ToDictionary(k => k.DepoId);

            foreach (var girdi in istek.DepoKritikleri)
            {
                var deger = Math.Clamp(girdi.KritikStokSeviyesi, 0, 1_000_000);
                if (mevcutMap.TryGetValue(girdi.DepoId, out var satir))
                {
                    satir.KritikStokSeviyesi = deger;
                }
                else
                {
                    _db.UrunDepoKritikleri.Add(new UrunDepoKritik
                    {
                        UrunId = id,
                        DepoId = girdi.DepoId,
                        KritikStokSeviyesi = deger
                    });
                }
            }
        }

        await _db.SaveChangesAsync();

        if (istek.FotografiKaldir)
        {
            FotografSil(id);
        }
        else if (!string.IsNullOrWhiteSpace(istek.FotografBase64))
        {
            await FotografKaydetAsync(id, istek.FotografBase64);
        }

        urun.Kategori = kategori;
        var durumlar = await KritikStokYardimcisi.UrunDepoDurumlariniGetirAsync(_db, urun);
        return Ok(UrunCevabiOlustur(urun, durumlar));
    }

    [HttpPut("{id:int}/depo-kritik")]
    [Authorize(Roles = "Yonetici")]
    public async Task<ActionResult<UrunCevabi>> DepoKritikGuncelle(int id, DepoKritikGuncelleDto istek)
    {
        var urun = await _db.Urunler
            .Include(u => u.Kategori)
            .FirstOrDefaultAsync(u => u.Id == id);
        if (urun == null)
            return NotFound(new { mesaj = "Ürün bulunamadı." });

        var depo = await _db.Depolar.FindAsync(istek.DepoId);
        if (depo == null)
            return NotFound(new { mesaj = "Depo bulunamadı." });

        var mevcut = await _db.UrunDepoKritikleri
            .FirstOrDefaultAsync(k => k.UrunId == id && k.DepoId == istek.DepoId);

        if (mevcut == null)
        {
            _db.UrunDepoKritikleri.Add(new UrunDepoKritik
            {
                UrunId = id,
                DepoId = istek.DepoId,
                KritikStokSeviyesi = istek.KritikStokSeviyesi
            });
        }
        else
        {
            mevcut.KritikStokSeviyesi = istek.KritikStokSeviyesi;
        }

        await _db.SaveChangesAsync();
        var durumlar = await KritikStokYardimcisi.UrunDepoDurumlariniGetirAsync(_db, urun);
        return Ok(UrunCevabiOlustur(urun, durumlar));
    }
    [HttpDelete("{id:int}")]
    [Authorize(Roles = "Yonetici")]
    public async Task<IActionResult> Sil(int id)
    {
        var urun = await _db.Urunler.FindAsync(id);
        if (urun == null)
            return NotFound(new { mesaj = "Ürün bulunamadı." });
        if (urun.MevcutMiktar > 0)
            return Conflict(new
            {
                mesaj = $"Stokta {urun.MevcutMiktar} adet varken ürün silinemez. Önce stok çıkışı yapın."
            });
        var hareketler = await _db.StokHareketleri
            .Where(h => h.UrunId == id)
            .ToListAsync();
        var talepler = await _db.StokIstekleri
            .Where(t => t.UrunId == id)
            .ToListAsync();
        var depoKritikleri = await _db.UrunDepoKritikleri
            .Where(k => k.UrunId == id)
            .ToListAsync();
        _db.StokHareketleri.RemoveRange(hareketler);
        _db.StokIstekleri.RemoveRange(talepler);
        _db.UrunDepoKritikleri.RemoveRange(depoKritikleri);
        _db.Urunler.Remove(urun);
        await _db.SaveChangesAsync();
        FotografSil(id);
        return NoContent();
    }
    private async Task<string> SonrakiUrunKodunuUretAsync()
    {
        var mevcutKodlar = await _db.Urunler
            .AsNoTracking()
            .Select(u => u.UrunKodu)
            .ToListAsync();

        long enBuyuk = BarkodBaslangicDegeri;
        foreach (var kod in mevcutKodlar)
        {
            if (long.TryParse(kod?.Trim(), out var sayi) && sayi > enBuyuk)
            {
                enBuyuk = sayi;
            }
        }

        var aday = (enBuyuk + 1).ToString();
        while (mevcutKodlar.Contains(aday))
        {
            enBuyuk++;
            aday = (enBuyuk + 1).ToString();
        }
        return aday;
    }

    private UrunCevabi UrunCevabiOlustur(
        Urun u,
        List<KritikStokYardimcisi.DepoStokDurumu> durumlar)
    {
        var depoStoklari = durumlar
            .Select(d => new UrunDepoStokDto
            {
                DepoId = d.DepoId,
                DepoAdi = d.DepoAdi,
                DepoKonum = d.DepoKonum,
                Miktar = d.MevcutMiktar,
                KritikSeviye = d.KritikSeviye,
                KritikMi = d.KritikMi,
                IhtiyacFazlasi = d.IhtiyacFazlasi
            })
            .ToList();

        var kritikMi = depoStoklari.Any(d => d.KritikMi);

        return new UrunCevabi
        {
            Id = u.Id,
            UrunKodu = u.UrunKodu,
            Ad = u.Ad,
            Aciklama = u.Aciklama,
            MevcutMiktar = u.MevcutMiktar,
            KritikStokSeviyesi = u.KritikStokSeviyesi,
            KategoriId = u.KategoriId,
            KategoriAdi = u.Kategori != null ? u.Kategori.Ad : "",
            KritikMi = kritikMi,
            FotografBase64 = FotografOku(u.Id),
            DepoStoklari = depoStoklari
        };
    }

    private string FotografDosyaYolu(int urunId) =>
        Path.Combine(_gorselKlasoru, $"{urunId}.b64");

    private async Task FotografKaydetAsync(int urunId, string base64Veri)
    {
        Directory.CreateDirectory(_gorselKlasoru);
        await System.IO.File.WriteAllTextAsync(FotografDosyaYolu(urunId), base64Veri.Trim());
    }

    private string? FotografOku(int urunId)
    {
        var yol = FotografDosyaYolu(urunId);
        if (!System.IO.File.Exists(yol)) return null;
        try
        {
            var icerik = System.IO.File.ReadAllText(yol).Trim();
            return string.IsNullOrEmpty(icerik) ? null : icerik;
        }
        catch
        {
            return null;
        }
    }

    private void FotografSil(int urunId)
    {
        var yol = FotografDosyaYolu(urunId);
        if (System.IO.File.Exists(yol))
        {
            System.IO.File.Delete(yol);
        }
    }
}
