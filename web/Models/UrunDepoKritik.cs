using System.ComponentModel.DataAnnotations;
using Microsoft.EntityFrameworkCore;

namespace StokTakip.Models;

[Index(nameof(UrunId), nameof(DepoId), IsUnique = true)]
public class UrunDepoKritik
{
    public int Id { get; set; }

    public int UrunId { get; set; }
    public Urun? Urun { get; set; }

    public int DepoId { get; set; }
    public Depo? Depo { get; set; }

    [Range(0, 1_000_000, ErrorMessage = "Kritik stok seviyesi {1} ile {2} arasında olmalıdır.")]
    [Display(Name = "Kritik Stok Seviyesi")]
    public int KritikStokSeviyesi { get; set; }
}
