import '../models/stok_talebi.dart';
import 'api_service.dart';

class StokTalebiServisi {
  final ApiService _api = ApiService();

  Future<List<KritikDepoKaydi>> kritikKayitlar() async {
    final cevap =
        await _api.get('/api/stok-talepleri/kritik-kayitlar') as List<dynamic>;
    return cevap
        .map((e) => KritikDepoKaydi.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<StokTalebi>> benimTaleplerim() async {
    final cevap = await _api.get('/api/stok-talepleri/benim') as List<dynamic>;
    return cevap
        .map((e) => StokTalebi.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<StokTalebi> olustur({
    required int urunId,
    required int depoId,
    required int miktar,
  }) async {
    final cevap = await _api.post('/api/stok-talepleri', {
      'urunId': urunId,
      'depoId': depoId,
      'miktar': miktar,
    });
    return StokTalebi.fromJson(cevap as Map<String, dynamic>);
  }

  Future<List<StokTalebi>> listele({String? durum}) async {
    final sorgu = (durum != null && durum.isNotEmpty) ? '?durum=$durum' : '';
    final cevap = await _api.get('/api/stok-talepleri$sorgu') as List<dynamic>;
    return cevap
        .map((e) => StokTalebi.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<StokTalebiDetay> detay(int id) async {
    final cevap = await _api.get('/api/stok-talepleri/$id');
    return StokTalebiDetay.fromJson(cevap as Map<String, dynamic>);
  }

  Future<StokTalebi> teminEt({
    required int id,
    required String teminYontemi,
    int? kaynakDepoId,
    required int miktar,
  }) async {
    final cevap = await _api.post('/api/stok-talepleri/$id/temin-et', {
      'teminYontemi': teminYontemi,
      if (kaynakDepoId != null) 'kaynakDepoId': kaynakDepoId,
      'miktar': miktar,
    });
    return StokTalebi.fromJson(cevap as Map<String, dynamic>);
  }

  Future<StokTalebi> reddet(int id) async {
    final cevap = await _api.post('/api/stok-talepleri/$id/reddet', {});
    return StokTalebi.fromJson(cevap as Map<String, dynamic>);
  }
}
