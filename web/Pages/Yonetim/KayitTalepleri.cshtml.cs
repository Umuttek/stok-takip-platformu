using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;

namespace StokTakip.Pages.Yonetim;

[Authorize(Roles = "Yonetici")]
public class KayitTalepleriModel : PageModel
{
    public IActionResult OnGet(string? durum) =>
        RedirectToPage("/Yonetim/Talepler", new { sekme = "kayit", durum });
}
