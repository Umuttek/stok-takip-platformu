using System.Security.Claims;
using System.Text.RegularExpressions;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using StokTakip.Api.Dtos;
using StokTakip.Data;
using StokTakip.Models;

namespace StokTakip.Api.Controllers;

[ApiController]
[Route("api/stok-talepleri")]
[Authorize]
public class StokTalepleriController : ControllerBase
{
    private static readonly Regex TalepIdDeseni = new(@"\(Talep #(\d+)\)", RegexOptions.Compiled);
    private readonly AppDbContext _db;

    public StokTalepleriController(AppDbContext db) => _db = db;

    /// <summary>Çalışanların yöneticiye bildirebileceği depo bazlı kritik stok kayıtları.</summary>
    [HttpGet("kritik-kayitlar")]
    public async Task<ActionResult<List<KritikDepoKaydiDto>>> KritikKayitlar()
    {
        var kayitlar = await KritikStokYardimcisi.KritikDepoKayitlariniGetirAsync(_db);
        return Ok(kayitlar.Select(k => new KritikDepoKaydiDto
        {
            UrunId = k.Urun.Id,
            UrunKodu = k.Urun.UrunKodu,
            UrunAdi = k.Urun.Ad,
            KategoriAdi = k.Urun.Kategori?.Ad ?? "",
            DepoId = k.DepoId,
            DepoAdi = k.DepoAdi,
            DepoKonum = k.DepoKonum,
            MevcutMiktar = k.MevcutMiktar,
            KritikSeviye = k.KritikSeviye
        }).ToList());
    }

    /// <summary>Giriş yapan kullanıcının kendi oluşturduğu son stok talepleri (tarihe göre en yeniden eskiye).</summary>
    [HttpGet("benim")]
    public async Task<ActionResult<List<StokTalebiCevabi>>> BenimTaleplerim()
    {
        var kullaniciId = User.FindFirstValue(ClaimTypes.NameIdentifier);
        var liste = await _db.StokIstekleri
            .AsNoTracking()
            .Include(t => t.Urun)
                .ThenInclude(u => u!.Kategori)
            .Include(t => t.Depo)
            .Include(t => t.TalepSahibi)
            .Where(t => t.TalepSahibiId == kullaniciId)
            .OrderByDescending(t => t.TalepTarihi)
            .ThenByDescending(t => t.Id)
            .Take(20)
            .ToListAsync();

        var onaylananMap = await OnaylananMiktarlariGetirAsync(liste);
        return Ok(liste.Select(t => CevabaDonustur(t, onaylananMap.TryGetValue(t.Id, out var m) ? m : null)).ToList());
    }

    /// <summary>Çalışan (veya yönetici) tarafından kritik stok talebi oluşturur.</summary>
    [HttpPost]
    public async Task<ActionResult<StokTalebiCevabi>> Olustur(StokTalebiOlusturIstegi istek)
    {
        var urun = await _db.Urunler.Include(u => u.Kategori).FirstOrDefaultAsync(u => u.Id == istek.UrunId);
        var depo = await _db.Depolar.FindAsync(istek.DepoId);
        if (urun == null || depo == null)
            return BadRequest(new { mesaj = "Seçilen ürün veya depo bulunamadı." });

        var kullaniciId = User.FindFirstValue(ClaimTypes.NameIdentifier);
        var kullaniciAdi = User.FindFirstValue(ClaimTypes.Name) ?? "";

        var talep = new StokIstegi
        {
            UrunId = urun.Id,
            DepoId = depo.Id,
            Miktar = istek.Miktar,
            Durum = "Beklemede",
            TalepTarihi = DateTime.UtcNow,
            TalepSahibiId = kullaniciId
        };

        _db.StokIstekleri.Add(talep);
        await _db.SaveChangesAsync();

        return Created(string.Empty, new StokTalebiCevabi
        {
            Id = talep.Id,
            UrunId = urun.Id,
            UrunKodu = urun.UrunKodu,
            UrunAdi = urun.Ad,
            KategoriAdi = urun.Kategori?.Ad ?? "",
            DepoId = depo.Id,
            DepoAdi = depo.Ad,
            Miktar = talep.Miktar,
            OnaylananMiktar = null,
            TalepTarihi = talep.TalepTarihi,
            Durum = talep.Durum,
            TalepSahibiAdSoyad = kullaniciAdi
        });
    }

    /// <summary>Tüm stok taleplerini tarihe göre en yeniden eskiye sıralı döndürür.</summary>
    [HttpGet]
    [Authorize(Roles = "Yonetici")]
    public async Task<ActionResult<List<StokTalebiCevabi>>> Listele([FromQuery] string? durum)
    {
        var sorgu = _db.StokIstekleri
            .AsNoTracking()
            .Include(t => t.Urun)
                .ThenInclude(u => u!.Kategori)
            .Include(t => t.Depo)
            .Include(t => t.TalepSahibi)
            .AsQueryable();

        if (durum is "Beklemede" or "Onaylandi" or "Reddedildi")
            sorgu = sorgu.Where(t => t.Durum == durum);

        var liste = await sorgu
            .OrderByDescending(t => t.TalepTarihi)
            .ThenByDescending(t => t.Id)
            .ToListAsync();

        var onaylananMap = await OnaylananMiktarlariGetirAsync(liste);
        return Ok(liste.Select(t => CevabaDonustur(t, onaylananMap.TryGetValue(t.Id, out var m) ? m : null)).ToList());
    }

    [HttpGet("{id:int}")]
    [Authorize(Roles = "Yonetici")]
    public async Task<ActionResult<StokTalebiDetayCevabi>> Detay(int id)
    {
        var talep = await _db.StokIstekleri
            .AsNoTracking()
            .Include(t => t.Urun)
                .ThenInclude(u => u!.Kategori)
            .Include(t => t.Depo)
            .Include(t => t.TalepSahibi)
            .FirstOrDefaultAsync(t => t.Id == id);

        if (talep == null || talep.Urun == null || talep.Depo == null)
            return NotFound(new { mesaj = "Stok talebi bulunamadı." });

        var onaylananMap = await OnaylananMiktarlariGetirAsync([talep]);
        var onaylananMiktar = onaylananMap.TryGetValue(talep.Id, out var m) ? (int?)m : null;

        var tumDurumlar = await KritikStokYardimcisi.UrunDepoDurumlariniGetirAsync(_db, talep.Urun);
        var dtoDurumlar = tumDurumlar.Select(DurumDto).ToList();
        var talepEdilen = dtoDurumlar.FirstOrDefault(d => d.DepoId == talep.DepoId);
        var transferKaynaklari = dtoDurumlar
            .Where(d => d.DepoId != talep.DepoId && d.MevcutMiktar > 0)
            .OrderByDescending(d => d.IhtiyacFazlasi)
            .ThenByDescending(d => d.MevcutMiktar)
            .ToList();

        return Ok(new StokTalebiDetayCevabi
        {
            Talep = CevabaDonustur(talep, onaylananMiktar),
            UrunToplamStok = talep.Urun.MevcutMiktar,
            TalepEdilenDepoDurumu = talepEdilen,
            TumDepoDurumlari = dtoDurumlar,
            TransferKaynakDepolar = transferKaynaklari
        });
    }

    [HttpPost("{id:int}/temin-et")]
    [Authorize(Roles = "Yonetici")]
    public async Task<ActionResult<StokTalebiCevabi>> TeminEt(int id, StokTalebiTeminIstegi istek)
    {
        var talep = await _db.StokIstekleri
            .Include(t => t.Urun)
                .ThenInclude(u => u!.Kategori)
            .Include(t => t.Depo)
            .Include(t => t.TalepSahibi)
            .FirstOrDefaultAsync(t => t.Id == id);

        if (talep == null || talep.Urun == null || talep.Depo == null)
            return NotFound(new { mesaj = "Stok talebi bulunamadı." });

        if (talep.Durum != "Beklemede")
            return BadRequest(new { mesaj = "Bu stok talebi için daha önce işlem yapılmış." });

        var kullaniciId = User.FindFirstValue(ClaimTypes.NameIdentifier);
        var simdi = DateTime.UtcNow;

        if (istek.TeminYontemi == "Transfer")
        {
            if (!istek.KaynakDepoId.HasValue)
                return BadRequest(new { mesaj = "Lütfen ürünün alınacağı kaynak depoyu seçin." });

            if (istek.KaynakDepoId.Value == talep.DepoId)
                return BadRequest(new { mesaj = "Kaynak depo talep edilen depo ile aynı olamaz." });

            var kaynakDepo = await _db.Depolar.FindAsync(istek.KaynakDepoId.Value);
            if (kaynakDepo == null)
                return BadRequest(new { mesaj = "Seçilen kaynak depo bulunamadı." });

            var kaynakStok = Math.Max(0, await _db.StokHareketleri
                .AsNoTracking()
                .Where(h => h.UrunId == talep.UrunId && h.DepoId == kaynakDepo.Id)
                .SumAsync(h => h.HareketTuru == "Cikis" ? -h.Miktar : h.Miktar));

            if (kaynakStok < istek.Miktar)
            {
                return BadRequest(new
                {
                    mesaj = $"\"{kaynakDepo.Ad}\" deposunda yeterli stok yok. Mevcut stok: {kaynakStok} adet."
                });
            }

            var aciklama = $"{kaynakDepo.Ad} → {talep.Depo.Ad} (Talep #{talep.Id})";
            _db.StokHareketleri.AddRange(
                new StokHareketi
                {
                    UrunId = talep.UrunId,
                    DepoId = kaynakDepo.Id,
                    HareketTuru = "Cikis",
                    Miktar = istek.Miktar,
                    Tarih = simdi,
                    KullaniciId = kullaniciId,
                    HareketKategorisi = "Transfer",
                    Aciklama = aciklama
                },
                new StokHareketi
                {
                    UrunId = talep.UrunId,
                    DepoId = talep.DepoId,
                    HareketTuru = "Giris",
                    Miktar = istek.Miktar,
                    Tarih = simdi,
                    KullaniciId = kullaniciId,
                    HareketKategorisi = "Transfer",
                    Aciklama = aciklama
                });

            talep.Durum = "Onaylandi";
            await _db.SaveChangesAsync();
            return Ok(CevabaDonustur(talep, istek.Miktar));
        }

        // Dış ticaretten alım
        talep.Urun.MevcutMiktar += istek.Miktar;
        _db.StokHareketleri.Add(new StokHareketi
        {
            UrunId = talep.UrunId,
            DepoId = talep.DepoId,
            HareketTuru = "Giris",
            Miktar = istek.Miktar,
            Tarih = simdi,
            KullaniciId = kullaniciId,
            HareketKategorisi = "DisTicaret",
            Aciklama = $"Dış ticaretten alım (Talep #{talep.Id})"
        });

        talep.Durum = "Onaylandi";
        await _db.SaveChangesAsync();
        return Ok(CevabaDonustur(talep, istek.Miktar));
    }

    [HttpPost("{id:int}/reddet")]
    [Authorize(Roles = "Yonetici")]
    public async Task<ActionResult<StokTalebiCevabi>> Reddet(int id)
    {
        var talep = await _db.StokIstekleri
            .Include(t => t.Urun)
                .ThenInclude(u => u!.Kategori)
            .Include(t => t.Depo)
            .Include(t => t.TalepSahibi)
            .FirstOrDefaultAsync(t => t.Id == id);

        if (talep == null)
            return NotFound(new { mesaj = "Stok talebi bulunamadı." });

        if (talep.Durum != "Beklemede")
            return BadRequest(new { mesaj = "Bu stok talebi için daha önce işlem yapılmış." });

        talep.Durum = "Reddedildi";
        await _db.SaveChangesAsync();

        return Ok(CevabaDonustur(talep, null));
    }

    /// <summary>
    /// Onaylanan stok taleplerinde gerçekte kaç adet temin edildiğini (kısmi onay dahil)
    /// ilişkili "(Talep #ID)" giriş hareketlerinden hesaplar.
    /// </summary>
    private async Task<Dictionary<int, int>> OnaylananMiktarlariGetirAsync(IEnumerable<StokIstegi> talepler)
    {
        var onaylananlar = talepler.Where(t => t.Durum == "Onaylandi").ToList();
        var sonuc = new Dictionary<int, int>();
        if (onaylananlar.Count == 0)
            return sonuc;

        var urunIdleri = onaylananlar.Select(t => t.UrunId).Distinct().ToList();
        var hareketler = await _db.StokHareketleri
            .AsNoTracking()
            .Where(h =>
                h.HareketTuru == "Giris" &&
                urunIdleri.Contains(h.UrunId) &&
                h.Aciklama != null &&
                h.Aciklama.Contains("(Talep #"))
            .Select(h => new { h.Miktar, h.Aciklama })
            .ToListAsync();

        var hareketToplamlari = new Dictionary<int, int>();
        foreach (var h in hareketler)
        {
            if (string.IsNullOrEmpty(h.Aciklama)) continue;
            var eslesme = TalepIdDeseni.Match(h.Aciklama);
            if (eslesme.Success && int.TryParse(eslesme.Groups[1].Value, out var talepId))
            {
                hareketToplamlari[talepId] = hareketToplamlari.GetValueOrDefault(talepId) + h.Miktar;
            }
        }

        foreach (var t in onaylananlar)
        {
            // İlişkili "(Talep #ID)" hareketi varsa gerçek temin edilen miktarı, yoksa (eski hızlı onaylar) talep miktarını kullan.
            sonuc[t.Id] = hareketToplamlari.TryGetValue(t.Id, out var teminEdilen) && teminEdilen > 0
                ? teminEdilen
                : t.Miktar;
        }

        return sonuc;
    }

    private static StokTalebiCevabi CevabaDonustur(StokIstegi t, int? onaylananMiktar) => new()
    {
        Id = t.Id,
        UrunId = t.UrunId,
        UrunKodu = t.Urun?.UrunKodu ?? "",
        UrunAdi = t.Urun?.Ad ?? "",
        KategoriAdi = t.Urun?.Kategori?.Ad ?? "",
        DepoId = t.DepoId,
        DepoAdi = t.Depo?.Ad ?? "",
        Miktar = t.Miktar,
        OnaylananMiktar = onaylananMiktar,
        TalepTarihi = t.TalepTarihi,
        Durum = t.Durum,
        TalepSahibiAdSoyad = t.TalepSahibi == null
            ? ""
            : (!string.IsNullOrWhiteSpace(t.TalepSahibi.AdSoyad)
                ? t.TalepSahibi.AdSoyad
                : (t.TalepSahibi.Email ?? ""))
    };

    private static DepoStokDurumuDto DurumDto(KritikStokYardimcisi.DepoStokDurumu d) => new()
    {
        DepoId = d.DepoId,
        DepoAdi = d.DepoAdi,
        DepoKonum = d.DepoKonum,
        MevcutMiktar = d.MevcutMiktar,
        KritikSeviye = d.KritikSeviye,
        KritikMi = d.KritikMi,
        IhtiyacFazlasi = d.IhtiyacFazlasi
    };
}
