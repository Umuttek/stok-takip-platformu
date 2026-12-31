import 'package:flutter/material.dart';
import '../models/stok_talebi.dart';
import '../services/api_service.dart';
import '../services/stok_talebi_servisi.dart';

class StokTalepDetayEkrani extends StatefulWidget {
  final int talepId;

  const StokTalepDetayEkrani({super.key, required this.talepId});

  @override
  State<StokTalepDetayEkrani> createState() => _StokTalepDetayEkraniState();
}

class _StokTalepDetayEkraniState extends State<StokTalepDetayEkrani> {
  final _servis = StokTalebiServisi();
  final _formKey = GlobalKey<FormState>();
  final _miktarCtrl = TextEditingController();

  StokTalebiDetay? _detay;
  bool _yukleniyor = true;
  bool _islemSuruyor = false;
  String? _hata;

  String _teminYontemi = 'DisTicaret';
  int? _kaynakDepoId;

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  @override
  void dispose() {
    _miktarCtrl.dispose();
    super.dispose();
  }

  Future<void> _yukle() async {
    setState(() {
      _yukleniyor = true;
      _hata = null;
    });
    try {
      final detay = await _servis.detay(widget.talepId);
      if (!mounted) return;

      final enIyiKaynak = detay.transferKaynakDepolar.isNotEmpty
          ? detay.transferKaynakDepolar.first
          : null;

      setState(() {
        _detay = detay;
        _miktarCtrl.text = '${detay.talep.miktar}';
        if (enIyiKaynak != null && enIyiKaynak.ihtiyacFazlasi > 0) {
          _teminYontemi = 'Transfer';
          _kaynakDepoId = enIyiKaynak.depoId;
        } else {
          _teminYontemi = 'DisTicaret';
          _kaynakDepoId = enIyiKaynak?.depoId;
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

  DepoStokDurumu? get _seciliKaynakDepo {
    final kaynaklar = _detay?.transferKaynakDepolar ?? const [];
    if (_kaynakDepoId == null) return null;
    return kaynaklar.where((d) => d.depoId == _kaynakDepoId).firstOrNull;
  }

  Future<void> _teminEt() async {
    if (_islemSuruyor || _detay == null) return;
    if (!_formKey.currentState!.validate()) return;

    if (_teminYontemi == 'Transfer' && _kaynakDepoId == null) {
      setState(() => _hata = 'Lütfen ürünün alınacağı kaynak depoyu seçin.');
      return;
    }

    final miktar = int.parse(_miktarCtrl.text.trim());
    setState(() {
      _islemSuruyor = true;
      _hata = null;
    });

    try {
      await _servis.teminEt(
        id: _detay!.talep.id,
        teminYontemi: _teminYontemi,
        kaynakDepoId: _teminYontemi == 'Transfer' ? _kaynakDepoId : null,
        miktar: miktar,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _teminYontemi == 'Transfer'
                ? 'Talep depolar arası transfer ile karşılandı.'
                : 'Talep dış ticaretten alım ile karşılandı.',
          ),
        ),
      );
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _islemSuruyor = false;
        _hata = e.mesaj;
      });
    }
  }

  Future<void> _reddet() async {
    if (_islemSuruyor || _detay == null) return;
    final onay = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Stok Talebini Reddet'),
        content: Text(
          '"${_detay!.talep.urunAdi}" için ${_detay!.talep.miktar} adetlik talep reddedilsin mi?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Reddet'),
          ),
        ],
      ),
    );
    if (onay != true || !mounted) return;

    setState(() {
      _islemSuruyor = true;
      _hata = null;
    });
    try {
      await _servis.reddet(_detay!.talep.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Stok talebi reddedildi.')),
      );
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _islemSuruyor = false;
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
    return Scaffold(
      appBar: AppBar(title: Text('Talep #${widget.talepId}')),
      body: _yukleniyor
          ? const Center(child: CircularProgressIndicator())
          : _detay == null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.error_outline, size: 48),
                        const SizedBox(height: 12),
                        Text(_hata ?? 'Talep yüklenemedi.',
                            textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: _yukle,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Tekrar dene'),
                        ),
                      ],
                    ),
                  ),
                )
              : _icerik(),
    );
  }

  Widget _icerik() {
    final detay = _detay!;
    final talep = detay.talep;
    final kaynaklar = detay.transferKaynakDepolar;
    final transferMumkun = kaynaklar.isNotEmpty;
    final transferSecili = _teminYontemi == 'Transfer';

    return RefreshIndicator(
      onRefresh: _yukle,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          talep.urunAdi,
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      _durumRozeti(talep.durum, talep.durumMetni,
                          kismiOnay: talep.kismiOnaylandiMi),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${talep.urunKodu}'
                    '${talep.kategoriAdi.isNotEmpty ? ' • ${talep.kategoriAdi}' : ''}',
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                  ),
                  const Divider(height: 22),
                  _ozetSatir('Talep Edilen Depo', talep.depoAdi),
                  _ozetSatir('Talep Edilen Miktar', '${talep.miktar} adet'),
                  if (talep.onaylandiMi && talep.onaylananMiktar != null)
                    _ozetSatir(
                      'Kabul Edilen / Temin Miktarı',
                      talep.kismiOnaylandiMi
                          ? '${talep.onaylananMiktar} / ${talep.miktar} adet (Kısmi Onay)'
                          : '${talep.onaylananMiktar} / ${talep.miktar} adet',
                    ),
                  _ozetSatir('Toplam Şirket Stoğu', '${detay.urunToplamStok} adet'),
                  if (detay.talepEdilenDepoDurumu != null)
                    _ozetSatir(
                      'Hedef Depo Mevcut / Kritik',
                      '${detay.talepEdilenDepoDurumu!.mevcutMiktar} / ${detay.talepEdilenDepoDurumu!.kritikSeviye}',
                    ),
                  if (talep.talepSahibiAdSoyad.isNotEmpty)
                    _ozetSatir('Talep Eden', talep.talepSahibiAdSoyad),
                  _ozetSatir('Talep Tarihi', _tarih(talep.talepTarihi)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Padding(
            padding: EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              'Tüm Depolardaki Stok Durumu',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
          ),
          Card(
            child: Column(
              children: [
                for (var i = 0; i < detay.tumDepoDurumlari.length; i++) ...[
                  if (i > 0) const Divider(height: 1, indent: 16, endIndent: 16),
                  _depoDurumSatiri(
                    detay.tumDepoDurumlari[i],
                    talepEdilenMi:
                        detay.tumDepoDurumlari[i].depoId == talep.depoId,
                  ),
                ],
              ],
            ),
          ),
          if (talep.beklemedeMi) ...[
            const SizedBox(height: 20),
            const Padding(
              padding: EdgeInsets.only(left: 4, bottom: 8),
              child: Text(
                'Temin Yöntemi ve Onay',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SegmentedButton<String>(
                        segments: [
                          const ButtonSegment(
                            value: 'DisTicaret',
                            icon: Icon(Icons.local_shipping_outlined),
                            label: Text('Dış Ticaret'),
                          ),
                          ButtonSegment(
                            value: 'Transfer',
                            icon: const Icon(Icons.compare_arrows_rounded),
                            label: const Text('Depo Transferi'),
                            enabled: transferMumkun,
                          ),
                        ],
                        selected: {_teminYontemi},
                        onSelectionChanged: (secim) {
                          setState(() {
                            _teminYontemi = secim.first;
                            _hata = null;
                          });
                        },
                      ),
                      const SizedBox(height: 10),
                      Text(
                        transferSecili
                            ? 'Başka bir depodan mevcut stok aktarılır (toplam şirket stoğu değişmez).'
                            : 'Tedarikçiden/dış ticaretten yeni alım kaydedilir (toplam şirket stoğu artar).',
                        style: TextStyle(
                            fontSize: 12, color: Colors.grey.shade600),
                      ),
                      if (transferSecili) ...[
                        const SizedBox(height: 14),
                        DropdownButtonFormField<int>(
                          key: ValueKey('detay_kaynak_$_kaynakDepoId'),
                          initialValue:
                              kaynaklar.any((d) => d.depoId == _kaynakDepoId)
                                  ? _kaynakDepoId
                                  : null,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Ürünün Alınacağı Kaynak Depo *',
                            prefixIcon: Icon(Icons.warehouse_outlined),
                          ),
                          items: kaynaklar
                              .map(
                                (d) => DropdownMenuItem<int>(
                                  value: d.depoId,
                                  child: Text(
                                    '${d.depoAdi} (Mevcut: ${d.mevcutMiktar}, Fazla: ${d.ihtiyacFazlasi})',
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
                      TextFormField(
                        controller: _miktarCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Temin Edilecek Adet *',
                          prefixIcon: Icon(Icons.numbers_rounded),
                        ),
                        validator: (v) {
                          final sayi = int.tryParse((v ?? '').trim());
                          if (sayi == null || sayi < 1) {
                            return 'En az 1 adet girmelisiniz.';
                          }
                          if (transferSecili) {
                            final mevcut = _seciliKaynakDepo?.mevcutMiktar ?? 0;
                            if (sayi > mevcut) {
                              return 'Kaynak depoda yalnızca $mevcut adet stok var.';
                            }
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
                          backgroundColor: const Color(0xFF0D9488),
                        ),
                        onPressed: _islemSuruyor ? null : _teminEt,
                        icon: Icon(transferSecili
                            ? Icons.compare_arrows_rounded
                            : Icons.check_circle_outline),
                        label: Text(
                          transferSecili
                              ? 'Transfer ile Karşıla'
                              : 'Dış Ticaretten Temin Et',
                        ),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFE11D48),
                          side: const BorderSide(color: Color(0xFFE11D48)),
                          minimumSize: const Size.fromHeight(48),
                        ),
                        onPressed: _islemSuruyor ? null : _reddet,
                        icon: const Icon(Icons.close_rounded),
                        label: const Text('Talebi Reddet'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _ozetSatir(String etiket, String deger) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(etiket,
              style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
          Flexible(
            child: Text(
              deger,
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _depoDurumSatiri(DepoStokDurumu d, {required bool talepEdilenMi}) {
    final renk = d.kritikMi
        ? const Color(0xFFE11D48)
        : (d.mevcutMiktar > 0 ? const Color(0xFF0D9488) : Colors.grey);
    return ListTile(
      dense: true,
      title: Row(
        children: [
          Flexible(
            child: Text(
              d.depoAdi,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          if (talepEdilenMi) ...[
            const SizedBox(width: 6),
            _kucukRozet('Talep Edilen', const Color(0xFF4F46E5)),
          ],
          if (d.kritikMi) ...[
            const SizedBox(width: 6),
            _kucukRozet('Kritik', const Color(0xFFE11D48)),
          ] else if (d.ihtiyacFazlasi > 0) ...[
            const SizedBox(width: 6),
            _kucukRozet('+${d.ihtiyacFazlasi} fazla', const Color(0xFF0EA5E9)),
          ],
        ],
      ),
      subtitle: Text('Kritik eşik: ${d.kritikSeviye}'),
      trailing: Text(
        '${d.mevcutMiktar} adet',
        style: TextStyle(fontWeight: FontWeight.w800, color: renk),
      ),
    );
  }

  Widget _kucukRozet(String metin, Color renk) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: renk.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        metin,
        style:
            TextStyle(color: renk, fontSize: 11, fontWeight: FontWeight.w700),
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
    return _kucukRozet(metin, renk);
  }
}
