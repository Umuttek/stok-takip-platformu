using System.ComponentModel.DataAnnotations;

namespace StokTakip.Api.Dtos;

public class KayitTalebiOlusturIstegi
{
    [Required(ErrorMessage = "Ad soyad zorunludur.")]
    [StringLength(100, MinimumLength = 2, ErrorMessage = "Ad soyad 2-100 karakter arasında olmalıdır.")]
    public string AdSoyad { get; set; } = string.Empty;

    [Required(ErrorMessage = "İletişim numarası zorunludur.")]
    [StringLength(30, MinimumLength = 7, ErrorMessage = "Geçerli bir iletişim numarası girin.")]
    [RegularExpression(@"^[0-9+\-\s()]{7,30}$", ErrorMessage = "Geçerli bir iletişim numarası girin.")]
    public string IletisimNumarasi { get; set; } = string.Empty;

    [Required(ErrorMessage = "E-posta adresi zorunludur.")]
    [EmailAddress(ErrorMessage = "Geçerli bir e-posta adresi girin.")]
    [StringLength(150)]
    public string Eposta { get; set; } = string.Empty;
}

public class KayitTalebiCevabi
{
    public int Id { get; set; }
    public string AdSoyad { get; set; } = string.Empty;
    public string IletisimNumarasi { get; set; } = string.Empty;
    public string Eposta { get; set; } = string.Empty;
    public string Durum { get; set; } = "Beklemede";
    public DateTime TalepTarihi { get; set; }
    public string? OlusturulanKullaniciAdi { get; set; }
    public string? OlusturulanVarsayilanSifre { get; set; }
    public DateTime? IslemTarihi { get; set; }
}
