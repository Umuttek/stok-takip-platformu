import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/kayit_talebi.dart';
import '../models/stok_talebi.dart';
import '../services/api_service.dart';
import '../services/kayit_talebi_servisi.dart';
import '../services/stok_talebi_servisi.dart';
import 'stok_talep_detay_ekrani.dart';

class YoneticiTaleplerEkrani extends StatefulWidget {
  final int baslangicSekme;
  final String? baslangicDurum;

  const YoneticiTaleplerEkrani({
    super.key,
    this.baslangicSekme = 0,
    this.baslangicDurum,
  });

  @override
  State<YoneticiTaleplerEkrani> createState() => _YoneticiTaleplerEkraniState();
}

class _YoneticiTaleplerEkraniState extends State<YoneticiTaleplerEkrani>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _stokServisi = StokTalebiServisi();
  final _kayitServisi = KayitTalebiServisi();

  List<StokTalebi> _stokTalepleri = [];
  List<KayitTalebi> _kayitTalepleri = [];
  String? _durumFiltre;
  bool _yukleniyor = true;
  String? _hata;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.baslangicSekme.clamp(0, 1),
    );
    _durumFiltre = widget.baslangicDurum;
    _yukle();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _yukle() async {
    setState(() {
      _yukleniyor = true;
      _hata = null;
    });
    try {
      final sonuclar = await Future.wait([
        _stokServisi.listele(),
        _kayitServisi.listele(),
      ]);
      if (!mounted) return;
      final stoklar = sonuclar[0] as List<StokTalebi>;
      final kayitlar = sonuclar[1] as List<KayitTalebi>;

      setState(() {
        _stokTalepleri = stoklar;
        _kayitTalepleri = kayitlar;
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

  int get _bekleyenStok =>
      _stokTalepleri.where((t) => t.beklemedeMi).length;
  int get _bekleyenKayit =>
      _kayitTalepleri.where((t) => t.beklemedeMi).length;

  List<StokTalebi> get _filtrelenmisStoklar => _durumFiltre == null
      ? _stokTalepleri
      : _stokTalepleri.where((t) => t.durum == _durumFiltre).toList();

  List<KayitTalebi> get _filtrelenmisKayitlar => _durumFiltre == null
      ? _kayitTalepleri
      : _kayitTalepleri.where((t) => t.durum == _durumFiltre).toList();

  Future<void> _stokDetayAc(StokTalebi talep) async {
    final guncellendi = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => StokTalepDetayEkrani(talepId: talep.id),
      ),
    );
    if (guncellendi == true && mounted) {
      _yukle();
    }
  }

  Future<void> _stokReddet(StokTalebi talep) async {
    final onay = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Stok Talebini Reddet'),
        content: Text(
          '"${talep.urunAdi}" (${talep.miktar} adet — ${talep.depoAdi}) talebi reddedilsin mi?',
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

    try {
      await _stokServisi.reddet(talep.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Stok talebi reddedildi.')),
      );
      _yukle();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.mesaj)));
    }
  }

  Future<void> _kayitOnayla(KayitTalebi talep) async {
    final onay = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Kayıt Talebini Onayla'),
        content: Text(
          '"${talep.adSoyad}" için otomatik olarak Çalışan hesabı (@stoktakip.com) ve varsayılan şifre oluşturulacak. Onaylıyor musunuz?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Onayla ve Hesap Aç'),
          ),
        ],
      ),
    );
    if (onay != true || !mounted) return;

    try {
      final onaylanan = await _kayitServisi.onayla(talep.id);
      if (!mounted) return;
      await _hesapBilgileriDialogGoster(onaylanan);
      if (mounted) _yukle();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.mesaj)));
    }
  }

  String _epostaGovdesi(KayitTalebi talep) =>
      'Merhaba ${talep.adSoyad},\n\n'
      'Stok Takip Uygulaması için göndermiş olduğunuz kayıt talebi onaylanmıştır. '
      'Aşağıdaki bilgilerle sisteme giriş yapabilirsiniz:\n\n'
      'Kullanıcı Adı: ${talep.olusturulanKullaniciAdi ?? ''}\n'
      'Şifre: ${talep.olusturulanVarsayilanSifre ?? ''}\n\n'
      'ÖNEMLİ UYARI: İlk şifrenizi mutlaka değiştirin, varsayılan kolay şifre oluşturulmuştur.\n\n'
      'İyi çalışmalar dileriz.';

  Future<void> _mailGonder(KayitTalebi talep) async {
    const konu = 'Stok Takip Uygulaması - Hesap Giriş Bilgileriniz';
    final govde = _epostaGovdesi(talep);

    // 1) Önce cihazdaki varsayılan e-posta uygulamasını (Gmail vb.) dene.
    final mailtoUri = Uri(
      scheme: 'mailto',
      path: talep.eposta.trim(),
      query:
          'subject=${Uri.encodeComponent(konu)}&body=${Uri.encodeComponent(govde)}',
    );

    bool acildi = false;
    try {
      if (await canLaunchUrl(mailtoUri)) {
        acildi = await launchUrl(
          mailtoUri,
          mode: LaunchMode.externalApplication,
        );
      }
    } catch (_) {
      acildi = false;
    }

    // 2) Mail uygulaması yoksa/açılmazsa web'deki gibi Gmail web taslağını aç.
    if (!acildi) {
      final gmailWebUri = Uri.parse(
        'https://mail.google.com/mail/?view=cm&fs=1'
        '&to=${Uri.encodeComponent(talep.eposta.trim())}'
        '&su=${Uri.encodeComponent(konu)}'
        '&body=${Uri.encodeComponent(govde)}',
      );
      try {
        acildi = await launchUrl(
          gmailWebUri,
          mode: LaunchMode.externalApplication,
        );
      } catch (_) {
        acildi = false;
      }
    }

    if (!acildi && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'E-posta uygulaması açılamadı. Bilgileri kopyalayarak gönderebilirsiniz.',
          ),
        ),
      );
    }
  }

  Future<void> _hesapBilgileriDialogGoster(KayitTalebi talep) async {
    final metin = _epostaGovdesi(talep);

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: Color(0xFF16A34A)),
            SizedBox(width: 8),
            Expanded(child: Text('Hesap Oluşturuldu')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '"${talep.adSoyad}" için çalışan hesabı oluşturuldu:',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF4F5FB),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Kullanıcı Adı: ${talep.olusturulanKullaniciAdi ?? '-'}',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text('Varsayılan Şifre: ${talep.olusturulanVarsayilanSifre ?? '-'}',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text('İletişim E-posta: ${talep.eposta}',
                      style:
                          TextStyle(color: Colors.grey.shade700, fontSize: 12)),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: metin));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                    content: Text('Giriş bilgileri panoya kopyalandı.')),
              );
            },
            icon: const Icon(Icons.copy_rounded, size: 18),
            label: const Text('Kopyala'),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF4F46E5),
            ),
            onPressed: () => _mailGonder(talep),
            icon: const Icon(Icons.mail_outline_rounded, size: 18),
            label: const Text('Mail Gönder'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Kapat'),
          ),
        ],
      ),
    );
  }

  Future<void> _kayitReddet(KayitTalebi talep) async {
    final onay = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Kayıt Talebini Reddet'),
        content: Text(
          '"${talep.adSoyad}" (${talep.eposta}) kayıt talebi reddedilsin mi?',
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

    try {
      await _kayitServisi.reddet(talep.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kayıt talebi reddedildi.')),
      );
      _yukle();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.mesaj)));
    }
  }

  String _tarih(DateTime t) {
    String iki(int s) => s.toString().padLeft(2, '0');
    return '${iki(t.day)}.${iki(t.month)}.${t.year} ${iki(t.hour)}:${iki(t.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Talepler'),
        actions: [
          IconButton(
            onPressed: _yukleniyor ? null : _yukle,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Yenile',
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Stok Talepleri'),
                  if (_bekleyenStok > 0) ...[
                    const SizedBox(width: 6),
                    _sayacBalonu(_bekleyenStok, const Color(0xFFE11D48)),
                  ],
                ],
              ),
            ),
            Tab(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Kayıt Talepleri'),
                  if (_bekleyenKayit > 0) ...[
                    const SizedBox(width: 6),
                    _sayacBalonu(_bekleyenKayit, const Color(0xFFF59E0B)),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          _filtreCubugu(),
          Expanded(
            child: _yukleniyor
                ? const Center(child: CircularProgressIndicator())
                : _hata != null
                    ? _hataGorunumu()
                    : TabBarView(
                        controller: _tabController,
                        children: [
                          _stokTalepleriSekmesi(),
                          _kayitTalepleriSekmesi(),
                        ],
                      ),
          ),
        ],
      ),
    );
  }

  Widget _filtreCubugu() {
    const secenekler = [
      (deger: null, etiket: 'Tümü'),
      (deger: 'Beklemede', etiket: 'Beklemede'),
      (deger: 'Onaylandi', etiket: 'Onaylandı'),
      (deger: 'Reddedildi', etiket: 'Reddedildi'),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Row(
        children: [
          for (var i = 0; i < secenekler.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            ChoiceChip(
              label: Text(secenekler[i].etiket),
              selected: _durumFiltre == secenekler[i].deger,
              onSelected: (_) =>
                  setState(() => _durumFiltre = secenekler[i].deger),
            ),
          ],
        ],
      ),
    );
  }

  Widget _hataGorunumu() {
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

  Widget _stokTalepleriSekmesi() {
    final liste = _filtrelenmisStoklar;
    if (liste.isEmpty) {
      return RefreshIndicator(
        onRefresh: _yukle,
        child: ListView(
          children: const [
            SizedBox(height: 80),
            Center(child: Text('Gösterilecek stok talebi bulunmuyor.')),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _yukle,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: liste.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (_, i) => _stokTalepKarti(liste[i]),
      ),
    );
  }

  Widget _stokTalepKarti(StokTalebi t) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _stokDetayAc(t),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      t.urunAdi,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  _durumRozeti(t.durum, t.durumMetni,
                      kismiOnay: t.kismiOnaylandiMi),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '${t.depoAdi} • ${t.kabulOzeti}',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: t.kismiOnaylandiMi
                      ? const Color(0xFF0284C7)
                      : const Color(0xFF4F46E5),
                ),
              ),
              if (t.kismiOnaylandiMi) ...[
                const SizedBox(height: 4),
                Text(
                  'Kısmi onay: ${t.miktar} adet talebin ${t.onaylananMiktar} adedi temin edildi.',
                  style: const TextStyle(
                    color: Color(0xFF0369A1),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 4),
              Text(
                '${t.urunKodu}'
                '${t.talepSahibiAdSoyad.isNotEmpty ? ' • ${t.talepSahibiAdSoyad}' : ''}'
                ' • ${_tarih(t.talepTarihi)}',
                style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
              ),
              if (t.beklemedeMi) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF0D9488),
                        ),
                        onPressed: () => _stokDetayAc(t),
                        icon: const Icon(Icons.inventory_rounded, size: 18),
                        label: const Text('İncele & Temin Et'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFE11D48),
                        side: const BorderSide(color: Color(0xFFE11D48)),
                      ),
                      onPressed: () => _stokReddet(t),
                      child: const Text('Reddet'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _kayitTalepleriSekmesi() {
    final liste = _filtrelenmisKayitlar;
    if (liste.isEmpty) {
      return RefreshIndicator(
        onRefresh: _yukle,
        child: ListView(
          children: const [
            SizedBox(height: 80),
            Center(child: Text('Gösterilecek kayıt talebi bulunmuyor.')),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _yukle,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: liste.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (_, i) => _kayitTalepKarti(liste[i]),
      ),
    );
  }

  Widget _kayitTalepKarti(KayitTalebi t) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    t.adSoyad,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                _durumRozeti(t.durum, t.durumMetni),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(Icons.email_outlined,
                    size: 15, color: Colors.grey.shade600),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(t.eposta,
                      style:
                          TextStyle(color: Colors.grey.shade800, fontSize: 13)),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(Icons.phone_outlined,
                    size: 15, color: Colors.grey.shade600),
                const SizedBox(width: 6),
                Text(t.iletisimNumarasi,
                    style:
                        TextStyle(color: Colors.grey.shade700, fontSize: 13)),
                const Spacer(),
                Text(_tarih(t.talepTarihi),
                    style:
                        TextStyle(color: Colors.grey.shade500, fontSize: 12)),
              ],
            ),
            if (t.onaylandiMi &&
                (t.olusturulanKullaniciAdi ?? '').isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF16A34A).withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Kullanıcı: ${t.olusturulanKullaniciAdi}',
                            style: const TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 12),
                          ),
                          if ((t.olusturulanVarsayilanSifre ?? '').isNotEmpty)
                            Text(
                              'Şifre: ${t.olusturulanVarsayilanSifre}',
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 12),
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        final bilgi = _epostaGovdesi(t);
                        Clipboard.setData(ClipboardData(text: bilgi));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text('Hesap bilgileri kopyalandı.')),
                        );
                      },
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      tooltip: 'Bilgileri Kopyala',
                    ),
                    IconButton(
                      onPressed: () => _mailGonder(t),
                      icon: const Icon(Icons.mail_outline_rounded,
                          size: 20, color: Color(0xFF4F46E5)),
                      tooltip: 'E-posta ile Gönder',
                    ),
                  ],
                ),
              ),
            ],
            if (t.beklemedeMi) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF16A34A),
                      ),
                      onPressed: () => _kayitOnayla(t),
                      icon: const Icon(Icons.check_rounded, size: 18),
                      label: const Text('Onayla & Hesap Aç'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFE11D48),
                      side: const BorderSide(color: Color(0xFFE11D48)),
                    ),
                    onPressed: () => _kayitReddet(t),
                    child: const Text('Reddet'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _sayacBalonu(int sayi, Color renk) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: renk,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        '$sayi',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w800,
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
