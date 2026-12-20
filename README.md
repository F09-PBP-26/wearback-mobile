# WearBack Mobile

**"Wear It Back, Give It Back"**

[![Unduh APK v1.0.0](https://img.shields.io/badge/Unduh_APK-v1.0.0-2EA043?style=for-the-badge&logo=android&logoColor=white)](https://github.com/F09-PBP-26/wearback-mobile/releases/download/v1.0.0/app-release.apk)
[![GitHub Release v1.0.0](https://img.shields.io/badge/Release-v1.0.0-1F6FEB?style=for-the-badge&logo=github&logoColor=white)](https://github.com/F09-PBP-26/wearback-mobile/releases/tag/v1.0.0)
[![Bitrise Public Install](https://img.shields.io/badge/Bitrise-Install_APK-683D87?style=for-the-badge&logo=bitrise&logoColor=white)](https://app.bitrise.io/app/27dea2b3-c0de-435c-8a4c-eebfb332ecd8/installable-artifacts/9a77ba3d0fc25433/public-install-page/9f6068a53247778bde409321fd38011e)

### Video Promosi

https://github.com/user-attachments/assets/30e83c6e-965e-41c2-9280-bccd05a0eb79

WearBack adalah platform marketplace pakaian preloved yang membantu pengguna menjual pakaian yang masih layak pakai dengan mudah, sekaligus memberi kesempatan kedua bagi fashion item untuk terus dipakai. Pakaian yang menumpuk di lemari dapat menjadi penghasilan tambahan bagi penjual dan pilihan fashion yang lebih terjangkau serta ramah lingkungan bagi pembeli. Versi mobile melanjutkan cakupan website: katalog/listing pakaian, lelang, transaksi, ulasan dan rating, pencarian titik drop-off, serta autentikasi dan profil.

WearBack Mobile merupakan aplikasi Flutter yang terhubung ke [situs web WearBack](https://hudzaifah51-wearback.pws.cs.ui.ac.id). Data aplikasi dikelola oleh backend Django yang sama dengan situs web dan diakses melalui web service **Django REST Framework (DRF)** serta endpoint sesi Django terkait.

Proyek ini dibuat untuk memenuhi tugas **Proyek Akhir Semester - Pemrograman Berbasis Platform (CSGE602022)**, Fakultas Ilmu Komputer, Universitas Indonesia, Semester Gasal 2026/2027, dengan tema **Sustainable Living** (subtema: **Slow Fashion & Conscious Shopping**).

## Anggota Kelompok

| Nama | NPM |
| --- | --- |
| Niccola Geraldo Winaryo Durand | 2506619070 |
| Fathir Azka Dillafah | 2506539523 |
| Hudzaifah | 2506622840 |
| Albert Timmothy Ariajaya (Project Manager) | 2506656381 |
| Lynorexly Imanuel Tatipikalawan | 2506546932 |

## Daftar Modul & Pembagian Kerja

Pembagian mobile mengikuti modul website yang sudah dikerjakan. Auction merupakan tambahan tanggung jawab Hudzaifah (Uza), bukan pengganti fokus marketplace atau modul anggota lainnya.

| No. | Modul | Tanggung Jawab | PIC |
| --- | --- | --- | --- |
| 1 | Autentikasi & Profil, serta Auction | Registrasi, login, logout, profil, dan integrasi sesi pengguna; tambahan fokus auction mencakup halaman lelang, penawaran, riwayat penawaran, waktu berakhir, serta hasil lelang yang ditentukan backend. | Hudzaifah (Uza) |
| 2 | Katalog & Listing Pakaian | Menampilkan, mencari, dan memfilter pakaian; detail produk; membuat, mengubah, dan menghapus listing milik penjual sesuai aturan backend. | Niccola Geraldo Winaryo Durand |
| 3 | Ulasan & Rating Penjual | Menambah ulasan setelah transaksi completed; melihat, mengedit, menghapus, dan memfilter ulasan milik pengguna; menampilkan rating sesuai data backend. | Albert Timmothy Ariajaya |
| 4 | Transaksi & Riwayat | Keranjang, checkout, detail pesanan, alur pembayaran, status pesanan, serta riwayat pembelian dan penjualan. | Fathir Azka Dillafah |
| 5 | Lokasi Drop-off & Pengiriman | Menampilkan dan mencari titik drop-off/mitra pengiriman terdekat berdasarkan lokasi, termasuk integrasi peta dan data lokasi sesuai backend website. | Lynorexly Imanuel Tatipikalawan |

Setiap PIC bertanggung jawab atas halaman Flutter modulnya, widget layout dan input, event handling, pemanggilan API secara asinkron, serta pengolahan respons JSON. PIC juga mengembangkan endpoint DRF modul terkait, termasuk serializer dan view/viewset, di repositori Django.

### Batas Tanggung Jawab Antarmodul

- **Katalog & Listing** menyediakan data pakaian yang digunakan transaksi, ulasan, dan auction. PIC modul lain menggunakan relasi atau ID listing dari backend.
- **Transaksi & Riwayat** mengelola pembelian serta status pesanan. **Ulasan & Rating** memeriksa transaksi milik pembeli dengan status completed sebelum menerima ulasan.
- **Ulasan & Rating** menjadi tanggung jawab Albert; halaman katalog dapat memakai ringkasan rating dari endpoint ulasan tanpa memindahkan kepemilikan modul.
- **Autentikasi & Profil** menyediakan sesi pengguna bersama untuk seluruh modul. Setiap endpoint tetap memeriksa izin dan kepemilikan data.
- **Auction** menjadi tambahan fokus Uza. Validitas penawaran, waktu berakhir, dan hasil lelang ditentukan backend; integrasi transaksi hasil lelang dikoordinasikan dengan Fathir.
- **Lokasi Drop-off & Pengiriman** menyediakan pencarian lokasi; pengelolaan pesanan tetap berada di modul transaksi.

## Sumber Data

- **Backend utama:** proyek [WearBack Django](https://github.com/F09-PBP-26/wearback), yang digunakan bersama oleh situs web dan aplikasi mobile.
- **Data aplikasi:** akun, profil, listing pakaian, transaksi, ulasan/rating, data drop-off, serta lelang dan penawaran diakses melalui backend Django dan endpoint DRF.
- **Peta/lokasi:** OpenStreetMap (tile peta melalui `flutter_map` dan pencarian titik terdekat via Overpass API dengan fallback mirror) bersama `geolocator` dan `latlong2`, serta sinkronisasi alamat drop-off tersimpan dengan backend melalui `/api/v1/dropoff/`.
- **Data produk awal:** website menggunakan dataset sintetis listing pakaian yang di-seed ke database. Aplikasi mobile membaca data backend, bukan menyalin dataset statis ke kode Flutter.
- **Data pengujian:** data contoh disiapkan di backend agar alur situs web dan mobile dapat diuji menggunakan sumber data yang sama. Data statis di Flutter tidak digunakan sebagai pengganti integrasi API.

## Peran Pengguna

1. **Pengguna Umum (belum login)** dapat melihat listing dan informasi publik sesuai izin backend; transaksi dan data kontak pribadi memerlukan login.
2. **Pembeli** dapat menjelajahi pakaian, bertransaksi, melihat riwayat pembelian, memberi ulasan setelah transaksi completed, mencari drop-off, dan mengikuti auction.
3. **Penjual** dapat mengelola listing miliknya, memproses pesanan, melihat ulasan pembeli, serta menggunakan fitur auction sesuai aturan backend.

Pembeli dan penjual merupakan peran dalam penggunaan fitur; satu akun dapat melakukan keduanya. Backend memeriksa autentikasi, kepemilikan data, dan izin tindakan pada setiap permintaan yang memerlukannya.

## Alur Pengintegrasian Data

Integrasi dirancang menggunakan Flutter sebagai antarmuka mobile dan Django REST Framework pada situs web PWS sebagai penyedia API. Seluruh perubahan data akan disimpan di backend yang sama agar dapat dibaca kembali melalui situs web maupun aplikasi mobile.

```text
Interaksi pengguna pada halaman Flutter
    -> Permintaan HTTP asinkron ke endpoint DRF pada PWS
    -> Pemeriksaan autentikasi, izin, dan validasi data di Django
    -> Pembacaan atau perubahan database bersama
    -> Respons JSON dari serializer DRF
    -> Pengolahan model Dart dan pembaruan tampilan Flutter
```

### Pembacaan dan Perubahan Data

1. Flutter meminta data melalui endpoint modul, misalnya listing pakaian, daftar ulasan, titik drop-off, detail lelang, atau riwayat transaksi.
2. View/viewset DRF memeriksa akses, mengambil data dari database, dan mengembalikan JSON melalui serializer.
3. Flutter mengolah JSON menjadi model Dart dan menampilkan hasilnya, termasuk kondisi memuat, data kosong, dan kegagalan permintaan.
4. Untuk tindakan seperti membuat listing, mengirim ulasan, mengajukan penawaran, atau mengubah profil, Flutter mengirimkan data melalui metode HTTP sesuai kontrak endpoint.
5. Backend memvalidasi permintaan dan menyimpan perubahan. Flutter menggunakan respons atau memuat ulang data terkait untuk memperbarui tampilan.

Katalog publik menggunakan `/api/v1/listings/` tanpa login. Alamat backend diambil dari `WEARBACK_API_BASE_URL` saat build, dengan nilai bawaan situs PWS. Modul akun memakai `/api/auth/register/`, `/api/auth/login/`, `/api/auth/logout/`, dan `/api/auth/profile/`; cookie sesi serta token CSRF dikelola oleh `AuthSession` / `AuthenticatedSession` dan dibagikan ke seluruh modul yang memerlukan autentikasi (listing penjual, lelang, keranjang & transaksi, ulasan, dan alamat drop-off tersimpan) selama aplikasi berjalan. Registrasi diikuti login agar sesi langsung aktif.

### Integrasi Antarmodul

Penjual mengunggah pakaian melalui modul katalog/listing. Pembeli memilih pakaian dan melakukan checkout melalui modul transaksi. Setelah transaksi completed, pembeli dapat menulis ulasan yang terhubung dengan transaksi dan listing tersebut. Modul lokasi membantu pengguna menemukan titik drop-off/pengiriman. Auction menyediakan alur penawaran tambahan pada marketplace, dengan hasil dari backend yang diintegrasikan ke transaksi sesuai kontrak antarmodul.

Saat demo, data dari website harus dapat dibaca oleh mobile, dan perubahan melalui mobile harus tersimpan di backend yang sama sehingga dapat dilihat kembali melalui website.

### Daftar Endpoint Terintegrasi

Seluruh modul pada aplikasi mobile telah terintegrasi dengan backend Django menggunakan autentikasi sesi dan proteksi CSRF untuk operasi perubahan data. Sebagian endpoint menggunakan awalan `/api/v1/`, sementara modul autentikasi, lelang, dan daftar ulasan menggunakan awalan `/api/`, serta beberapa aksi spesifik (pembayaran demo Insta Bayar dan form CRUD ulasan) memanfaatkan endpoint sesi Django secara langsung sesuai konfigurasi di [`lib/core/config/api_config.dart`](lib/core/config/api_config.dart).

| Modul | Metode | Endpoint | Fungsi | Autentikasi |
| --- | --- | --- | --- | --- |
| Autentikasi & Profil | `POST` | `/api/auth/register/`, `/api/auth/login/`, `/api/auth/logout/` | Registrasi, masuk, dan keluar sesi pengguna | Publik / Sesi login |
| Autentikasi & Profil | `GET`, `PUT`, `PATCH` | `/api/auth/profile/` | Membaca dan memperbarui profil pengguna | Sesi login |
| Katalog & Listing | `GET`, `POST` | `/api/v1/listings/` | Daftar katalog publik (pencarian, filter kategori, paginasi) & membuat listing baru | Publik (`GET`) / Sesi login (`POST`) |
| Katalog & Listing | `GET`, `PUT`, `PATCH`, `DELETE` | `/api/v1/listings/<id>/` | Detail, ubah, dan hapus listing milik penjual | Publik (`GET`) / Pemilik (`PUT`/`PATCH`/`DELETE`) |
| Lelang (Auction) | `GET` | `/api/auctions/`, `/api/auctions/<id>/` | Daftar dan detail barang lelang (pencarian, kategori, urutan, paginasi) | Publik |
| Lelang (Auction) | `GET`, `POST` | `/api/auctions/<id>/bid/`, `/api/auctions/my-bids/`, `/api/auctions/seller-auctions/`, `/api/auctions/<id>/offers/<bid_id>/decision/` | Mengajukan penawaran, riwayat tawaran, daftar lelang penjual, dan persetujuan/penolakan tawaran | Sesi login |
| Keranjang & Transaksi | `GET`, `POST`, `PUT`, `PATCH`, `DELETE` | `/api/v1/cart/`, `/api/v1/cart/add/<listing_id>/`, `/api/v1/cart/update/<item_id>/`, `/api/v1/cart/<item_id>/`, `/api/v1/cart/checkout/` | Kelola keranjang belanja dan checkout pesanan | Sesi login |
| Keranjang & Transaksi | `GET`, `POST` | `/api/v1/transactions/history/`, `/transactions/<id>/pay/`, `/dropoff/<id>/` | Riwayat transaksi, alur pembayaran demo (*Insta Bayar*), dan informasi drop-off pesanan | Sesi login |
| Ulasan & Rating | `GET` | `/api/reviews/`, `/api/reviews/<id>/` | Daftar (paginasi) dan detail ulasan milik pengguna | Sesi login |
| Ulasan & Rating | `POST` | `/reviews/order/<transaction_id>/create/`, `/reviews/<id>/edit/`, `/reviews/<id>/delete/` | Tambah, ubah, dan hapus ulasan untuk transaksi berstatus *completed* | Sesi login |
| Lokasi Drop-off | `GET`, `POST`, `DELETE` | `/api/v1/dropoff/`, `/api/v1/dropoff/<id>/` | Daftar, simpan, dan hapus alamat drop-off tersimpan (sinkron web–mobile) | Sesi login |

Pencarian titik drop-off terdekat pada peta menggunakan OpenStreetMap Overpass API dengan fallback mirror untuk menangani gangguan/rate-limit layanan eksternal.

## Struktur Proyek (`lib/`)

Kode aplikasi di dalam `lib/` disusun dengan pendekatan **feature-first** agar setiap modul memiliki batas kepemilikan yang jelas dan meminimalkan konflik saat pengembangan paralel:

```text
lib/
├── main.dart
├── core/                          # Kode bersama lintas modul (konfigurasi, jaringan, navigasi, widget umum)
│   ├── config/
│   │   ├── api_config.dart
│   │   ├── api_http_client.dart
│   │   ├── api_http_client_stub.dart
│   │   ├── api_http_client_web.dart
│   │   └── image_url.dart
│   ├── navigation/
│   │   └── module_shell.dart
│   ├── network/
│   │   └── authenticated_session.dart
│   └── widgets/
│       ├── module_placeholder.dart
│       └── wearback_top_bar.dart
└── features/                      # Satu direktori per fitur/modul
    ├── account/
    │   ├── models/
    │   │   └── auth_user.dart
    │   ├── screens/
    │   │   ├── account_screen.dart
    │   │   ├── login_register_screen.dart
    │   │   └── profile_edit_screen.dart
    │   └── services/
    │       ├── auth_api_client.dart
    │       └── auth_session.dart
    ├── auctions/
    │   ├── models/
    │   │   └── auction.dart
    │   ├── screens/
    │   │   ├── auction_browsing_screen.dart
    │   │   ├── auction_detail_screen.dart
    │   │   └── seller_auctions_screen.dart
    │   └── services/
    │       └── auction_service.dart
    ├── dropoff/
    │   ├── models/
    │   │   ├── dropoff_place.dart
    │   │   └── saved_dropoff.dart
    │   ├── screens/
    │   │   └── dropoff_screen.dart
    │   └── services/
    │       ├── dropoff_api_service.dart
    │       ├── dropoff_service.dart
    │       ├── osm_tile_http_client.dart
    │       ├── osm_tile_http_client_stub.dart
    │       └── osm_tile_http_client_web.dart
    ├── listings/
    │   ├── models/
    │   │   └── listing.dart
    │   ├── screens/
    │   │   ├── catalog_screen.dart
    │   │   ├── listing_detail_screen.dart
    │   │   └── listing_form_screen.dart
    │   ├── services/
    │   │   └── listing_service.dart
    │   └── widgets/
    │       ├── catalog_item_card.dart
    │       └── listing_display.dart
    ├── reviews/
    │   ├── models/
    │   │   ├── review.dart
    │   │   ├── review_draft.dart
    │   │   ├── review_filter.dart
    │   │   └── review_order.dart
    │   ├── screens/
    │   │   ├── review_form_screen.dart
    │   │   ├── review_list_screen.dart
    │   │   └── review_order_screen.dart
    │   ├── services/
    │   │   └── review_service.dart
    │   └── widgets/
    │       └── review_widgets.dart
    └── transactions/
        ├── models/
        │   ├── cart.dart
        │   ├── format.dart
        │   ├── order.dart
        │   └── wb_colors.dart
        ├── screens/
        │   ├── cart_screen.dart
        │   └── transaction_history_screen.dart
        ├── services/
        │   ├── api_client_carts.dart
        │   ├── api_client_transactions.dart
        │   ├── carts_service.dart
        │   ├── transaction_form_poster.dart
        │   ├── transaction_form_poster_stub.dart
        │   └── transaction_form_poster_web.dart
        └── widgets/
            ├── cart_*.dart
            ├── filter.dart
            └── order_*.dart
```

Konvensi penempatan file:

- **`lib/core/`** menyimpan konfigurasi API, kerangka navigasi utama (`ModuleShell`), dan komponen bersama yang dipakai lebih dari satu fitur.
- **`lib/features/<fitur>/`** mengelompokkan file per modul ke dalam `screens/` (dengan penamaan `*_screen.dart`), `models/`, `services/`, dan `widgets/` sesuai kebutuhan fitur (tidak perlu membuat subfolder kosong sebelum file dibutuhkan).

## Cara Menjalankan Proyek

### Prasyarat

- [Flutter SDK](https://docs.flutter.dev/get-started/install) dengan Dart yang memenuhi batas versi `^3.13.7` pada `pubspec.yaml` (Dart 3.13.7 atau lebih baru, sebelum 4.0.0).
- [Git](https://git-scm.com/).
- Android SDK serta emulator atau perangkat Android yang dapat digunakan oleh Flutter.

### Langkah Instalasi

1. **Klon repositori** dan masuk ke direktori proyek.

   ```bash
   git clone https://github.com/F09-PBP-26/WearBack-Mobile.git
   cd WearBack-Mobile
   ```

2. **Periksa lingkungan pengembangan** dan selesaikan konfigurasi yang diperlukan untuk menjalankan aplikasi Android.

   ```bash
   flutter doctor
   ```

3. **Pasang dependensi.**

   ```bash
   flutter pub get
   ```

4. **Jalankan emulator atau hubungkan perangkat**, lalu periksa perangkat yang tersedia.

   ```bash
   flutter devices
   ```

5. **Jalankan aplikasi.**

   ```bash
   flutter run
   ```

Aplikasi membuka katalog publik dan meminta data dari `https://hudzaifah51-wearback.pws.cs.ui.ac.id/api/v1/listings/` secara bawaan. Untuk memakai backend lain, jalankan dengan `flutter run --dart-define=WEARBACK_API_BASE_URL=https://alamat-backend` (isi alamat dasar, tanpa `/api/v1/`). Jika endpoint belum tersedia, katalog menampilkan pesan gagal dan tombol untuk mencoba lagi. Gunakan bilah navigasi bawah (*bottom navigation bar*) untuk berpindah antarmodul (**Katalog**, **Lelang**, **Pesanan**, dan **Akun**), serta tombol aksi di bagian atas atau halaman terkait untuk membuka **Keranjang**, **Ulasan**, dan **Drop-off**.

Untuk menyiapkan backend lokal, ikuti [petunjuk instalasi pada README Django](https://github.com/F09-PBP-26/wearback/blob/main/README.md). Backend Django dikelola di repositori terpisah.

### Pemeriksaan dan Pengujian

```bash
dart format --line-length 120 .
flutter analyze
flutter test
```

Rangkaian pengujian (`test/`, 20 berkas tes) mencakup konfigurasi API, arsitektur dan navigasi modul, autentikasi, katalog publik dan CRUD listing, lelang, keranjang & transaksi, alur ulasan & rating, serta layanan dan peta lokasi drop-off.

### Membangun APK

```bash
flutter build apk --release
```

APK hasil build berada di `build/app/outputs/flutter-apk/app-release.apk`. Ikon peluncur aplikasi WearBack (Android & iOS) sudah dikonfigurasi, dan workflow GitHub Actions (`.github/workflows/build-apk.yaml`) tersedia untuk membangun APK secara otomatis. APK rilis v1.0.0 dapat diunduh melalui GitHub Releases maupun Bitrise pada bagian **Tautan Terkait** di bawah.

## Tautan Terkait

| Kebutuhan | Tautan atau Status |
| --- | --- |
| Repositori mobile | [WearBack Mobile](https://github.com/F09-PBP-26/WearBack-Mobile) |
| Repositori backend dan situs web | [WearBack Django](https://github.com/F09-PBP-26/wearback) |
| Situs web PWS | [WearBack PWS](https://hudzaifah51-wearback.pws.cs.ui.ac.id) |
| Desain Figma mobile | Belum tersedia; akan ditambahkan setelah rancangan mobile tersedia. |
| Referensi desain dari proyek web | [Figma WearBack PTS](https://ristek.link/PBP2026-F09-Figma); belum diverifikasi mencakup rancangan mobile. |
| APK di GitHub Releases | [v1.0.0 (`app-release.apk`)](https://github.com/F09-PBP-26/wearback-mobile/releases/download/v1.0.0/app-release.apk) ([Halaman Rilis](https://github.com/F09-PBP-26/wearback-mobile/releases/tag/v1.0.0)) |
| APK di Bitrise | [Bitrise Public Install Page](https://app.bitrise.io/app/27dea2b3-c0de-435c-8a4c-eebfb332ecd8/installable-artifacts/9a77ba3d0fc25433/public-install-page/9f6068a53247778bde409321fd38011e) |
| Video promosi (bonus) | [Video Promosi WearBack Mobile](https://github.com/user-attachments/assets/30e83c6e-965e-41c2-9280-bccd05a0eb79) |

## Tahapan Pengumpulan

| Tahap | Tenggat (WIB) | Target |
| --- | --- | --- |
| Checkpoint 1 | 20 November 2026, 23.59 | Repositori dan README, pembagian modul, daftar endpoint DRF yang sudah berjalan, serta halaman tiap modul dengan navigasi. Tautan Figma dan APK boleh menyusul. |
| Pengumpulan akhir | 9 Desember 2026, 23.59 | Seluruh modul terintegrasi dengan API sesuai desain, tautan Figma dan APK dilengkapi, serta APK dirilis di GitHub Releases dan Bitrise. Video promosi ditambahkan bila mengerjakan bonus. |

## Pengungkapan Penggunaan AI (*AI Disclosure*)

Dalam pengembangan **WearBack Mobile**, tim memanfaatkan alat bantu berbasis AI generatif sebagai asisten pengembangan untuk membantu eksplorasi solusi, pembuatan kerangka kode (*scaffolding*), *refactoring*, *debugging* integrasi API/CORS/CSRF, penyusunan pengujian unit dan widget, serta penyuntingan dokumentasi. Seluruh kode, konfigurasi, dan dokumentasi yang dihasilkan telah ditinjau, disesuaikan, diuji, dan diverifikasi oleh anggota kelompok sebelum digabungkan ke repositori.

### Niccola Geraldo - 2506619070

Menggunakan Antigravity untuk proses prototyping, building, dan testing modul listings. Antigraivty juga digunakan untuk mengaudit keseluruhan codebase untuk bugs, logic errors, serta anomali-anomali lainnya.

### Fathir Azka Dillafah - 2506539523

Saya menggunakan AI untuk membantu saya dalam mengerjakan Proyek Akhir Semester ini. AI yang saya pakai adalah ChatGPT dan Claude. Saya menggunakan ChatGPT untuk bertanya terkait kode yang saya bentuk, terkait cara implementasi, mengidentifikasi error, serta mengubah kode. Sedangkan, penggunaan Claude membantu dalam membentuk struktur frame app pada bagian 'transactions' dan 'carts'.

### Lynorexly Imanuel Tatipikalawan - 2506546932

Saya menggunakan Gemini untuk memahami struktur dan class bawaan Flutter.
(https://share.gemini.google/Ijtv30mPOzld)

### Hudzaifah - 2506622840

Saya menggunakan Github Copilot dan Gemini untuk mempercepat implementasi dan penyesuaian pada modul yang saya kerjakan serta perbaikan integrasi dan tampilan antarmuka. Saya juga menggunakan AI tersebut sebagai asisten tanya-jawab selama pengerjaan, seperti mencari tahu perintah/alur Git, memahami arti pesan *error*, dan penjelasan singkat saat *debugging*. Setiap perubahan dari AI tetap ditinjau ulang sebelum di-*commit*. Edit dari Copilot yang tidak sesuai dikembalikan (*revert*), konflik *merge* diselesaikan dengan teliti, dan hasil akhirnya diuji langsung dengan menjalankan aplikasi. Saya tetap bertanggung jawab atas pemahaman dan pemeliharaan kode yang masuk ke repositori ini.
Berikut adalah riwayat perkacapan saya dengan Gemini: https://share.gemini.google/0NKTzakgt4s5 

### Albert Timmothy Ariajaya - 2506656381
Saya menggunakan ChatGPT dan Claude untuk membantu pengerjaan modul Ulasan & Rating Penjual dalam Proyek Tengah Semester ini. AI membantu saya memahami kebutuhan modul, mempertimbangkan alur ulasan dan rating, serta mencari kemungkinan penyebab bug selama pengembangan. Saya meninjau dan menyesuaikan saran yang diberikan agar sesuai dengan kebutuhan proyek. 

_Proyek Akhir Semester PBP Gasal 2026/2027 - Fakultas Ilmu Komputer Universitas Indonesia_
