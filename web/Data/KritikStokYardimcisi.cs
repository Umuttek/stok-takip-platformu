using Microsoft.EntityFrameworkCore;
using StokTakip.Models;

namespace StokTakip.Data;

/// <summary>
/// Depo bazlı net stok, kritik stok seviyesi ve ihtiyaç fazlası hesaplamaları için merkezi yardımcı.
/// </summary>
public static class KritikStokYardimcisi
{
    public record DepoStokDurumu(
        int UrunId,
        int DepoId,
        string DepoAdi,
        string? DepoKonum,
        int MevcutMiktar,
        int KritikSeviye,
        bool KritikMi,
        int IhtiyacFazlasi);

    public record KritikKayit(
        Urun Urun,
        int DepoId,
        string DepoAdi,
        string? DepoKonum,
        int MevcutMiktar,
        int KritikSeviye);

    /// <summary>
    /// Tek bir ürün için sistemdeki tüm depoların net stok, kritik eşik ve ihtiyaç fazlası durumlarını döndürür.
    /// </summary>
    public static async Task<List<DepoStokDurumu>> UrunDepoDurumlariniGetirAsync(AppDbContext db, Urun urun)
    {
        var depolar = await db.Depolar.AsNoTracking().OrderBy(d => d.Ad).ToListAsync();
        var hareketler = await db.StokHareketleri
            .AsNoTracking()
            .Where(h => h.UrunId == urun.Id)
            .ToListAsync();
        var kritikler = await db.UrunDepoKritikleri
            .AsNoTracking()
            .Where(k => k.UrunId == urun.Id)
            .ToListAsync();

        return Hesapla(urun, depolar, hareketler, kritikler);
    }

    /// <summary>
    /// Verilen ürünler için tüm (Ürün, Depo) durumlarını topluca tek sorgu setiyle hesaplar.
    /// </summary>
    public static async Task<Dictionary<int, List<DepoStokDurumu>>> TumUrunDepoDurumlariniGetirAsync(
        AppDbContext db,
        List<Urun> urunler)
    {
        if (urunler.Count == 0)
            return new Dictionary<int, List<DepoStokDurumu>>();

        var urunIdleri = urunler.Select(u => u.Id).ToList();
        var depolar = await db.Depolar.AsNoTracking().OrderBy(d => d.Ad).ToListAsync();
        var hareketler = await db.StokHareketleri
            .AsNoTracking()
            .Where(h => urunIdleri.Contains(h.UrunId))
            .ToListAsync();
        var kritikler = await db.UrunDepoKritikleri
            .AsNoTracking()
            .Where(k => urunIdleri.Contains(k.UrunId))
            .ToListAsync();

        var hareketGruplari = hareketler.GroupBy(h => h.UrunId).ToDictionary(g => g.Key, g => g.ToList());
        var kritikGruplari = kritikler.GroupBy(k => k.UrunId).ToDictionary(g => g.Key, g => g.ToList());

        var sonuc = new Dictionary<int, List<DepoStokDurumu>>();
        foreach (var urun in urunler)
        {
            var uHareketler = hareketGruplari.TryGetValue(urun.Id, out var hl) ? hl : new List<StokHareketi>();
            var uKritikler = kritikGruplari.TryGetValue(urun.Id, out var kl) ? kl : new List<UrunDepoKritik>();
            sonuc[urun.Id] = Hesapla(urun, depolar, uHareketler, uKritikler);
        }

        return sonuc;
    }

    /// <summary>
    /// Herhangi bir depoda kritik stok seviyesinde olan tüm (Ürün, Depo) kayıtlarını döndürür.
    /// </summary>
    public static async Task<List<KritikKayit>> KritikDepoKayitlariniGetirAsync(AppDbContext db)
    {
        var urunler = await db.Urunler
            .AsNoTracking()
            .Include(u => u.Kategori)
            .OrderBy(u => u.Ad)
            .ToListAsync();

        var durumlar = await TumUrunDepoDurumlariniGetirAsync(db, urunler);
        var urunMap = urunler.ToDictionary(u => u.Id);

        var liste = new List<KritikKayit>();
        foreach (var kvp in durumlar)
        {
            var urun = urunMap[kvp.Key];
            foreach (var d in kvp.Value.Where(x => x.KritikMi))
            {
                liste.Add(new KritikKayit(urun, d.DepoId, d.DepoAdi, d.DepoKonum, d.MevcutMiktar, d.KritikSeviye));
            }
        }

        return liste
            .OrderBy(x => x.MevcutMiktar - x.KritikSeviye)
            .ThenBy(x => x.Urun.Ad)
            .ThenBy(x => x.DepoAdi)
            .ToList();
    }

    /// <summary>
    /// Bir ürünün belirli bir depodaki etkin kritik stok eşiğini döndürür.
    /// </summary>
    public static async Task<int> DepoKritikEsigiGetirAsync(AppDbContext db, Urun urun, int depoId)
    {
        var kayit = await db.UrunDepoKritikleri
            .AsNoTracking()
            .FirstOrDefaultAsync(k => k.UrunId == urun.Id && k.DepoId == depoId);

        if (kayit != null)
            return kayit.KritikStokSeviyesi;

        var baskaDepoKaydiVarMi = await db.UrunDepoKritikleri
            .AsNoTracking()
            .AnyAsync(k => k.UrunId == urun.Id);

        if (baskaDepoKaydiVarMi)
            return 0;

        // Henüz depo bazlı eşik girilmemiş eski ürünlerde, ürünün hareketi bulunan depo ürünün genel eşiğini devralır.
        var hareketVarMi = await db.StokHareketleri
            .AsNoTracking()
            .AnyAsync(h => h.UrunId == urun.Id && h.DepoId == depoId);

        return hareketVarMi ? urun.KritikStokSeviyesi : 0;
    }

    private static List<DepoStokDurumu> Hesapla(
        Urun urun,
        List<Depo> depolar,
        List<StokHareketi> urunHareketleri,
        List<UrunDepoKritik> urunKritikleri)
    {
        var kritikMap = urunKritikleri.ToDictionary(k => k.DepoId, k => k.KritikStokSeviyesi);
        var ozelTanimVar = kritikMap.Count > 0;

        var depoHareketSeti = urunHareketleri.Select(h => h.DepoId).ToHashSet();
        var depoMiktarMap = urunHareketleri
            .GroupBy(h => h.DepoId)
            .ToDictionary(
                g => g.Key,
                g => Math.Max(0, g.Sum(x => x.HareketTuru == "Cikis" ? -x.Miktar : x.Miktar)));

        return depolar
            .Select(d =>
            {
                var miktar = depoMiktarMap.TryGetValue(d.Id, out var m) ? m : 0;
                int kritikEsik;
                if (kritikMap.TryGetValue(d.Id, out var k))
                    kritikEsik = k;
                else if (ozelTanimVar)
                    kritikEsik = 0;
                else
                    kritikEsik = depoHareketSeti.Contains(d.Id) ? urun.KritikStokSeviyesi : 0;

                var kritikMi = kritikEsik > 0 && miktar <= kritikEsik;
                var fazla = Math.Max(0, miktar - kritikEsik);

                return new DepoStokDurumu(
                    urun.Id,
                    d.Id,
                    d.Ad,
                    d.Konum,
                    miktar,
                    kritikEsik,
                    kritikMi,
                    fazla);
            })
            .OrderByDescending(x => x.MevcutMiktar)
            .ThenBy(x => x.DepoAdi)
            .ToList();
    }
}
