import 'package:flutter/material.dart';
import '../models/depo.dart';
import '../models/urun.dart';
import '../services/api_service.dart';
import '../services/depo_servisi.dart';
import '../services/stok_hareket_servisi.dart';
import '../services/urun_servisi.dart';
import 'stok_talebi_olustur_ekrani.dart';

/// Çalışanlar için web uygulamasındaki /Satis/Yap ekranıyla birebir uyumlu satış ekranı.
class SatisYapEkrani extends StatefulWidget {
  final int? baslangicUrunId;
  final int? baslangicDepoId;

  const SatisYapEkrani({
    super.key,
    this.baslangicUrunId,
    this.baslangicDepoId,
  });

  @override
  State<SatisYapEkrani> createState() => _SatisYapEkraniState();
}

class _SatisYapEkraniState extends State<SatisYapEkrani> {
  final _formKey = GlobalKey<FormState>();
  final _hareketServisi = StokHareketServisi();
  final _urunServisi = UrunServisi();
  final _depoServisi = DepoServisi();
  final _miktarCtrl = TextEditingController(text: '1');

  List<Urun> _urunler = [];
  List<Depo> _depolar = [];

  int? _seciliUrunId;
  int? _seciliDepoId;

  bool _yukleniyor = true;
  bool _kaydediliyor = false;
  String? _hata;

  int? _kritikBildirUrunId;
  int? _kritikBildirDepoId;
  String? _kritikBildirMesaji;

  @override
  void initState() {
    super.initState();
    _seciliUrunId = widget.baslangicUrunId;
    _seciliDepoId = widget.baslangicDepoId;
    _verileriYukle();
  }

  @override
  void dispose() {
    _miktarCtrl.dispose();
    super.dispose();
  }

  Future<void> _verileriYukle() async {
    setState(() {
      _yukleniyor = true;
      _hata = null;
    });
    try {
      final sonuclar = await Future.wait([
        _urunServisi.listele(),
        _depoServisi.listele(),
      ]);
      if (!mounted) return;
      final urunler = sonuclar[0] as List<Urun>;
      final depolar = sonuclar[1] as List<Depo>;

      setState(() {
        _urunler = urunler;
        _depolar = depolar;
        if (_seciliUrunId == null && urunler.isNotEmpty) {
          _seciliUrunId = urunler.first.id;
        }
        if (_seciliDepoId == null && depolar.isNotEmpty) {
          _seciliDepoId = depolar.first.id;
        }
        _yukleniyor = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _hata = e.mesaj;
        _yukleniyor = false;
      });
    }
  }

  Urun? get _seciliUrun =>
      _urunler.where((u) => u.id == _seciliUrunId).firstOrNull;

  UrunDepoStok? get _seciliDepoStok {
    final urun = _seciliUrun;
    if (urun == null || _seciliDepoId == null) return null;
    return urun.depoStoklari
        .where((d) => d.depoId == _seciliDepoId)
        .firstOrNull;
  }

  int get _seciliDepodakiMevcutStok => _seciliDepoStok?.miktar ?? 0;

  Future<void> _satisKaydet() async {
    if (_kaydediliyor) return;
    if (!_formKey.currentState!.validate()) return;
    if (_seciliUrunId == null || _seciliDepoId == null) {
      setState(() => _hata = 'Lütfen ürün ve depo seçin.');
      return;
    }

    final miktar = int.parse(_miktarCtrl.text.trim());
    setState(() {
      _kaydediliyor = true;
      _hata = null;
      _kritikBildirUrunId = null;
      _kritikBildirDepoId = null;
      _kritikBildirMesaji = null;
    });

    try {
      final sonuc = await _hareketServisi.ekle(
        urunId: _seciliUrunId!,
        depoId: _seciliDepoId!,
        hareketTuru: 'Cikis',
        hareketKategorisi: 'Satis',
        miktar: miktar,
      );
      if (!mounted) return;

      final kalan = sonuc.kalanDepoMiktari;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${sonuc.urunAdi} ürününden $miktar adet satış kaydedildi.'
            '${kalan != null ? ' Depoda kalan: $kalan adet.' : ''}',
          ),
        ),
      );

      if (sonuc.depoKritikMi) {
        setState(() {
          _kritikBildirUrunId = sonuc.urunId;
          _kritikBildirDepoId = sonuc.depoId;
          _kritikBildirMesaji =
              '"${sonuc.urunAdi}" ürünü "${sonuc.depoAdi}" deposunda kritik stok seviyesine düştü '
              '(${sonuc.kalanDepoMiktari ?? 0}/${sonuc.depoKritikSeviyesi ?? 0}).';
        });
      }

      setState(() {
        _kaydediliyor = false;
        _miktarCtrl.text = '1';
      });
      await _verileriYukle();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _kaydediliyor = false;
        _hata = e.mesaj;
      });
    }
  }

  Future<void> _yoneticiyeBildirAc() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => StokTalebiOlusturEkrani(
          baslangicUrunId: _kritikBildirUrunId,
          baslangicDepoId: _kritikBildirDepoId,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final depoStok = _seciliDepoStok;
    final stokMevcut = _seciliDepodakiMevcutStok;
    final kritik = depoStok?.kritikMi ?? false;
    final vurguRenk =
        stokMevcut == 0 ? const Color(0xFFE11D48) : const Color(0xFF16A34A);

    return Scaffold(
      appBar: AppBar(title: const Text('Satış Yap')),
      body: _yukleniyor
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _verileriYukle,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                children: [
                  if (_kritikBildirMesaji != null) ...[
                    Card(
                      color: const Color(0xFFFEF2F2),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.warning_amber_rounded,
                                    color: Color(0xFFE11D48)),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _kritikBildirMesaji!,
                                    style: const TextStyle(
                                      color: Color(0xFF991B1B),
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFFE11D48),
                              ),
                              onPressed: _yoneticiyeBildirAc,
                              icon: const Icon(Icons.notifications_active_outlined,
                                  size: 18),
                              label: const Text('Yöneticiye Bildir'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF16A34A)
                                        .withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Icon(
                                    Icons.point_of_sale_rounded,
                                    color: Color(0xFF16A34A),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Satış Kaydı',
                                        style: TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      Text(
                                        'Satılan ürün seçili depodan otomatik düşülür.',
                                        style: TextStyle(
                                          color: Colors.grey.shade600,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            DropdownButtonFormField<int>(
                              key: ValueKey('satis_urun_$_seciliUrunId'),
                              initialValue:
                                  _urunler.any((u) => u.id == _seciliUrunId)
                                      ? _seciliUrunId
                                      : null,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Satılan Ürün *',
                                prefixIcon: Icon(Icons.inventory_2_outlined),
                              ),
                              items: _urunler
                                  .map(
                                    (u) => DropdownMenuItem<int>(
                                      value: u.id,
                                      child: Text(
                                        '${u.ad} (${u.urunKodu})',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) =>
                                  setState(() => _seciliUrunId = v),
                            ),
                            const SizedBox(height: 14),
                            DropdownButtonFormField<int>(
                              key: ValueKey('satis_depo_$_seciliDepoId'),
                              initialValue:
                                  _depolar.any((d) => d.id == _seciliDepoId)
                                      ? _seciliDepoId
                                      : null,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Satışın Yapıldığı Depo *',
                                prefixIcon: Icon(Icons.warehouse_outlined),
                              ),
                              items: _depolar
                                  .map(
                                    (d) => DropdownMenuItem<int>(
                                      value: d.id,
                                      child: Text(
                                        d.ad,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) =>
                                  setState(() => _seciliDepoId = v),
                            ),
                            if (_seciliUrunId != null &&
                                _seciliDepoId != null) ...[
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 10),
                                decoration: BoxDecoration(
                                  color: vurguRenk.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      kritik
                                          ? Icons.warning_amber_rounded
                                          : Icons.info_outline,
                                      size: 18,
                                      color: vurguRenk,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Seçili depodaki mevcut stok: $stokMevcut adet'
                                        '${(depoStok?.kritikSeviye ?? 0) > 0 ? ' (Kritik eşik: ${depoStok!.kritikSeviye})' : ''}',
                                        style: TextStyle(
                                          color: vurguRenk,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _miktarCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Satış Adedi *',
                                prefixIcon: Icon(Icons.numbers_rounded),
                              ),
                              validator: (v) {
                                final sayi = int.tryParse((v ?? '').trim());
                                if (sayi == null || sayi < 1) {
                                  return 'En az 1 adet girmelisiniz.';
                                }
                                if (sayi > stokMevcut) {
                                  return 'Bu depoda yalnızca $stokMevcut adet stok var.';
                                }
                                return null;
                              },
                            ),
                            if (_hata != null) ...[
                              const SizedBox(height: 12),
                              Text(
                                _hata!,
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.error,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                            const SizedBox(height: 18),
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF16A34A),
                              ),
                              onPressed: (_kaydediliyor || stokMevcut == 0)
                                  ? null
                                  : _satisKaydet,
                              icon: const Icon(Icons.check_circle_outline),
                              label: const Text('Satışı Kaydet ve Stoktan Düş'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
