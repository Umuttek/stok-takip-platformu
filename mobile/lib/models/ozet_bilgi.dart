class OzetBilgi {
  final int kategoriSayisi;
  final int urunCesidi;
  final int toplamStok;
  final int kritikStokUrunSayisi;
  final int bekleyenKayitTalebiSayisi;
  final int bekleyenStokTalebiSayisi;

  const OzetBilgi({
    this.kategoriSayisi = 0,
    required this.urunCesidi,
    required this.toplamStok,
    required this.kritikStokUrunSayisi,
    this.bekleyenKayitTalebiSayisi = 0,
    this.bekleyenStokTalebiSayisi = 0,
  });

  int get toplamBekleyenTalepSayisi =>
      bekleyenKayitTalebiSayisi + bekleyenStokTalebiSayisi;

  factory OzetBilgi.fromJson(Map<String, dynamic> json) => OzetBilgi(
        kategoriSayisi: (json['kategoriSayisi'] as num?)?.toInt() ?? 0,
        urunCesidi: (json['urunCesidi'] as num?)?.toInt() ?? 0,
        toplamStok: (json['toplamStok'] as num?)?.toInt() ?? 0,
        kritikStokUrunSayisi:
            (json['kritikStokUrunSayisi'] as num?)?.toInt() ?? 0,
        bekleyenKayitTalebiSayisi:
            (json['bekleyenKayitTalebiSayisi'] as num?)?.toInt() ?? 0,
        bekleyenStokTalebiSayisi:
            (json['bekleyenStokTalebiSayisi'] as num?)?.toInt() ?? 0,
      );
}
