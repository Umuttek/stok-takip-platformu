import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../services/kayit_talebi_servisi.dart';
import '../tema/uygulama_tema.dart';

class KayitTalebiEkrani extends StatefulWidget {
  const KayitTalebiEkrani({super.key});

  @override
  State<KayitTalebiEkrani> createState() => _KayitTalebiEkraniState();
}

class _KayitTalebiEkraniState extends State<KayitTalebiEkrani> {
  final _formKey = GlobalKey<FormState>();
  final _servis = KayitTalebiServisi();
  final _adSoyadCtrl = TextEditingController();
  final _telefonCtrl = TextEditingController();
  final _epostaCtrl = TextEditingController();

  bool _gonderiliyor = false;
  bool _talepGonderildi = false;
  String? _hata;

  @override
  void dispose() {
    _adSoyadCtrl.dispose();
    _telefonCtrl.dispose();
    _epostaCtrl.dispose();
    super.dispose();
  }

  String? _adSoyadDogrula(String? deger) {
    final metin = (deger ?? '').trim();
    if (metin.isEmpty) return 'Ad soyad zorunludur.';
    if (metin.length < 2 || metin.length > 100) {
      return 'Ad soyad 2-100 karakter arasında olmalıdır.';
    }
    return null;
  }

  String? _telefonDogrula(String? deger) {
    final metin = (deger ?? '').trim();
    if (metin.isEmpty) return 'İletişim numarası zorunludur.';
    final desen = RegExp(r'^[0-9+\-\s()]{7,30}$');
    if (!desen.hasMatch(metin)) {
      return 'Geçerli bir iletişim numarası girin.';
    }
    return null;
  }

  String? _epostaDogrula(String? deger) {
    final metin = (deger ?? '').trim();
    if (metin.isEmpty) return 'E-posta adresi zorunludur.';
    final desen = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
    if (!desen.hasMatch(metin)) {
      return 'Geçerli bir e-posta adresi girin.';
    }
    return null;
  }

  Future<void> _talebiGonder() async {
    if (_gonderiliyor) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _gonderiliyor = true;
      _hata = null;
    });

    try {
      await _servis.olustur(
        adSoyad: _adSoyadCtrl.text.trim(),
        iletisimNumarasi: _telefonCtrl.text.trim(),
        eposta: _epostaCtrl.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _gonderiliyor = false;
        _talepGonderildi = true;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _gonderiliyor = false;
        _hata = e.mesaj;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final renkler = Theme.of(context).colorScheme;
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.arrow_back_rounded,
                      color: Colors.white),
                  tooltip: 'Geri',
                ),
              ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.18),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.person_add_alt_1_rounded,
                                size: 44, color: Colors.white),
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'Kayıt Talebi Gönder',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 26,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Hesap açılışı için bilgilerinizi yöneticinize iletin.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.85),
                            ),
                          ),
                          const SizedBox(height: 24),
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: _talepGonderildi
                                  ? _basariGorunumu()
                                  : _formGorunumu(renkler),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _basariGorunumu() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF16A34A).withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_circle_rounded,
              size: 48,
              color: Color(0xFF16A34A),
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Kayıt Talebiniz Alındı',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: Color(0xFF16A34A),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Hesap açılış işlemleriniz tamamlandığında yöneticiniz sizinle iletişime geçecektir.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.grey.shade700, height: 1.4),
        ),
        const SizedBox(height: 24),
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Giriş Ekranına Dön'),
        ),
      ],
    );
  }

  Widget _formGorunumu(ColorScheme renkler) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _adSoyadCtrl,
            textInputAction: TextInputAction.next,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Ad Soyad',
              hintText: 'Örn: Ahmet Yılmaz',
              prefixIcon: Icon(Icons.person_outline),
            ),
            validator: _adSoyadDogrula,
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _telefonCtrl,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'İletişim Numarası',
              hintText: 'Örn: 0555 123 45 67',
              prefixIcon: Icon(Icons.phone_outlined),
            ),
            validator: _telefonDogrula,
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _epostaCtrl,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _talebiGonder(),
            decoration: const InputDecoration(
              labelText: 'E-posta Adresi',
              hintText: 'ornek@eposta.com',
              prefixIcon: Icon(Icons.email_outlined),
              helperText:
                  'Hesabınız onaylandığında giriş bilgileriniz bu adrese iletilecektir.',
              helperMaxLines: 2,
            ),
            validator: _epostaDogrula,
          ),
          if (_hata != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: renkler.errorContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(Icons.error_outline, color: renkler.error, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _hata!,
                      style: TextStyle(color: renkler.onErrorContainer),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 22),
          ElevatedButton(
            onPressed: _gonderiliyor ? null : _talebiGonder,
            child: _gonderiliyor
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: UygulamaTema.anaRenk,
                    ),
                  )
                : const Text('Talebi Gönder'),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'Zaten hesabınız var mı?',
                style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Giriş Yap'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
