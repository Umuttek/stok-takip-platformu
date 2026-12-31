import 'package:flutter/material.dart';
import '../models/stok_hareketi.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../services/stok_hareket_servisi.dart';

class StokHareketGecmisiEkrani extends StatefulWidget {
  const StokHareketGecmisiEkrani({super.key});

  @override
  State<StokHareketGecmisiEkrani> createState() =>
      _StokHareketGecmisiEkraniState();
}

class _StokHareketGecmisiEkraniState extends State<StokHareketGecmisiEkrani> {
  final _servis = StokHareketServisi();
  List<StokHareketi> _hareketler = [];
  String? _kategoriFiltre;
  bool _yukleniyor = true;
  String? _hata;

  bool get _yoneticiMi =>
      AuthService.instance.aktifOturum?.yoneticiMi ?? false;

  List<StokHareketi> get _gorunenHareketler => _kategoriFiltre == null
      ? _hareketler
      : _hareketler
          .where((h) => h.hareketKategorisi == _kategoriFiltre)
          .toList();

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle() async {
    setState(() {
      _yukleniyor = true;
      _hata = null;
    });
    try {
      final hareketler = await _servis.listele();
      if (!mounted) return;
      setState(() {
        _hareketler = hareketler;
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

  void _mesajGoster(String mesaj) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(mesaj)),
    );
  }

  Future<void> _duzenle(StokHareketi hareket) async {
    final sonuc = await showDialog<({String tur, int miktar})>(
      context: context,
      builder: (_) => _HareketDuzenleDialog(hareket: hareket),
    );
    if (sonuc == null || !mounted) return;

    try {
      await _servis.guncelle(
        id: hareket.id,
        depoId: hareket.depoId,
        hareketTuru: sonuc.tur,
        miktar: sonuc.miktar,
      );
      if (!mounted) return;
      _mesajGoster('Hareket güncellendi.');
      _yukle();
    } on ApiException catch (e) {
      if (!mounted) return;
      _mesajGoster(e.mesaj);
    }
  }

  Future<void> _sil(StokHareketi hareket) async {
    final tur = hareket.girisMi ? 'giriş' : 'çıkış';
    final onay = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hareketi sil'),
        content: Text(
          '"${hareket.urunAdi}" için ${hareket.miktar} adetlik $tur hareketi '
          'silinsin mi? Ürünün stok miktarı buna göre düzeltilecek.',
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
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (onay != true || !mounted) return;

    try {
      await _servis.sil(hareket.id);
      if (!mounted) return;
      _mesajGoster('Hareket silindi.');
      _yukle();
    } on ApiException catch (e) {
      if (!mounted) return;
      _mesajGoster(e.mesaj);
    }
  }

  String _tarihMetni(DateTime t) {
    String iki(int sayi) => sayi.toString().padLeft(2, '0');
    return '${iki(t.day)}.${iki(t.month)}.${t.year} '
        '${iki(t.hour)}:${iki(t.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Stok Hareketleri')),
      body: Column(
        children: [
          _filtreCubugu(),
          Expanded(child: _icerik()),
        ],
      ),
    );
  }

  Widget _filtreCubugu() {
    const secenekler = [
      (deger: null, etiket: 'Tümü'),
      (deger: 'DisTicaret', etiket: 'Dış Ticaret'),
      (deger: 'Transfer', etiket: 'Transfer'),
      (deger: 'Satis', etiket: 'Satış'),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      child: Row(
        children: [
          for (var i = 0; i < secenekler.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            ChoiceChip(
              label: Text(secenekler[i].etiket),
              selected: _kategoriFiltre == secenekler[i].deger,
              onSelected: (_) =>
                  setState(() => _kategoriFiltre = secenekler[i].deger),
            ),
          ],
        ],
      ),
    );
  }

  Widget _icerik() {
    if (_yukleniyor) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_hata != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 48),
              const SizedBox(height: 12),
              Text(_hata!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _yukle,
                icon: const Icon(Icons.refresh),
                label: const Text('Tekrar dene'),
              ),
            ],
          ),
        ),
      );
    }

    final liste = _gorunenHareketler;
    if (liste.isEmpty) {
      return const Center(child: Text('Gösterilecek stok hareketi yok.'));
    }

    return RefreshIndicator(
      onRefresh: _yukle,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: liste.length,
        separatorBuilder: (context, index) => const SizedBox(height: 8),
        itemBuilder: (context, index) => _hareketKarti(liste[index]),
      ),
    );
  }

  Widget _hareketKarti(StokHareketi h) {
    final renk =
        h.girisMi ? const Color(0xFF0D9488) : const Color(0xFFE11D48);
    final detaySatiri = [
      if ((h.aciklama ?? '').isNotEmpty) h.aciklama!,
      if (h.kullaniciAdSoyad.isNotEmpty) h.kullaniciAdSoyad,
    ].join(' • ');

    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: renk.withValues(alpha: 0.12),
          child: Icon(
            h.transferMi
                ? Icons.compare_arrows_rounded
                : (h.girisMi
                    ? Icons.south_west_rounded
                    : Icons.north_east_rounded),
            color: renk,
          ),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                h.urunAdi,
                style: const TextStyle(fontWeight: FontWeight.w600),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (h.kategoriEtiketi != null) ...[
              const SizedBox(width: 6),
              _kategoriRozeti(h),
            ],
          ],
        ),
        subtitle: Text(
          '${h.depoAdi} • ${_tarihMetni(h.tarih)}'
          '${detaySatiri.isNotEmpty ? '\n$detaySatiri' : ''}',
        ),
        isThreeLine: detaySatiri.isNotEmpty,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${h.girisMi ? '+' : '-'}${h.miktar}',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: renk,
              ),
            ),
            if (_yoneticiMi)
              PopupMenuButton<String>(
                onSelected: (secim) {
                  if (secim == 'duzenle') {
                    _duzenle(h);
                  } else {
                    _sil(h);
                  }
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'duzenle', child: Text('Düzenle')),
                  PopupMenuItem(value: 'sil', child: Text('Sil')),
                ],
              ),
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

class _HareketDuzenleDialog extends StatefulWidget {
  final StokHareketi hareket;

  const _HareketDuzenleDialog({required this.hareket});

  @override
  State<_HareketDuzenleDialog> createState() => _HareketDuzenleDialogState();
}

class _HareketDuzenleDialogState extends State<_HareketDuzenleDialog> {
  final _formKey = GlobalKey<FormState>();
  late String _tur = widget.hareket.hareketTuru;
  late final _miktarController =
      TextEditingController(text: '${widget.hareket.miktar}');

  @override
  void dispose() {
    _miktarController.dispose();
    super.dispose();
  }

  String? _miktarDogrula(String? deger) {
    final miktar = int.tryParse((deger ?? '').trim());
    if (miktar == null) return 'Geçerli bir sayı girin.';
    if (miktar < 1) return 'Miktar en az 1 olmalı.';
    if (miktar > 1000000) return 'Miktar en fazla 1.000.000 olabilir.';
    return null;
  }

  void _kaydet() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop((
      tur: _tur,
      miktar: int.parse(_miktarController.text.trim()),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Hareketi düzenle'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('${widget.hareket.urunAdi} • ${widget.hareket.depoAdi}'),
            const SizedBox(height: 16),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: 'Giris',
                  label: Text('Giriş'),
                  icon: Icon(Icons.add),
                ),
                ButtonSegment(
                  value: 'Cikis',
                  label: Text('Çıkış'),
                  icon: Icon(Icons.remove),
                ),
              ],
              selected: {_tur},
              onSelectionChanged: (secim) =>
                  setState(() => _tur = secim.first),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _miktarController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Miktar'),
              validator: _miktarDogrula,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          onPressed: _kaydet,
          child: const Text('Kaydet'),
        ),
      ],
    );
  }
}
