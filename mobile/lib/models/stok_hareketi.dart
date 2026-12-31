class StokHareketi {
  final int id;
  final int urunId;
  final String urunKodu;
  final String urunAdi;
  final int depoId;
  final String depoAdi;
  final String hareketTuru;
  final int miktar;
  final DateTime tarih;
  final String kullaniciAdSoyad;
  final String? hareketKategorisi;
  final String? aciklama;
  final bool depoKritikMi;
  final int? kalanDepoMiktari;
  final int? depoKritikSeviyesi;

  const StokHareketi({
    required this.id,
    required this.urunId,
    required this.urunKodu,
    required this.urunAdi,
    required this.depoId,
    required this.depoAdi,
    required this.hareketTuru,
    required this.miktar,
    required this.tarih,
    required this.kullaniciAdSoyad,
    this.hareketKategorisi,
    this.aciklama,
    this.depoKritikMi = false,
    this.kalanDepoMiktari,
    this.depoKritikSeviyesi,
  });

  bool get girisMi => hareketTuru == 'Giris';
  bool get transferMi => hareketKategorisi == 'Transfer';
  bool get disTicaretMi => hareketKategorisi == 'DisTicaret';
  bool get satisMi => hareketKategorisi == 'Satis';

  String? get kategoriEtiketi {
    switch (hareketKategorisi) {
      case 'Transfer':
        return 'Transfer';
      case 'DisTicaret':
        return 'Dış Ticaret';
      case 'Satis':
        return 'Satış';
      default:
        return null;
    }
  }

  factory StokHareketi.fromJson(Map<String, dynamic> json) => StokHareketi(
        id: (json['id'] as num).toInt(),
        urunId: (json['urunId'] as num).toInt(),
        urunKodu: (json['urunKodu'] ?? '') as String,
        urunAdi: (json['urunAdi'] ?? '') as String,
        depoId: (json['depoId'] as num).toInt(),
        depoAdi: (json['depoAdi'] ?? '') as String,
        hareketTuru: (json['hareketTuru'] ?? 'Giris') as String,
        miktar: (json['miktar'] as num).toInt(),
        tarih: DateTime.tryParse(json['tarih'] as String? ?? '')?.toLocal() ??
            DateTime.now(),
        kullaniciAdSoyad: (json['kullaniciAdSoyad'] ?? '') as String,
        hareketKategorisi: json['hareketKategorisi'] as String?,
        aciklama: json['aciklama'] as String?,
        depoKritikMi: (json['depoKritikMi'] as bool?) ?? false,
        kalanDepoMiktari: (json['kalanDepoMiktari'] as num?)?.toInt(),
        depoKritikSeviyesi: (json['depoKritikSeviyesi'] as num?)?.toInt(),
      );
}
