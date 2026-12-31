using System.ComponentModel.DataAnnotations;

namespace StokTakip.Api.Dtos;

public class StokTalebiOlusturIstegi
{
    [Range(1, int.MaxValue, ErrorMessage = "Lütfen bir ürün seçin.")]
    public int UrunId { get; set; }

    [Range(1, int.MaxValue, ErrorMessage = "Lütfen bir depo seçin.")]
    public int DepoId { get; set; }

    [Range(1, 100000, ErrorMessage = "Talep adedi 1 ile 100.000 arasında olmalıdır.")]
    public int Miktar { get; set; }
}

public class StokTalebiTeminIstegi
{
    /// <summary>"DisTicaret" veya "Transfer"</summary>
    [Required(ErrorMessage = "Temin yöntemi zorunludur.")]
    [RegularExpression("^(DisTicaret|Transfer)$", ErrorMessage = "Temin yöntemi 'DisTicaret' veya 'Transfer' olmalıdır.")]
    public string TeminYontemi { get; set; } = "DisTicaret";

    public int? KaynakDepoId { get; set; }

    [Range(1, 100000, ErrorMessage = "Miktar 1 ile 100.000 arasında olmalıdır.")]
    public int Miktar { get; set; }
}

public class StokTalebiCevabi
{
    public int Id { get; set; }
    public int UrunId { get; set; }
    public string UrunKodu { get; set; } = string.Empty;
    public string UrunAdi { get; set; } = string.Empty;
    public string KategoriAdi { get; set; } = string.Empty;
    public int DepoId { get; set; }
    public string DepoAdi { get; set; } = string.Empty;
    public int Miktar { get; set; }
    public int? OnaylananMiktar { get; set; }
    public DateTime TalepTarihi { get; set; }
    public string Durum { get; set; } = "Beklemede";
    public string TalepSahibiAdSoyad { get; set; } = string.Empty;
}

public class DepoStokDurumuDto
{
    public int DepoId { get; set; }
    public string DepoAdi { get; set; } = string.Empty;
    public string? DepoKonum { get; set; }
    public int MevcutMiktar { get; set; }
    public int KritikSeviye { get; set; }
    public bool KritikMi { get; set; }
    public int IhtiyacFazlasi { get; set; }
}

public class StokTalebiDetayCevabi
{
    public StokTalebiCevabi Talep { get; set; } = new();
    public int UrunToplamStok { get; set; }
    public DepoStokDurumuDto? TalepEdilenDepoDurumu { get; set; }
    public List<DepoStokDurumuDto> TumDepoDurumlari { get; set; } = new();
    public List<DepoStokDurumuDto> TransferKaynakDepolar { get; set; } = new();
}

public class KritikDepoKaydiDto
{
    public int UrunId { get; set; }
    public string UrunKodu { get; set; } = string.Empty;
    public string UrunAdi { get; set; } = string.Empty;
    public string KategoriAdi { get; set; } = string.Empty;
    public int DepoId { get; set; }
    public string DepoAdi { get; set; } = string.Empty;
    public string? DepoKonum { get; set; }
    public int MevcutMiktar { get; set; }
    public int KritikSeviye { get; set; }
}
