class StokTalebi {
  final int id;
  final int urunId;
  final String urunKodu;
  final String urunAdi;
  final String kategoriAdi;
  final int depoId;
  final String depoAdi;
  final int miktar;
  final int? onaylananMiktar;
  final DateTime talepTarihi;
  final String durum;
  final String talepSahibiAdSoyad;

  const StokTalebi({
    required this.id,
    required this.urunId,
    required this.urunKodu,
    required this.urunAdi,
    required this.kategoriAdi,
    required this.depoId,
    required this.depoAdi,
    required this.miktar,
    this.onaylananMiktar,
    required this.talepTarihi,
    required this.durum,
    required this.talepSahibiAdSoyad,
  });

  bool get beklemedeMi => durum == 'Beklemede';
  bool get onaylandiMi => durum == 'Onaylandi';
  bool get reddedildiMi => durum == 'Reddedildi';
  bool get kismiOnaylandiMi =>
      onaylandiMi && onaylananMiktar != null && onaylananMiktar! < miktar;

  String get durumMetni {
    if (kismiOnaylandiMi) return 'Kısmi Onaylandı';
    switch (durum) {
      case 'Onaylandi':
        return 'Onaylandı';
      case 'Reddedildi':
        return 'Reddedildi';
      default:
        return 'Beklemede';
    }
  }

  String get kabulOzeti {
    if (!onaylandiMi || onaylananMiktar == null) {
      return 'Talep: $miktar adet';
    }
    return 'Talep: $miktar adet • Kabul Edilen: $onaylananMiktar adet';
  }

  factory StokTalebi.fromJson(Map<String, dynamic> json) => StokTalebi(
        id: (json['id'] as num).toInt(),
        urunId: (json['urunId'] as num).toInt(),
        urunKodu: (json['urunKodu'] ?? '') as String,
        urunAdi: (json['urunAdi'] ?? '') as String,
        kategoriAdi: (json['kategoriAdi'] ?? '') as String,
        depoId: (json['depoId'] as num).toInt(),
        depoAdi: (json['depoAdi'] ?? '') as String,
        miktar: (json['miktar'] as num).toInt(),
        onaylananMiktar: (json['onaylananMiktar'] as num?)?.toInt(),
        talepTarihi:
            DateTime.tryParse(json['talepTarihi'] as String? ?? '')
                    ?.toLocal() ??
                DateTime.now(),
        durum: (json['durum'] ?? 'Beklemede') as String,
        talepSahibiAdSoyad: (json['talepSahibiAdSoyad'] ?? '') as String,
      );
}

class DepoStokDurumu {
  final int depoId;
  final String depoAdi;
  final String? depoKonum;
  final int mevcutMiktar;
  final int kritikSeviye;
  final bool kritikMi;
  final int ihtiyacFazlasi;

  const DepoStokDurumu({
    required this.depoId,
    required this.depoAdi,
    this.depoKonum,
    required this.mevcutMiktar,
    required this.kritikSeviye,
    required this.kritikMi,
    required this.ihtiyacFazlasi,
  });

  factory DepoStokDurumu.fromJson(Map<String, dynamic> json) => DepoStokDurumu(
        depoId: (json['depoId'] as num).toInt(),
        depoAdi: (json['depoAdi'] ?? '') as String,
        depoKonum: json['depoKonum'] as String?,
        mevcutMiktar: (json['mevcutMiktar'] as num).toInt(),
        kritikSeviye: (json['kritikSeviye'] as num).toInt(),
        kritikMi: (json['kritikMi'] as bool?) ?? false,
        ihtiyacFazlasi: (json['ihtiyacFazlasi'] as num).toInt(),
      );
}

class StokTalebiDetay {
  final StokTalebi talep;
  final int urunToplamStok;
  final DepoStokDurumu? talepEdilenDepoDurumu;
  final List<DepoStokDurumu> tumDepoDurumlari;
  final List<DepoStokDurumu> transferKaynakDepolar;

  const StokTalebiDetay({
    required this.talep,
    required this.urunToplamStok,
    this.talepEdilenDepoDurumu,
    required this.tumDepoDurumlari,
    required this.transferKaynakDepolar,
  });

  factory StokTalebiDetay.fromJson(Map<String, dynamic> json) =>
      StokTalebiDetay(
        talep: StokTalebi.fromJson(json['talep'] as Map<String, dynamic>),
        urunToplamStok: (json['urunToplamStok'] as num?)?.toInt() ?? 0,
        talepEdilenDepoDurumu: json['talepEdilenDepoDurumu'] != null
            ? DepoStokDurumu.fromJson(
                json['talepEdilenDepoDurumu'] as Map<String, dynamic>)
            : null,
        tumDepoDurumlari: (json['tumDepoDurumlari'] as List<dynamic>? ?? [])
            .map((e) => DepoStokDurumu.fromJson(e as Map<String, dynamic>))
            .toList(),
        transferKaynakDepolar:
            (json['transferKaynakDepolar'] as List<dynamic>? ?? [])
                .map((e) => DepoStokDurumu.fromJson(e as Map<String, dynamic>))
                .toList(),
      );
}

class KritikDepoKaydi {
  final int urunId;
  final String urunKodu;
  final String urunAdi;
  final String kategoriAdi;
  final int depoId;
  final String depoAdi;
  final String? depoKonum;
  final int mevcutMiktar;
  final int kritikSeviye;

  const KritikDepoKaydi({
    required this.urunId,
    required this.urunKodu,
    required this.urunAdi,
    required this.kategoriAdi,
    required this.depoId,
    required this.depoAdi,
    this.depoKonum,
    required this.mevcutMiktar,
    required this.kritikSeviye,
  });

  factory KritikDepoKaydi.fromJson(Map<String, dynamic> json) =>
      KritikDepoKaydi(
        urunId: (json['urunId'] as num).toInt(),
        urunKodu: (json['urunKodu'] ?? '') as String,
        urunAdi: (json['urunAdi'] ?? '') as String,
        kategoriAdi: (json['kategoriAdi'] ?? '') as String,
        depoId: (json['depoId'] as num).toInt(),
        depoAdi: (json['depoAdi'] ?? '') as String,
        depoKonum: json['depoKonum'] as String?,
        mevcutMiktar: (json['mevcutMiktar'] as num).toInt(),
        kritikSeviye: (json['kritikSeviye'] as num).toInt(),
      );
}
