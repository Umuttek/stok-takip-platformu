using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using StokTakip.Data;

namespace StokTakip.Api.Controllers;

[ApiController]
[Route("api/ozet")]
[Authorize]
public class OzetController : ControllerBase
{
    private readonly AppDbContext _db;

    public OzetController(AppDbContext db) => _db = db;

    /// <summary>Ana sayfa istatistikleri (web projesiyle uyumlu depo bazlı kritik stok ve bekleyen talepler).</summary>
    [HttpGet]
    public async Task<IActionResult> Getir()
    {
        var kategoriSayisi = await _db.Kategoriler.CountAsync();
        var urunCesidi = await _db.Urunler.CountAsync();
        var toplamStok = await _db.Urunler.SumAsync(u => (long?)u.MevcutMiktar) ?? 0;

        var kritikKayitlar = await KritikStokYardimcisi.KritikDepoKayitlariniGetirAsync(_db);
        var kritikSayisi = kritikKayitlar.Select(k => k.Urun.Id).Distinct().Count();

        var bekleyenKayitTalebiSayisi = 0;
        var bekleyenStokTalebiSayisi = 0;

        if (User.IsInRole("Yonetici"))
        {
            bekleyenKayitTalebiSayisi = await _db.KayitTalepleri.CountAsync(t => t.Durum == "Beklemede");
            bekleyenStokTalebiSayisi = await _db.StokIstekleri.CountAsync(t => t.Durum == "Beklemede");
        }

        return Ok(new
        {
            kategoriSayisi,
            urunCesidi,
            toplamStok,
            kritikStokUrunSayisi = kritikSayisi,
            bekleyenKayitTalebiSayisi,
            bekleyenStokTalebiSayisi
        });
    }
}
