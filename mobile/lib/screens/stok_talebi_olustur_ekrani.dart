import 'package:flutter/material.dart';
import '../models/depo.dart';
import '../models/stok_talebi.dart';
import '../services/api_service.dart';
import '../services/depo_servisi.dart';
import '../services/stok_talebi_servisi.dart';

/// Çalışanların kritik stoktaki ürünleri yöneticiye bildirebildiği ekran
/// (web uygulamasındaki /StokTalepleri/Olustur ile birebir uyumlu).
class StokTalebiOlusturEkrani extends StatefulWidget {
  final int? baslangicUrunId;
  final int? baslangicDepoId;

  const StokTalebiOlusturEkrani({
    super.key,
    this.baslangicUrunId,
    this.baslangicDepoId,
  });

  @override
  State<StokTalebiOlusturEkrani> createState() =>
      _StokTalebiOlusturEkraniState();
}

class _StokTalebiOlusturEkraniState extends State<StokTalebiOlusturEkrani> {
  final _formKey = GlobalKey<FormState>();
  final _talepServisi = StokTalebiServisi();
  final _depoServisi = DepoServisi();
  final _miktarCtrl = TextEditingController(text: '10');

  List<KritikDepoKaydi> _kritikKayitlar = [];
  List<Depo> _depolar = [];
  List<StokTalebi> _taleplerim = [];

  int? _seciliUrunId;
  int? _seciliDepoId;

  bool _yukleniyor = true;
  bool _gonderiliyor = false;
  String? _hata;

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
        _talepServisi.kritikKayitlar(),
        _depoServisi.listele(),
        _talepServisi.benimTaleplerim(),
      ]);
      if (!mounted) return;
      final kritikler = sonuclar[0] as List<KritikDepoKaydi>;
      final depolar = sonuclar[1] as List<Depo>;
      final talepler = sonuclar[2] as List<StokTalebi>;

      setState(() {
        _kritikKayitlar = kritikler;
        _depolar = depolar;
        _taleplerim = talepler;

        if (_seciliUrunId == null && kritikler.isNotEmpty) {
          _seciliUrunId = kritikler.first.urunId;
          _seciliDepoId ??= kritikler.first.depoId;
        } else if (_seciliDepoId == null && depolar.isNotEmpty) {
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

  List<({int id, String metin})> get _benzersizKritikUrunler {
    final gruplar = <int, List<KritikDepoKaydi>>{};
    for (final k in _kritikKayitlar) {
      gruplar.putIfAbsent(k.urunId, () => []).add(k);
    }
    return gruplar.entries.map((e) {
      final ilk = e.value.first;
      final ozet = e.value
          .map((x) => '${x.depoAdi} (${x.mevcutMiktar}/${x.kritikSeviye})')
          .join(', ');
      return (id: e.key, metin: '${ilk.urunAdi} — $ozet');
    }).toList();
  }

  Future<void> _talepGonder() async {
    if (_gonderiliyor) return;
    if (!_formKey.currentState!.validate()) return;
    if (_seciliUrunId == null || _seciliDepoId == null) {
      setState(() => _hata = 'Lütfen ürün ve depo seçin.');
      return;
    }

    final miktar = int.parse(_miktarCtrl.text.trim());
    setState(() {
      _gonderiliyor = true;
      _hata = null;
    });

    try {
      await _talepServisi.olustur(
        urunId: _seciliUrunId!,
        depoId: _seciliDepoId!,
        miktar: miktar,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Stok talebiniz yöneticiye bildirildi.'),
        ),
      );
      setState(() {
        _gonderiliyor = false;
        _miktarCtrl.text = '10';
      });
      await _verileriYukle();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _gonderiliyor = false;
        _hata = e.mesaj;
      });
    }
  }

  String _tarih(DateTime t) {
    String iki(int s) => s.toString().padLeft(2, '0');
    return '${iki(t.day)}.${iki(t.month)}.${t.year} ${iki(t.hour)}:${iki(t.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final kritikUrunler = _benzersizKritikUrunler;
    return Scaffold(
      appBar: AppBar(title: const Text('Yöneticiye Stok Bildir')),
      body: _yukleniyor
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _verileriYukle,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                children: [
                  if (kritikUrunler.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            const Icon(Icons.check_circle_outline_rounded,
                                size: 42, color: Color(0xFF16A34A)),
                            const SizedBox(height: 10),
                            const Text(
                              'Kritik stok seviyesinde ürün bulunmuyor.',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Tüm depolardaki stok seviyeleri güvenli görünüyor.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  color: Colors.grey.shade600, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Text(
                                'Kritik Stok Talebi Oluştur',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Kritik seviyedeki ürün için yöneticiye stok talebi gönderin.',
                                style: TextStyle(
                                  color: Colors.grey.shade600,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 16),
                              DropdownButtonFormField<int>(
                                key: ValueKey('talep_urun_$_seciliUrunId'),
                                initialValue: kritikUrunler
                                        .any((u) => u.id == _seciliUrunId)
                                    ? _seciliUrunId
                                    : null,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Kritik Stoktaki Ürün *',
                                  prefixIcon: Icon(Icons.warning_amber_rounded),
                                ),
                                items: kritikUrunler
                                    .map(
                                      (u) => DropdownMenuItem<int>(
                                        value: u.id,
                                        child: Text(
                                          u.metin,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (v) {
                                  setState(() {
                                    _seciliUrunId = v;
                                    final ilkKayit = _kritikKayitlar
                                        .where((k) => k.urunId == v)
                                        .firstOrNull;
                                    if (ilkKayit != null) {
                                      _seciliDepoId = ilkKayit.depoId;
                                    }
                                  });
                                },
                              ),
                              const SizedBox(height: 14),
                              DropdownButtonFormField<int>(
                                key: ValueKey('talep_depo_$_seciliDepoId'),
                                initialValue:
                                    _depolar.any((d) => d.id == _seciliDepoId)
                                        ? _seciliDepoId
                                        : null,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Talep Edilen Depo *',
                                  prefixIcon: Icon(Icons.warehouse_outlined),
                                ),
                                items: _depolar
                                    .map(
                                      (d) => DropdownMenuItem<int>(
                                        value: d.id,
                                        child: Text(d.ad,
                                            overflow: TextOverflow.ellipsis),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (v) =>
                                    setState(() => _seciliDepoId = v),
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _miktarCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'Talep Edilen Adet *',
                                  prefixIcon: Icon(Icons.numbers_rounded),
                                ),
                                validator: (v) {
                                  final sayi = int.tryParse((v ?? '').trim());
                                  if (sayi == null || sayi < 1) {
                                    return 'En az 1 adet girmelisiniz.';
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
                              const SizedBox(height: 16),
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFFE11D48),
                                ),
                                onPressed: _gonderiliyor ? null : _talepGonder,
                                icon: const Icon(Icons.send_rounded),
                                label: const Text('Yöneticiye Bildir'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 22),
                  const Padding(
                    padding: EdgeInsets.only(left: 4, bottom: 10),
                    child: Text(
                      'Gönderdiğim Talepler',
                      style:
                          TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                    ),
                  ),
                  if (_taleplerim.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('Henüz oluşturduğunuz bir stok talebi yok.'),
                      ),
                    )
                  else
                    for (final t in _taleplerim) ...[
                      Card(
                        child: ListTile(
                          title: Text(
                            t.urunAdi,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${t.depoAdi} • ${t.kabulOzeti}\n${_tarih(t.talepTarihi)}',
                          ),
                          isThreeLine: true,
                          trailing: _durumRozeti(t.durum, t.durumMetni,
                              kismiOnay: t.kismiOnaylandiMi),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                ],
              ),
            ),
    );
  }

  Widget _durumRozeti(String durum, String metin, {bool kismiOnay = false}) {
    final renk = kismiOnay
        ? const Color(0xFF0284C7)
        : switch (durum) {
            'Onaylandi' => const Color(0xFF16A34A),
            'Reddedildi' => const Color(0xFFE11D48),
            _ => const Color(0xFFF59E0B),
          };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: renk.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        metin,
        style:
            TextStyle(color: renk, fontSize: 12, fontWeight: FontWeight.w700),
      ),
    );
  }
}
