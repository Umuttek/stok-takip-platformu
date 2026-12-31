class KayitTalebi {
  final int id;
  final String adSoyad;
  final String iletisimNumarasi;
  final String eposta;
  final String durum;
  final DateTime talepTarihi;
  final String? olusturulanKullaniciAdi;
  final String? olusturulanVarsayilanSifre;
  final DateTime? islemTarihi;

  const KayitTalebi({
    required this.id,
    required this.adSoyad,
    required this.iletisimNumarasi,
    required this.eposta,
    required this.durum,
    required this.talepTarihi,
    this.olusturulanKullaniciAdi,
    this.olusturulanVarsayilanSifre,
    this.islemTarihi,
  });

  bool get beklemedeMi => durum == 'Beklemede';
  bool get onaylandiMi => durum == 'Onaylandi';
  bool get reddedildiMi => durum == 'Reddedildi';

  String get durumMetni {
    switch (durum) {
      case 'Onaylandi':
        return 'Onaylandı';
      case 'Reddedildi':
        return 'Reddedildi';
      default:
        return 'Beklemede';
    }
  }

  factory KayitTalebi.fromJson(Map<String, dynamic> json) => KayitTalebi(
        id: (json['id'] as num).toInt(),
        adSoyad: (json['adSoyad'] ?? '') as String,
        iletisimNumarasi: (json['iletisimNumarasi'] ?? '') as String,
        eposta: (json['eposta'] ?? '') as String,
        durum: (json['durum'] ?? 'Beklemede') as String,
        talepTarihi:
            DateTime.tryParse(json['talepTarihi'] as String? ?? '')
                    ?.toLocal() ??
                DateTime.now(),
        olusturulanKullaniciAdi: json['olusturulanKullaniciAdi'] as String?,
        olusturulanVarsayilanSifre:
            json['olusturulanVarsayilanSifre'] as String?,
        islemTarihi: DateTime.tryParse(json['islemTarihi'] as String? ?? '')
            ?.toLocal(),
      );
}
