using System.Text;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using StokTakip.Api.Dtos;
using StokTakip.Data;
using StokTakip.Models;

namespace StokTakip.Api.Controllers;

[ApiController]
[Route("api/kayit-talepleri")]
public class KayitTalepleriController : ControllerBase
{
    private readonly AppDbContext _db;
    private readonly UserManager<Kullanici> _userManager;

    public KayitTalepleriController(AppDbContext db, UserManager<Kullanici> userManager)
    {
        _db = db;
        _userManager = userManager;
    }

    /// <summary>Giriş ekranından herkesin gönderebileceği yeni kullanıcı kayıt talebi.</summary>
    [HttpPost]
    [AllowAnonymous]
    public async Task<ActionResult<KayitTalebiCevabi>> Olustur(KayitTalebiOlusturIstegi istek)
    {
        var eposta = istek.Eposta.Trim();
        var adSoyad = istek.AdSoyad.Trim();
        var telefon = istek.IletisimNumarasi.Trim();

        var bekleyenVarMi = await _db.KayitTalepleri
            .AsNoTracking()
            .AnyAsync(t => t.Durum == "Beklemede" && t.Eposta.ToLower() == eposta.ToLower());

        if (bekleyenVarMi)
        {
            return Conflict(new
            {
                mesaj = "Bu e-posta adresiyle bekleyen bir kayıt talebi zaten bulunuyor."
            });
        }

        var talep = new KayitTalebi
        {
            AdSoyad = adSoyad,
            IletisimNumarasi = telefon,
            Eposta = eposta,
            Durum = "Beklemede",
            TalepTarihi = DateTime.UtcNow
        };

        _db.KayitTalepleri.Add(talep);
        await _db.SaveChangesAsync();

        return Created(string.Empty, CevabaDonustur(talep));
    }

    [HttpGet]
    [Authorize(Roles = "Yonetici")]
    public async Task<ActionResult<List<KayitTalebiCevabi>>> Listele([FromQuery] string? durum)
    {
        var sorgu = _db.KayitTalepleri.AsNoTracking().AsQueryable();
        if (durum is "Beklemede" or "Onaylandi" or "Reddedildi")
        {
            sorgu = sorgu.Where(t => t.Durum == durum);
        }

        var liste = await sorgu
            .OrderByDescending(t => t.TalepTarihi)
            .ThenByDescending(t => t.Id)
            .ToListAsync();

        return Ok(liste.Select(CevabaDonustur).ToList());
    }

    [HttpPost("{id:int}/onayla")]
    [Authorize(Roles = "Yonetici")]
    public async Task<ActionResult<KayitTalebiCevabi>> Onayla(int id)
    {
        var talep = await _db.KayitTalepleri.FindAsync(id);
        if (talep == null)
            return NotFound(new { mesaj = "Kayıt talebi bulunamadı." });

        if (talep.Durum != "Beklemede")
            return BadRequest(new { mesaj = "Bu kayıt talebi için daha önce işlem yapılmış." });

        var temelOnEk = KullaniciAdiOnEkiUret(talep.AdSoyad);
        var kullaniciOnEki = temelOnEk;
        var kullaniciAdi = $"{kullaniciOnEki}@stoktakip.com";
        var sayac = 2;

        while (await _userManager.FindByEmailAsync(kullaniciAdi) != null ||
               await _userManager.FindByNameAsync(kullaniciAdi) != null)
        {
            kullaniciOnEki = $"{temelOnEk}{sayac}";
            kullaniciAdi = $"{kullaniciOnEki}@stoktakip.com";
            sayac++;
        }

        var varsayilanSifre = $"{kullaniciOnEki}123";
        if (varsayilanSifre.Length < 6)
            varsayilanSifre = varsayilanSifre.PadRight(6, '0');

        var yeniKullanici = new Kullanici
        {
            UserName = kullaniciAdi,
            Email = kullaniciAdi,
            AdSoyad = talep.AdSoyad,
            PhoneNumber = talep.IletisimNumarasi,
            EmailConfirmed = true
        };

        var sonuc = await _userManager.CreateAsync(yeniKullanici, varsayilanSifre);
        if (!sonuc.Succeeded)
        {
            return BadRequest(new
            {
                mesaj = "Hesap oluşturulamadı: " + string.Join(" ", sonuc.Errors.Select(e => e.Description))
            });
        }

        await _userManager.AddToRoleAsync(yeniKullanici, "Calisan");

        talep.Durum = "Onaylandi";
        talep.OlusturulanKullaniciAdi = kullaniciAdi;
        talep.OlusturulanVarsayilanSifre = varsayilanSifre;
        talep.IslemTarihi = DateTime.UtcNow;
        await _db.SaveChangesAsync();

        return Ok(CevabaDonustur(talep));
    }

    [HttpPost("{id:int}/reddet")]
    [Authorize(Roles = "Yonetici")]
    public async Task<ActionResult<KayitTalebiCevabi>> Reddet(int id)
    {
        var talep = await _db.KayitTalepleri.FindAsync(id);
        if (talep == null)
            return NotFound(new { mesaj = "Kayıt talebi bulunamadı." });

        if (talep.Durum != "Beklemede")
            return BadRequest(new { mesaj = "Bu kayıt talebi için daha önce işlem yapılmış." });

        talep.Durum = "Reddedildi";
        talep.IslemTarihi = DateTime.UtcNow;
        await _db.SaveChangesAsync();

        return Ok(CevabaDonustur(talep));
    }

    private static KayitTalebiCevabi CevabaDonustur(KayitTalebi t) => new()
    {
        Id = t.Id,
        AdSoyad = t.AdSoyad,
        IletisimNumarasi = t.IletisimNumarasi,
        Eposta = t.Eposta,
        Durum = t.Durum,
        TalepTarihi = t.TalepTarihi,
        OlusturulanKullaniciAdi = t.OlusturulanKullaniciAdi,
        OlusturulanVarsayilanSifre = t.OlusturulanVarsayilanSifre,
        IslemTarihi = t.IslemTarihi
    };

    private static string KullaniciAdiOnEkiUret(string adSoyad)
    {
        var sb = new StringBuilder();
        foreach (var ch in adSoyad.Trim())
        {
            var donusturulmus = ch switch
            {
                'Ç' or 'ç' => 'c',
                'Ğ' or 'ğ' => 'g',
                'İ' or 'I' or 'ı' => 'i',
                'Ö' or 'ö' => 'o',
                'Ş' or 'ş' => 's',
                'Ü' or 'ü' => 'u',
                _ => char.ToLowerInvariant(ch)
            };

            if ((donusturulmus >= 'a' && donusturulmus <= 'z') ||
                (donusturulmus >= '0' && donusturulmus <= '9'))
            {
                sb.Append(donusturulmus);
            }
        }

        var sonuc = sb.ToString();
        if (string.IsNullOrEmpty(sonuc) || !sonuc.Any(c => c >= 'a' && c <= 'z'))
            return "kullanici";

        return sonuc;
    }
}
