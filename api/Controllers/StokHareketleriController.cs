using System.Security.Claims;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using StokTakip.Api.Dtos;
using StokTakip.Data;
using StokTakip.Models;

namespace StokTakip.Api.Controllers;

[ApiController]
[Route("api/stok-hareketleri")]
[Authorize]
public class StokHareketleriController : ControllerBase
{
    private readonly AppDbContext _db;

    public StokHareketleriController(AppDbContext db) => _db = db;

    // ===================== LİSTELE (Berke - değişmedi) =====================
    [HttpGet]
    public async Task<ActionResult<List<StokHareketiCevabi>>> Listele(
        [FromQuery] int? urunId,
        [FromQuery] int? depoId,
        [FromQuery] int adet = 50)
    {
        var sorgu = _db.StokHareketleri
            .AsNoTracking()
            .Include(h => h.Urun)
            .Include(h => h.Depo)
            .Include(h => h.Kullanici)
            .AsQueryable();

        if (urunId.HasValue)
            sorgu = sorgu.Where(h => h.UrunId == urunId.Value);
        if (depoId.HasValue)
            sorgu = sorgu.Where(h => h.DepoId == depoId.Value);

        var liste = await sorgu
            .OrderByDescending(h => h.Tarih)
            .ThenByDescending(h => h.Id)
            .Take(Math.Clamp(adet, 1, 200))
            .Select(h => new StokHareketiCevabi
            {
                Id = h.Id,
                UrunId = h.UrunId,
                UrunKodu = h.Urun != null ? h.Urun.UrunKodu : "",
                UrunAdi = h.Urun != null ? h.Urun.Ad : "",
                DepoId = h.DepoId,
                DepoAdi = h.Depo != null ? h.Depo.Ad : "",
                HareketTuru = h.HareketTuru,
                Miktar = h.Miktar,
                Tarih = h.Tarih,
                KullaniciAdSoyad = h.Kullanici != null
                    ? (!string.IsNullOrWhiteSpace(h.Kullanici.AdSoyad) ? h.Kullanici.AdSoyad : (h.Kullanici.Email ?? ""))
                    : ""
            })
            .ToListAsync();

        return Ok(liste);
    }

    // ===================== EKLE (Berke - değişmedi) =====================
    [HttpPost]
    public async Task<ActionResult<StokHareketiCevabi>> Ekle(StokHareketiEkleIstegi istek)
    {
        var urun = await _db.Urunler.FindAsync(istek.UrunId);
        if (urun == null)
            return NotFound(new { mesaj = "Seçilen ürün bulunamadı." });

        var depo = await _db.Depolar.FindAsync(istek.DepoId);
        if (depo == null)
            return NotFound(new { mesaj = "Seçilen depo bulunamadı." });

        var depoHareketleri = await _db.StokHareketleri
            .AsNoTracking()
            .Where(h => h.UrunId == istek.UrunId && h.DepoId == istek.DepoId)
            .ToListAsync();

        var depodakiMiktar = depoHareketleri
            .Sum(h => h.HareketTuru == "Cikis" ? -h.Miktar : h.Miktar);

        if (istek.HareketTuru == "Cikis")
        {
            if (depodakiMiktar < istek.Miktar)
            {
                return BadRequest(new
                {
                    mesaj = $"\"{depo.Ad}\" deposunda yeterli \"{urun.Ad}\" stoğu yok. Bu depodaki mevcut miktar: {depodakiMiktar}."
                });
            }
            urun.MevcutMiktar = Math.Max(0, urun.MevcutMiktar - istek.Miktar);
        }
        else
        {
            urun.MevcutMiktar += istek.Miktar;
        }

        var kullaniciId = User.FindFirstValue(ClaimTypes.NameIdentifier);
        var kullaniciAdi = User.FindFirstValue(ClaimTypes.Name) ?? "";

        var hareket = new StokHareketi
        {
            UrunId = urun.Id,
            DepoId = depo.Id,
            HareketTuru = istek.HareketTuru,
            Miktar = istek.Miktar,
            Tarih = DateTime.UtcNow,
            KullaniciId = kullaniciId
        };

        _db.StokHareketleri.Add(hareket);
        await _db.SaveChangesAsync();

        return Created(string.Empty, new StokHareketiCevabi
        {
            Id = hareket.Id,
            UrunId = urun.Id,
            UrunKodu = urun.UrunKodu,
            UrunAdi = urun.Ad,
            DepoId = depo.Id,
            DepoAdi = depo.Ad,
            HareketTuru = hareket.HareketTuru,
            Miktar = hareket.Miktar,
            Tarih = hareket.Tarih,
            KullaniciAdSoyad = kullaniciAdi
        });
    }

    // ===================== GETİR (Umut - yeni) =====================
    [HttpGet("{id:int}")]
    public async Task<ActionResult<StokHareketiCevabi>> Getir(int id)
    {
        var hareket = await _db.StokHareketleri
            .AsNoTracking()
            .Include(h => h.Urun)
            .Include(h => h.Depo)
            .Include(h => h.Kullanici)
            .FirstOrDefaultAsync(h => h.Id == id);

        if (hareket == null)
            return NotFound(new { mesaj = "Stok hareketi bulunamadı." });

        return Ok(CevabaDonustur(hareket));
    }

    // ===================== GÜNCELLE (Umut - yeni) =====================
    [HttpPut("{id:int}")]
    [Authorize(Roles = "Yonetici")]
    public async Task<ActionResult<StokHareketiCevabi>> Guncelle(int id, StokHareketiGuncelleIstegi istek)
    {
        var hareket = await _db.StokHareketleri
            .Include(h => h.Urun)
            .Include(h => h.Depo)
            .Include(h => h.Kullanici)
            .FirstOrDefaultAsync(h => h.Id == id);

        if (hareket == null)
            return NotFound(new { mesaj = "Stok hareketi bulunamadı." });

        var yeniDepo = await _db.Depolar.FindAsync(istek.DepoId);
        if (yeniDepo == null)
            return BadRequest(new { mesaj = "Seçilen depo bulunamadı." });

        var urun = hareket.Urun!;
        int eskiEtki = Etki(hareket.HareketTuru, hareket.Miktar);
        int yeniEtki = Etki(istek.HareketTuru, istek.Miktar);

        // 1) Toplam stok kontrolü
        int yeniToplam = urun.MevcutMiktar - eskiEtki + yeniEtki;
        if (yeniToplam < 0)
            return BadRequest(new { mesaj = $"Bu değişiklikle \"{urun.Ad}\" ürününün toplam stoğu eksiye düşüyor." });

        // 2) Eski depo kontrolü
        bool depoDegisti = istek.DepoId != hareket.DepoId;

        int eskiDepodaKalan = await DepodakiMiktarAsync(urun.Id, hareket.DepoId, hareket.Id);
        if (!depoDegisti)
            eskiDepodaKalan += yeniEtki;

        if (eskiDepodaKalan < 0)
            return BadRequest(new { mesaj = $"Bu değişiklikle \"{hareket.Depo?.Ad}\" deposundaki stok eksiye düşüyor." });

        // 3) Depo değiştiyse yeni depo kontrolü
        if (depoDegisti)
        {
            int yeniDepodakiMiktar = await DepodakiMiktarAsync(urun.Id, yeniDepo.Id, hareket.Id) + yeniEtki;
            if (yeniDepodakiMiktar < 0)
                return BadRequest(new { mesaj = $"\"{yeniDepo.Ad}\" deposunda yeterli stok yok." });
        }

        // 4) Her şey uygunsa kaydet
        hareket.DepoId = yeniDepo.Id;
        hareket.Depo = yeniDepo;
        hareket.HareketTuru = istek.HareketTuru;
        hareket.Miktar = istek.Miktar;
        urun.MevcutMiktar = yeniToplam;

        await _db.SaveChangesAsync();

        return Ok(CevabaDonustur(hareket));
    }

    // ===================== SİL (Umut - yeni) =====================
    [HttpDelete("{id:int}")]
    [Authorize(Roles = "Yonetici")]
    public async Task<IActionResult> Sil(int id)
    {
        var hareket = await _db.StokHareketleri
            .Include(h => h.Urun)
            .Include(h => h.Depo)
            .FirstOrDefaultAsync(h => h.Id == id);

        if (hareket == null)
            return NotFound(new { mesaj = "Stok hareketi bulunamadı." });

        var urun = hareket.Urun!;
        int yeniToplam = urun.MevcutMiktar - Etki(hareket.HareketTuru, hareket.Miktar);
        int depodaKalan = await DepodakiMiktarAsync(urun.Id, hareket.DepoId, hareket.Id);

        if (yeniToplam < 0 || depodaKalan < 0)
            return Conflict(new
            {
                mesaj = $"Bu hareket silinirse \"{hareket.Depo?.Ad}\" deposundaki \"{urun.Ad}\" stoğu eksiye düşer. Önce ilgili çıkışları düzeltin."
            });

        urun.MevcutMiktar = yeniToplam;
        _db.StokHareketleri.Remove(hareket);
        await _db.SaveChangesAsync();

        return NoContent();
    }

    // ===================== YARDIMCI METOTLAR (Umut - yeni) =====================
    private static int Etki(string hareketTuru, int miktar) =>
        hareketTuru == "Cikis" ? -miktar : miktar;

    private async Task<int> DepodakiMiktarAsync(int urunId, int depoId, int? haricHareketId = null)
    {
        var sorgu = _db.StokHareketleri
            .AsNoTracking()
            .Where(h => h.UrunId == urunId && h.DepoId == depoId);

        if (haricHareketId.HasValue)
            sorgu = sorgu.Where(h => h.Id != haricHareketId.Value);

        return await sorgu.SumAsync(h => h.HareketTuru == "Cikis" ? -h.Miktar : h.Miktar);
    }

    private static StokHareketiCevabi CevabaDonustur(StokHareketi h) => new()
    {
        Id = h.Id,
        UrunId = h.UrunId,
        UrunKodu = h.Urun?.UrunKodu ?? "",
        UrunAdi = h.Urun?.Ad ?? "",
        DepoId = h.DepoId,
        DepoAdi = h.Depo?.Ad ?? "",
        HareketTuru = h.HareketTuru,
        Miktar = h.Miktar,
        Tarih = h.Tarih,
        KullaniciAdSoyad = h.Kullanici == null
            ? ""
            : (!string.IsNullOrWhiteSpace(h.Kullanici.AdSoyad) ? h.Kullanici.AdSoyad : (h.Kullanici.Email ?? ""))
    };
}