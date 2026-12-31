import 'dart:async';
import 'package:flutter/material.dart';
import '../models/kategori.dart';
import '../models/urun.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../services/kategori_servisi.dart';
import '../services/urun_servisi.dart';
import 'urun_detay_ekrani.dart';
import 'urun_form_ekrani.dart';

class UrunListesiEkrani extends StatefulWidget {
  final bool baslangicSadeceKritik;

  const UrunListesiEkrani({
    super.key,
    this.baslangicSadeceKritik = false,
  });
  @override
  State<UrunListesiEkrani> createState() => _UrunListesiEkraniState();
}

class _UrunListesiEkraniState extends State<UrunListesiEkrani> {
  final _servis = UrunServisi();
  final _kategoriServisi = KategoriServisi();
  final _aramaController = TextEditingController();
  Timer? _aramaZamanlayici;
  List<Urun> _urunler = [];
  bool _yukleniyor = true;
  String? _hata;

  List<Kategori> _kategoriler = [];
  int? _seciliKategoriId;
  bool _sadeceKritik = false;

  bool get _yoneticiMi => AuthService.instance.aktifOturum?.yoneticiMi ?? false;

  List<Urun> get _gorunenUrunler => _urunler.where((urun) {
        if (_sadeceKritik && !urun.kritikSeviyede) return false;
        if (_seciliKategoriId != null && urun.kategoriId != _seciliKategoriId) {
          return false;
        }
        return true;
      }).toList();

  @override
  void initState() {
    super.initState();
    _sadeceKritik = widget.baslangicSadeceKritik;
    _yukle();
    _kategorileriYukle();
  }

  @override
  void dispose() {
    _aramaZamanlayici?.cancel();
    _aramaController.dispose();
    super.dispose();
  }

  Future<void> _yukle() async {
    setState(() {
      _yukleniyor = true;
      _hata = null;
    });
    try {
      final urunler = await _servis.listele(arama: _aramaController.text);
      if (!mounted) return;
      setState(() {
        _urunler = urunler;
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

  Future<void> _kategorileriYukle() async {
    try {
      final kategoriler = await _kategoriServisi.listele();
      if (!mounted) return;
      setState(() => _kategoriler = kategoriler);
    } on ApiException {
      // Kategoriler gelmezse sadece kategori çipleri görünmez; liste çalışmaya devam eder.
    }
  }

  void _aramaDegisti(String metin) {
    _aramaZamanlayici?.cancel();
    _aramaZamanlayici = Timer(const Duration(milliseconds: 400), _yukle);
  }

  void _filtreleriTemizle() {
    setState(() {
      _seciliKategoriId = null;
      _sadeceKritik = false;
    });
  }

  Future<void> _detayaGit(Urun urun) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => UrunDetayEkrani(urun: urun)),
    );
    if (mounted) _yukle();
  }

  Future<void> _yeniUrunEkle() async {
    final eklenen = await Navigator.of(context).push<Urun>(
      MaterialPageRoute(builder: (_) => const UrunFormEkrani()),
    );
    if (eklenen != null && mounted) {
      _yukle();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_yoneticiMi ? 'Ürünler' : 'Stok Sorgula')),
      floatingActionButton: _yoneticiMi
          ? FloatingActionButton.extended(
              onPressed: _yeniUrunEkle,
              icon: const Icon(Icons.add),
              label: const Text('Yeni Ürün'),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _aramaController,
              onChanged: _aramaDegisti,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                hintText: 'Ürün adı veya kodu ile ara',
                prefixIcon: Icon(Icons.search),
              ),
            ),
          ),
          _filtreCubugu(),
          Expanded(child: _icerik()),
        ],
      ),
    );
  }

  Widget _filtreCubugu() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Row(
        children: [
          FilterChip(
            label: const Text('Sadece kritik'),
            avatar: const Icon(Icons.warning_amber_rounded, size: 18),
            selected: _sadeceKritik,
            onSelected: (secili) => setState(() => _sadeceKritik = secili),
          ),
          const SizedBox(width: 8),
          ChoiceChip(
            label: const Text('Tümü'),
            selected: _seciliKategoriId == null,
            onSelected: (_) => setState(() => _seciliKategoriId = null),
          ),
          for (final kategori in _kategoriler) ...[
            const SizedBox(width: 8),
            ChoiceChip(
              label: Text(kategori.ad),
              selected: _seciliKategoriId == kategori.id,
              onSelected: (_) =>
                  setState(() => _seciliKategoriId = kategori.id),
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
    if (_urunler.isEmpty) {
      return const Center(child: Text('Ürün bulunamadı.'));
    }

    final urunler = _gorunenUrunler;
    if (urunler.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Seçili filtrelere uyan ürün yok.'),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _filtreleriTemizle,
              icon: const Icon(Icons.filter_alt_off_outlined),
              label: const Text('Filtreleri temizle'),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _yukle,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
        itemCount: urunler.length,
        separatorBuilder: (context, index) => const SizedBox(height: 8),
        itemBuilder: (context, index) => _urunKarti(urunler[index]),
      ),
    );
  }

  Widget _urunKarti(Urun urun) {
    final kritik = urun.kritikSeviyede;
    final Color renk =
        kritik ? Colors.orange : Theme.of(context).colorScheme.primary;
    final stokluDepolar = urun.depoStoklari.where((d) => d.miktar > 0).toList();
    final depoBilgisi = stokluDepolar.isEmpty
        ? ''
        : ' • ${stokluDepolar.map((d) => d.depoAdi).join(', ')}';
    final kritikDepolar = urun.kritikDepolar;
    final kritikOzeti = kritikDepolar.isEmpty
        ? ''
        : '\nKritik: ${kritikDepolar.map((d) => '${d.depoAdi} (${d.miktar}/${d.kritikSeviye})').join(', ')}';

    return Card(
      child: ListTile(
        onTap: () => _detayaGit(urun),
        leading: CircleAvatar(
          backgroundColor: renk.withValues(alpha: 0.15),
          child: Icon(
            kritik ? Icons.warning_amber_rounded : Icons.inventory_2_outlined,
            color: renk,
          ),
        ),
        title: Text(
          urun.ad,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          '${urun.urunKodu} • ${urun.kategoriAdi}$depoBilgisi$kritikOzeti',
        ),
        isThreeLine: kritikDepolar.isNotEmpty,
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '${urun.mevcutMiktar}',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: renk,
              ),
            ),
            Text(
              kritik ? 'Kritik' : 'adet',
              style: TextStyle(
                fontSize: 12,
                color: kritik ? renk : Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}