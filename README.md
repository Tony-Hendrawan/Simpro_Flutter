[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)](https://flutter.dev/)
[![Dart](https://img.shields.io/badge/Dart-3.x-0175C2?logo=dart&logoColor=white)](https://dart.dev/)
[![Platform](https://img.shields.io/badge/Platform-Android-3DDC84?logo=android&logoColor=white)](https://developer.android.com/)
[![Offline First](https://img.shields.io/badge/Architecture-Offline--first-4CAF50)](#dukungan-offline)

# SIMPRO Flutter

SIMPRO Flutter adalah aplikasi mobile Android untuk membantu pengelolaan proyek konstruksi dan operasional perusahaan. Aplikasi ini terhubung ke backend SIMPRO melalui API Laravel dan dirancang agar pekerjaan lapangan tetap dapat dicatat ketika koneksi internet tidak tersedia.

## Deskripsi singkat

Aplikasi ini menyediakan satu tempat untuk mengelola proyek, klien, survei lokasi, progress pekerjaan, material, peralatan, keuangan, dokumen, laporan, notifikasi, pengguna, dan pengaturan perusahaan.

SIMPRO Flutter menggunakan pendekatan offline-first. Data yang dibuat atau diubah saat offline disimpan di perangkat terlebih dahulu. Data tersebut kemudian masuk ke antrean sinkronisasi dan dikirim ke server ketika koneksi kembali tersedia.

Pembuatan invoice dan kwitansi tetap memerlukan koneksi ke server karena proses tersebut membutuhkan nomor dokumen, validasi, dan data resmi dari backend.

## Tujuan aplikasi

- Membantu tim lapangan mencatat data proyek tanpa selalu bergantung pada internet.
- Mengurangi risiko kehilangan data ketika koneksi tidak stabil.
- Menyediakan sinkronisasi otomatis setelah perangkat kembali online.
- Menjaga hak akses berdasarkan role dan permission pengguna.
- Memudahkan pemantauan pekerjaan, material, peralatan, dokumen, dan keuangan.
- Menyediakan alur kerja yang sama antara aplikasi mobile dan backend SIMPRO.

## Fitur utama

### Autentikasi dan profil

- Login menggunakan username dan password.
- Logout dan pengelolaan sesi.
- Pembaruan profil pengguna.
- Perubahan password.
- Penyimpanan token secara aman.
- Penanganan sesi kedaluwarsa.

### Dashboard

- Ringkasan proyek aktif dan selesai.
- Progress pekerjaan.
- Ringkasan anggaran dan pengeluaran sesuai permission.
- Aktivitas terbaru.
- Jumlah notifikasi belum dibaca.
- Tampilan dashboard berdasarkan role pengguna.

### Proyek dan klien

- Melihat daftar dan detail proyek.
- Membuat dan memperbarui proyek.
- Mengelola klien, vendor, dan subkontraktor.
- Melihat proyek yang terkait dengan klien.
- Menyimpan perubahan lokal ketika offline.
- Menampilkan badge antrean pada data yang belum tersinkronisasi.

### Survei lokasi dan progress pekerjaan

- Membuat draft survei lokasi.
- Mengirim survei untuk review dan persetujuan.
- Mengubah status survei sesuai alur kerja.
- Menambahkan foto dan dokumen pendukung.
- Mencatat progress fisik proyek.
- Menyimpan foto progress ke antrean upload ketika offline.

### Material dan pengajuan material

- Melihat katalog material dan stok.
- Menambah dan memperbarui material.
- Membuat pengajuan material.
- Mengubah status pengajuan.
- Mengelola pengiriman dan bukti pembayaran.
- Mencatat transaksi material dan pengembalian sisa material.
- Mendukung sinkronisasi perubahan secara bertahap.

### Peralatan dan aset

- Melihat daftar peralatan.
- Melihat status dan lokasi peralatan.
- Mencatat peminjaman dan pengembalian.
- Mengelola data peralatan sesuai permission.
- Menyimpan mutation yang belum dapat dikirim ke server.

### Keuangan

- Melihat ringkasan pemasukan dan pengeluaran.
- Melihat transaksi per proyek.
- Membuat transaksi keuangan.
- Mengelola kategori keuangan.
- Mendukung transaksi void dan koreksi data.
- Menyimpan transaksi offline ke antrean sinkronisasi.

### Dokumen dan invoice

- Melihat dokumen proyek.
- Upload, preview, download, arsip, dan hapus dokumen sesuai hak akses.
- Menyimpan upload dokumen di perangkat sebelum dikirim ketika offline.
- Mengelola status invoice dan kwitansi yang sudah dibuat.
- Membuat invoice dan kwitansi hanya ketika terhubung ke server.

### Laporan dan notifikasi

- Melihat preview laporan yang tersedia.
- Menyaring laporan berdasarkan proyek dan periode.
- Menjalankan export yang membutuhkan server.
- Melihat riwayat notifikasi.
- Menandai notifikasi sebagai sudah dibaca.
- Menerima notifikasi lokal untuk aktivitas penting.

### Pengguna, role, dan pengaturan

- Mengelola pengguna sesuai permission.
- Menetapkan role dan permission dinamis.
- Mengatur informasi perusahaan dan branding.
- Mengatur jadwal backup database.
- Menampilkan antrean sinkronisasi offline.
- Menjalankan retry atau menghapus item yang gagal disinkronisasi.

## Dukungan offline

Aplikasi menggunakan database lokal dan antrean sinkronisasi untuk menyimpan perubahan ketika perangkat offline.

Alur umumnya adalah sebagai berikut:

1. Pengguna membuat atau mengubah data.
2. Data langsung ditampilkan dari penyimpanan lokal.
3. Jika belum terkirim, data diberi status atau badge antrean.
4. Data disimpan di outbox lokal.
5. Saat koneksi tersedia, aplikasi mengirim data secara otomatis.
6. Server mengembalikan ID resmi dan aplikasi memperbarui data lokal.
7. Jika terjadi konflik, item ditandai sebagai konflik agar dapat ditinjau pengguna.

Sinkronisasi latar belakang menggunakan Android WorkManager. File dan foto yang menunggu upload disalin ke penyimpanan aplikasi agar tetap tersedia setelah aplikasi ditutup atau dibuka kembali.

Setiap request sinkronisasi menggunakan idempotency key untuk mencegah data ganda ketika request diulang.

## Persyaratan lokal

- Flutter SDK yang sesuai dengan Dart SDK pada `pubspec.yaml`.
- Dart SDK 3.10 atau lebih baru.
- Android SDK dan Android device atau emulator untuk pengujian Android.
- Backend SIMPRO berjalan secara lokal.
- Docker jika backend dijalankan menggunakan konfigurasi Docker SIMPRO.

## Menjalankan backend lokal

Pastikan backend SIMPRO dapat diakses pada alamat berikut:

```text
http://127.0.0.1:8080
```

API mobile lokal menggunakan alamat:

```text
http://127.0.0.1:8080/api/v1
```

Pastikan database lokal sudah memiliki user. Jika database masih kosong, jalankan seeder backend dari repository backend:

```bash
sudo docker exec simpro-php-fpm php artisan db:seed --class=DatabaseSeeder
```

Akun seed lokal menggunakan password awal `password`. Ganti password tersebut setelah pengujian awal sesuai kebutuhan lokal.

## Menjalankan aplikasi di lokal

Masuk ke folder aplikasi Flutter:

```bash
cd Simpro_Flutter
```

Salin konfigurasi contoh:

```bash
cp env.example.json env.prod.json
```

Pastikan isi `env.prod.json` untuk pengujian lokal adalah:

```json
{
  "API_BASE_URL": "http://127.0.0.1:8080/api/v1"
}
```

Pasang dependency:

```bash
flutter pub get
```

Jalankan aplikasi pada device Android atau emulator:

```bash
flutter run -d <android-device-id>
```

Untuk Android Emulator standar, gunakan alamat API berikut di pengaturan server aplikasi:

```text
http://10.0.2.2:8080/api/v1
```

Untuk perangkat Android fisik, gunakan alamat IP lokal komputer yang menjalankan backend, misalnya:

```text
http://192.168.1.10:8080/api/v1
```

Alamat `127.0.0.1` digunakan ketika aplikasi dan backend berjalan pada host yang sama, seperti saat pengujian desktop Linux. Pada Android, `127.0.0.1` menunjuk ke perangkat Android itu sendiri.

## Pengujian

Analisis kode:

```bash
dart analyze
```

Menjalankan seluruh test Flutter secara berurutan:

```bash
NO_PROXY=127.0.0.1,localhost \
no_proxy=127.0.0.1,localhost \
HOME=/tmp \
FLUTTER_SUPPRESS_ANALYTICS=true \
PUB_CACHE="$PWD/.pub-cache" \
flutter test --no-pub --concurrency=1
```

Pengujian fokus offline dapat dijalankan dengan:

```bash
flutter test --no-pub --concurrency=1 test/core_offline_test.dart
```

## Tech stack

- Flutter untuk aplikasi mobile.
- Dart sebagai bahasa pemrograman.
- Laravel API sebagai backend.
- MariaDB untuk database backend lokal.
- SQLite melalui Drift untuk penyimpanan lokal aplikasi.
- Android WorkManager untuk sinkronisasi latar belakang.
- Laravel Sanctum untuk autentikasi API.
- Google Drive untuk penyimpanan dokumen dan foto yang terintegrasi dengan backend.

## Library utama

- `connectivity_plus` untuk mendeteksi perubahan koneksi.
- `drift` untuk database lokal SQLite dan cache terstruktur.
- `flutter_bloc` untuk pengelolaan state aplikasi.
- `flutter_secure_storage` untuk menyimpan token secara aman.
- `flutter_local_notifications` untuk notifikasi lokal.
- `http` untuk komunikasi dengan API backend.
- `file_picker` untuk memilih dokumen dari perangkat.
- `image_picker` untuk mengambil atau memilih foto.
- `path` dan `path_provider` untuk pengelolaan lokasi file lokal.
- `shared_preferences` untuk preferensi ringan dan konfigurasi server.
- `workmanager` untuk menjalankan sinkronisasi Android di latar belakang.
- `pdfrx` untuk menampilkan dokumen PDF.
- `flutter_svg` untuk menampilkan aset SVG.
- `intl` untuk format tanggal dan angka.
- `fpdart` untuk pengelolaan hasil operasi dan error.
- `equatable` untuk perbandingan object dan state.
- `mocktail` untuk kebutuhan pengujian.
- `build_runner` dan `drift_dev` untuk menghasilkan kode database Drift.

## Role pengguna

Akses aplikasi mengikuti role dan permission yang diberikan dari backend. Role yang tersedia meliputi:

- Owner.
- Administrator Sistem.
- Administrasi.
- Konsultan Teknik.
- Pengawas Lapangan.
- Logistik.
- Marketing.
- Keuangan.
- Survei.

Data yang ditampilkan dan tindakan yang tersedia dapat berbeda untuk setiap pengguna.

## Konfigurasi server

Alamat server dapat ditentukan melalui beberapa cara:

1. `--dart-define=API_BASE_URL=...`.
2. `env.prod.json` untuk konfigurasi lokal yang tidak disimpan ke repository.
3. Pengaturan server di dalam aplikasi.

File `env.example.json` hanya berisi contoh konfigurasi lokal dan aman untuk dijadikan acuan. Jangan menyimpan token, password, atau secret di file konfigurasi yang di-commit ke repository.

## Catatan pengembangan

Fokus aplikasi saat ini adalah Android. Pengujian dan sinkronisasi latar belakang yang menjadi prioritas menggunakan Android WorkManager. Konfigurasi production dan secret deployment dikelola di luar repository aplikasi mobile.
