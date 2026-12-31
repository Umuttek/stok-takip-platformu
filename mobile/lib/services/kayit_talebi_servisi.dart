import '../models/kayit_talebi.dart';
import 'api_service.dart';

class KayitTalebiServisi {
  final ApiService _api = ApiService();

  Future<KayitTalebi> olustur({
    required String adSoyad,
    required String iletisimNumarasi,
    required String eposta,
  }) async {
    final cevap = await _api.post('/api/kayit-talepleri', {
      'adSoyad': adSoyad,
      'iletisimNumarasi': iletisimNumarasi,
      'eposta': eposta,
    });
    return KayitTalebi.fromJson(cevap as Map<String, dynamic>);
  }

  Future<List<KayitTalebi>> listele({String? durum}) async {
    final sorgu = (durum != null && durum.isNotEmpty) ? '?durum=$durum' : '';
    final cevap =
        await _api.get('/api/kayit-talepleri$sorgu') as List<dynamic>;
    return cevap
        .map((e) => KayitTalebi.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<KayitTalebi> onayla(int id) async {
    final cevap = await _api.post('/api/kayit-talepleri/$id/onayla', {});
    return KayitTalebi.fromJson(cevap as Map<String, dynamic>);
  }

  Future<KayitTalebi> reddet(int id) async {
    final cevap = await _api.post('/api/kayit-talepleri/$id/reddet', {});
    return KayitTalebi.fromJson(cevap as Map<String, dynamic>);
  }
}
