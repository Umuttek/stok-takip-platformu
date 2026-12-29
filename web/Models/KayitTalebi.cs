using System.ComponentModel.DataAnnotations;

namespace StokTakip.Models;

public class KayitTalebi
{
    public int Id { get; set; }

    [Required(ErrorMessage = "Ad soyad zorunludur.")]
    [StringLength(100, MinimumLength = 2, ErrorMessage = "Ad soyad {2}-{1} karakter arasında olmalıdır.")]
    [Display(Name = "Ad Soyad")]
    public string AdSoyad { get; set; } = string.Empty;

    [Required(ErrorMessage = "İletişim numarası zorunludur.")]
    [StringLength(30, MinimumLength = 7, ErrorMessage = "Geçerli bir iletişim numarası girin.")]
    [Display(Name = "İletişim Numarası")]
    public string IletisimNumarasi { get; set; } = string.Empty;

    [Required(ErrorMessage = "E-posta adresi zorunludur.")]
    [EmailAddress(ErrorMessage = "Geçerli bir e-posta adresi girin.")]
    [StringLength(150)]
    [Display(Name = "E-posta Adresi")]
    public string Eposta { get; set; } = string.Empty;

    /// <summary>"Beklemede", "Onaylandi", "Reddedildi"</summary>
    [StringLength(30)]
    public string Durum { get; set; } = "Beklemede";

    public DateTime TalepTarihi { get; set; } = DateTime.UtcNow;

    [StringLength(150)]
    public string? OlusturulanKullaniciAdi { get; set; }

    [StringLength(100)]
    public string? OlusturulanVarsayilanSifre { get; set; }

    public DateTime? IslemTarihi { get; set; }
}
