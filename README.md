# Stok Takip Platformu

Bu projede amaç, ürün ve malzemelerin stok durumlarını takip etmek, stok giriş-çıkış işlemlerini yönetmek ve depo süreçlerini kolaylaştırmaktır.
Bu proje, depo çalışanları ve yöneticilerin ürün/parça stoklarını merkezi bir sistem üzerinden takip edebilmesini, stok giriş-çıkış işlemlerini kaydedebilmesini sağlayan ağ tabanlı bir uygulamadır. ASP.NET Core Razor Pages ve Web API kullanılarak geliştirilmiştir.

## Temel Özellikler
- Ürün ve kategori yönetimi
- Stok giriş ve çıkış kayıtları
- Depo ve malzeme talebi yönetimi
- Kritik stok seviyesi uyarıları
- Kullanıcı girişi ve rol bazlı yetkilendirme
- Web ve mobil uygulama arasında API üzerinden veri paylaşımı
## Kullanılacak Teknolojiler
- ASP.NET Core Razor Pages & Web API
- Entity Framework Core
- PostgreSQL
- Swagger
## Kurulum - İlk Hafta
Projeyi .NET 10 ve PostgreSQL ile geliştiriyoruz. Çalıştırmak için ikisinin de bilgisayarda kurulu olması gerekiyor.
İlk olarak pgAdmin'de StokTakipDb adında bir veritabanı oluşturduk. Veritabanı şifremizin GitHub'a gitmemesi için bağlantı bilgisini appsettings.json'a yazmadık, user-secrets ile kendi bilgisayarımızda sakladık. Projeyi çalıştırmak isteyen biri proje klasöründe şu komutu kendi şifresiyle çalıştırmalı:
    dotnet user-secrets set "ConnectionStrings:DefaultConnection" "Host=localhost;Port=5432;Database=StokTakipDb;Username=postgres;Password=sifreniz"
Sonrasında dotnet run komutuyla proje çalışıyor.
Şu an tablolarımızın sadece C# sınıflarını yazdık, veritabanında henüz oluşmadılar. Migration işlemlerini 2. haftada yapacağız.

## Web API

Web API, api klasöründe ayrı bir proje olarak duruyor ve web sitesiyle aynı veritabanını kullanıyor. Veritabanı tablolarını web projesindeki migration'lar oluşturuyor, bu yüzden önce web klasöründe `dotnet ef database update` çalıştırılmalı.

API'nin de kendi gizli ayarları var. api klasöründe şu komutları çalıştırıyoruz:

    dotnet user-secrets set "ConnectionStrings:DefaultConnection" "Host=localhost;Port=5432;Database=StokTakipDb;Username=postgres;Password=sifreniz"
    dotnet user-secrets set "Jwt:Anahtar" "en-az-32-karakterlik-uzun-bir-gizli-anahtar"

Sonra `dotnet run` ile API'yi başlatıyoruz. Swagger arayüzü şu adreste açılıyor:

    http://localhost:5237/swagger

Uç noktaların çoğu giriş gerektiriyor. Swagger'da önce `POST /api/auth/giris` ile giriş yapıp dönen token'ı kopyalıyoruz, sonra sağ üstteki Authorize butonuna yapıştırıyoruz. Bundan sonra diğer uç noktaları test edebiliyoruz.

### Uç noktalar

Ürünler (ekleme, güncelleme ve silme yalnızca Yönetici rolüne açık):
- GET /api/urunler: Ürünleri listeler, `arama` parametresiyle ada veya koda göre arar
- GET /api/urunler/{id}: Tek ürünü depo stoklarıyla getirir
- GET /api/urunler/kritik: Kritik stok seviyesindeki ürünleri listeler
- POST /api/urunler: Yeni ürün ekler
- PUT /api/urunler/{id}: Ürünü günceller
- DELETE /api/urunler/{id}: Stoğu sıfır olan ürünü siler

Stok hareketleri (güncelleme ve silme yalnızca Yönetici rolüne açık):
- GET /api/stok-hareketleri: Hareketleri listeler, `urunId` ve `depoId` ile filtrelenebilir
- GET /api/stok-hareketleri/{id}: Tek hareketi getirir
- POST /api/stok-hareketleri: Stok girişi veya çıkışı ekler
- PUT /api/stok-hareketleri/{id}: Hareketi günceller, stok miktarlarını yeniden hesaplar
- DELETE /api/stok-hareketleri/{id}: Hareketi siler, stok eksiye düşecekse izin vermez