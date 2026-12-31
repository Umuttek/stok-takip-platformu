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

    [Range(0, 1_000_000)]
    public int KritikStokSeviyesi { get; set; }
}
