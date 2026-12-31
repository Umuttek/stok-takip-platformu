import 'package:flutter/material.dart';
import '../models/depo.dart';
import '../models/stok_hareketi.dart';
import '../models/urun.dart';
import '../services/api_service.dart';
import '../services/depo_servisi.dart';
import '../services/stok_hareket_servisi.dart';
import '../services/urun_servisi.dart';

class StokHareketEkrani extends StatefulWidget {
  final int? baslangicUrunId;
  final int? baslangicDepoId;
  final String baslangicTuru;
  final String baslangicKategorisi;

  const StokHareketEkrani({
    super.key,
    this.baslangicUrunId,
    this.baslangicDepoId,
    this.baslangicTuru = 'Giris',
    this.baslangicKategorisi = 'DisTicaret',
  });

  @override
  State<StokHareketEkrani> createState() => _StokHareketEkraniState();
}

class _StokHareketEkraniState extends State<StokHareketEkrani> {
  final _formKey = GlobalKey<FormState>();
  final _hareketServisi = StokHareketServisi();
  final _urunServisi = UrunServisi();
  final _depoServisi = DepoServisi();
  final _miktarCtrl = TextEditingController(text: '1');

  List<Urun> _urunler = [];
  List<Depo> _depolar = [];
  List<StokHareketi> _hareketler = [];

  late String _hareketTuru;
  late String _girisKategorisi;
  int? _seciliUrunId;
  int? _seciliDepoId;
  int? _kaynakDepoId;

  bool _yukleniyor = true;
  bool _kaydediliyor = false;
  String? _hata;

  bool get _transferMi =>
      _hareketTuru == 'Giris' && _girisKategorisi == 'Transfer';

  @override
  void initState() {
    super.initState();
    _hareketTuru = widget.baslangicTuru;
    _girisKategorisi = widget.baslangicKategorisi;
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
        _hareketServisi.listele(urunId: widget.baslangicUrunId),
      ]);
      if (!mounted) return;
      final urunler = sonuclar[0] as List<Urun>;
      final depolar = sonuclar[1] as List<Depo>;
      final hareketler = sonuclar[2] as List<StokHareketi>;

      setState(() {
        _urunler = urunler;
        _depolar = depolar;
        _hareketler = hareketler;

        if (_seciliUrunId == null && urunler.isNotEmpty) {
          _seciliUrunId = urunler.first.id;
        }
        if (_seciliDepoId == null && depolar.isNotEmpty) {
          _seciliDepoId = depolar.first.id;
        }
        if (_kaynakDepoId == null && depolar.isNotEmpty) {
          final farkliDepo =
              depolar.where((d) => d.id != _seciliDepoId).firstOrNull;
          _kaynakDepoId = farkliDepo?.id ?? depolar.first.id;
        }
        if (depolar.length < 2 && _girisKategorisi == 'Transfer') {
          _girisKategorisi = 'DisTicaret';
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

  int _depodakiStok(int? depoId) {
    if (_seciliUrunId == null || depoId == null) return 0;
    final urun = _urunler.where((u) => u.id == _seciliUrunId).firstOrNull;
    if (urun == null) return 0;
    final depoStok =
        urun.depoStoklari.where((d) => d.depoId == depoId).firstOrNull;
    return depoStok?.miktar ?? 0;
  }

  int get _seciliDepodakiMevcutStok => _depodakiStok(_seciliDepoId);
  int get _kaynakDepodakiMevcutStok => _depodakiStok(_kaynakDepoId);

  Future<void> _islemiKaydet() async {
    if (_kaydediliyor) return;
    if (!_formKey.currentState!.validate()) return;
    if (_seciliDepoId == null || _seciliUrunId == null) {
      setState(() => _hata = 'Lütfen depo ve ürün seçin.');
      return;
    }

    if (_transferMi) {
      if (_kaynakDepoId == null) {
        setState(() => _hata = 'Lütfen ürünün alınacağı kaynak depoyu seçin.');
        return;
      }
      if (_kaynakDepoId == _seciliDepoId) {
        setState(() =>
            _hata = 'Ürünün alınacağı depo ile verileceği depo aynı olamaz.');
        return;
      }
    }

    final miktar = int.parse(_miktarCtrl.text.trim());
    setState(() {
      _kaydediliyor = true;
      _hata = null;
    });

    try {
      await _hareketServisi.ekle(
        urunId: _seciliUrunId!,
        depoId: _seciliDepoId!,
        hareketTuru: _hareketTuru,
        miktar: miktar,
        hareketKategorisi: _hareketTuru == 'Giris' ? _girisKategorisi : null,
        kaynakDepoId: _transferMi ? _kaynakDepoId : null,
      );
      if (!mounted) return;
      final mesaj = _transferMi
          ? '$miktar adet depolar arası transfer kaydedildi.'
          : (_hareketTuru == 'Giris'
              ? '$miktar adet dış ticaretten stok girişi kaydedildi.'
              : '$miktar adet stok seçilen depodan düşüldü.');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(mesaj)));
      setState(() => _kaydediliyor = false);
      await _verileriYukle();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _kaydediliyor = false;
        _hata = e.mesaj;
      });
    }
  }

  String _tarihFormatla(DateTime t) {
    final g = t.day.toString().padLeft(2, '0');
    final a = t.month.toString().padLeft(2, '0');
    final s = t.hour.toString().padLeft(2, '0');
    final d = t.minute.toString().padLeft(2, '0');
    return '$g.$a.${t.year} $s:$d';
  }

  @override
  Widget build(BuildContext context) {
    final girisMi = _hareketTuru == 'Giris';
    final transferMi = _transferMi;
    final transferMumkun = _depolar.length >= 2;
    final vurguRenk = transferMi
        ? const Color(0xFF0EA5E9)
        : (girisMi ? const Color(0xFF0D9488) : const Color(0xFFE11D48));

    return Scaffold(
      appBar: AppBar(title: const Text('Stok Giriş / Çıkış')),
      body: _yukleniyor
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _verileriYukle,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SegmentedButton<String>(
                              segments: const [
                                ButtonSegment(
                                  value: 'Giris',
                                  icon: Icon(Icons.add_circle_outline),
                                  label: Text('Stok Girişi (+)'),
                                ),
                                ButtonSegment(
                                  value: 'Cikis',
                                  icon: Icon(Icons.remove_circle_outline),
                                  label: Text('Stok Çıkışı (-)'),
                                ),
                              ],
                              selected: {_hareketTuru},
                              onSelectionChanged: (secim) {
                                setState(() {
                                  _hareketTuru = secim.first;
                                  _hata = null;
                                });
                              },
                            ),
                            if (girisMi) ...[
                              const SizedBox(height: 14),
                              Text(
                                'Stok Giriş Kategorisi',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.grey.shade700,
                                ),
                              ),
                              const SizedBox(height: 8),
                              SegmentedButton<String>(
                                segments: [
                                  const ButtonSegment(
                                    value: 'DisTicaret',
                                    icon: Icon(Icons.local_shipping_outlined),
                                    label: Text('Dış Ticaret'),
                                  ),
                                  ButtonSegment(
                                    value: 'Transfer',
                                    icon: const Icon(
                                        Icons.compare_arrows_rounded),
                                    label: const Text('Depo Transferi'),
                                    enabled: transferMumkun,
                                  ),
                                ],
                                selected: {_girisKategorisi},
                                onSelectionChanged: (secim) {
                                  setState(() {
                                    _girisKategorisi = secim.first;
                                    _hata = null;
                                    if (_transferMi &&
                                        _kaynakDepoId == _seciliDepoId) {
                                      final diger = _depolar
                                          .where((d) => d.id != _seciliDepoId)
                                          .firstOrNull;
                                      if (diger != null) {
                                        _kaynakDepoId = diger.id;
                                      }
                                    }
                                  });
                                },
                              ),
                              const SizedBox(height: 6),
                              Text(
                                transferMi
                                    ? 'Bir depodan diğerine aktarım yapılır; toplam şirket stoğu değişmez.'
                                    : (transferMumkun
                                        ? 'Dış ticaretten/tedarikçiden alım yapılır; toplam stok artar.'
                                        : 'Depolar arası transfer için en az 2 depo tanımlı olmalıdır.'),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                            const SizedBox(height: 16),
                            DropdownButtonFormField<int>(
                              key: ValueKey('hareket_urun_$_seciliUrunId'),
                              initialValue:
                                  _urunler.any((u) => u.id == _seciliUrunId)
                                      ? _seciliUrunId
                                      : null,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Ürün *',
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
                            if (transferMi) ...[
                              const SizedBox(height: 14),
                              DropdownButtonFormField<int>(
                                key: ValueKey(
                                    'hareket_kaynak_${_kaynakDepoId}_$_seciliUrunId'),
                                initialValue: _depolar
                                        .any((d) => d.id == _kaynakDepoId)
                                    ? _kaynakDepoId
                                    : null,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Ürünün Alınacağı Depo (Kaynak) *',
                                  prefixIcon: Icon(Icons.outbox_outlined),
                                ),
                                items: _depolar
                                    .map(
                                      (d) => DropdownMenuItem<int>(
                                        value: d.id,
                                        child: Text(
                                          '${d.ad} (${_depodakiStok(d.id)} adet)',
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (v) =>
                                    setState(() => _kaynakDepoId = v),
                              ),
                            ],
                            const SizedBox(height: 14),
                            DropdownButtonFormField<int>(
                              key: ValueKey(
                                  'hareket_hedef_${_seciliDepoId}_$_seciliUrunId'),
                              initialValue:
                                  _depolar.any((d) => d.id == _seciliDepoId)
                                      ? _seciliDepoId
                                      : null,
                              isExpanded: true,
                              decoration: InputDecoration(
                                labelText: transferMi
                                    ? 'Ürünün Verileceği Depo (Hedef) *'
                                    : 'İşlem Yapılacak Depo *',
                                prefixIcon: Icon(transferMi
                                    ? Icons.move_to_inbox_outlined
                                    : Icons.warehouse_outlined),
                              ),
                              items: _depolar
                                  .map(
                                    (d) => DropdownMenuItem<int>(
                                      value: d.id,
                                      child: Text(
                                        '${d.ad} (${_depodakiStok(d.id)} adet)',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) =>
                                  setState(() => _seciliDepoId = v),
                            ),
                            if (_seciliDepoId != null &&
                                _seciliUrunId != null) ...[
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 10),
                                decoration: BoxDecoration(
                                  color: vurguRenk.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  children: [
                                    Icon(Icons.info_outline,
                                        size: 18, color: vurguRenk),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        transferMi
                                            ? 'Kaynak depoda: $_kaynakDepodakiMevcutStok adet  •  Hedef depoda: $_seciliDepodakiMevcutStok adet'
                                            : 'Seçili depodaki mevcut stok: $_seciliDepodakiMevcutStok adet',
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
                              decoration: InputDecoration(
                                labelText: transferMi
                                    ? 'Transfer Edilecek Miktar *'
                                    : (girisMi
                                        ? 'Depoya Eklenecek Miktar *'
                                        : 'Depodan Çıkarılacak Miktar *'),
                                prefixIcon: const Icon(Icons.numbers_rounded),
                              ),
                              validator: (v) {
                                final sayi = int.tryParse(v?.trim() ?? '');
                                if (sayi == null || sayi < 1) {
                                  return 'En az 1 adet girmelisiniz.';
                                }
                                if (transferMi &&
                                    sayi > _kaynakDepodakiMevcutStok) {
                                  return 'Kaynak depoda yalnızca $_kaynakDepodakiMevcutStok adet stok var.';
                                }
                                if (!girisMi &&
                                    sayi > _seciliDepodakiMevcutStok) {
                                  return 'Bu depoda yalnızca $_seciliDepodakiMevcutStok adet stok var.';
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
                                backgroundColor: vurguRenk,
                              ),
                              onPressed: _kaydediliyor ? null : _islemiKaydet,
                              icon: Icon(
                                transferMi
                                    ? Icons.compare_arrows_rounded
                                    : (girisMi
                                        ? Icons.download_rounded
                                        : Icons.upload_rounded),
                              ),
                              label: Text(
                                transferMi
                                    ? 'Depolar Arası Transfer Yap'
                                    : (girisMi
                                        ? 'Dış Ticaretten Stok Girişi Yap'
                                        : 'Depodan Stok Çıkışı Yap'),
                              ),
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
                      'Son Stok Hareketleri',
                      style:
                          TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                    ),
                  ),
                  if (_hareketler.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('Henüz stok hareketi kaydı bulunmuyor.'),
                      ),
                    )
                  else
                    for (final h in _hareketler) ...[
                      Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: (h.girisMi
                                    ? const Color(0xFF0D9488)
                                    : const Color(0xFFE11D48))
                                .withValues(alpha: 0.12),
                            child: Icon(
                              h.transferMi
                                  ? Icons.compare_arrows_rounded
                                  : (h.girisMi
                                      ? Icons.south_west_rounded
                                      : Icons.north_east_rounded),
                              color: h.girisMi
                                  ? const Color(0xFF0D9488)
                                  : const Color(0xFFE11D48),
                            ),
                          ),
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  h.urunAdi,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700),
                                ),
                              ),
                              if (h.kategoriEtiketi != null) ...[
                                const SizedBox(width: 6),
                                _kategoriRozeti(h),
                              ],
                            ],
                          ),
                          subtitle: Text(
                            '${h.depoAdi} • ${_tarihFormatla(h.tarih)}'
                            '${(h.aciklama ?? '').isNotEmpty ? '\n${h.aciklama}' : ''}'
                            '${h.kullaniciAdSoyad.isNotEmpty ? ' • ${h.kullaniciAdSoyad}' : ''}',
                          ),
                          trailing: Text(
                            '${h.girisMi ? '+' : '-'}${h.miktar}',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: h.girisMi
                                  ? const Color(0xFF0D9488)
                                  : const Color(0xFFE11D48),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                ],
              ),
            ),
    );
  }

  Widget _kategoriRozeti(StokHareketi h) {
    final renk = switch (h.hareketKategorisi) {
      'Transfer' => const Color(0xFF0EA5E9),
      'DisTicaret' => const Color(0xFF4F46E5),
      'Satis' => const Color(0xFFF59E0B),
      _ => Colors.grey,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: renk.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        h.kategoriEtiketi!,
        style:
            TextStyle(color: renk, fontSize: 11, fontWeight: FontWeight.w700),
      ),
    );
  }
}
