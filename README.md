[![Version](https://img.shields.io/badge/Release-v1.0.0-000080?style=for-the-badge)](#simpro-mobile)
[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?style=for-the-badge&logo=flutter&logoColor=white)](https://flutter.dev/)
[![Dart](https://img.shields.io/badge/Dart-3.10%2B-0175C2?style=for-the-badge&logo=dart&logoColor=white)](https://dart.dev/)
[![Android](https://img.shields.io/badge/Platform-Android-3DDC84?style=for-the-badge&logo=android&logoColor=white)](https://developer.android.com/)
[![Flutter BLoC](https://img.shields.io/badge/State_Management-Flutter_BLoC_9-00B4AB?style=for-the-badge)](https://bloclibrary.dev/)
[![Drift SQLite](https://img.shields.io/badge/Local_DB-Drift_SQLite-003B57?style=for-the-badge&logo=sqlite&logoColor=white)](https://drift.simonbinder.eu/)
[![AES 256 GCM](https://img.shields.io/badge/Encryption-AES_256_GCM-047857?style=for-the-badge)](#mekanisme-mode-offline-dan-pengunggahan-berkas)
[![Laravel API](https://img.shields.io/badge/Backend-Laravel_12_API_v1-FF2D20?style=for-the-badge&logo=laravel&logoColor=white)](https://laravel.com/)
[![Firebase](https://img.shields.io/badge/Push_Notification-Firebase_FCM-FFCA28?style=for-the-badge&logo=firebase&logoColor=black)](https://firebase.google.com/)
[![GitHub Actions](https://img.shields.io/badge/CI_CD-GitHub_Actions-2088FF?style=for-the-badge&logo=github-actions&logoColor=white)](https://github.com/features/actions)

# SIMPRO Mobile

**Sistem Informasi Manajemen Proyek untuk CV Arthamas Graha**

## 1. Tentang Aplikasi

SIMPRO Mobile adalah aplikasi Android berbasis Flutter yang dibangun khusus untuk mendukung seluruh operasional konstruksi dan manajemen proyek di lingkungan **CV Arthamas Graha**. Aplikasi ini terhubung langsung dengan portal web dan layanan backend REST API versi 1 berbasis Laravel 12 serta MariaDB, sehingga seluruh divisi perusahaan mulai dari tim lapangan, logistik, administrasi, legal, pemasaran, komanditer, IT admin, hingga direktur bekerja di atas satu sumber data terpadu.

Aplikasi dirancang dengan pendekatan **offline first** dan keamanan lokal terenkripsi. Pekerjaan di lokasi proyek yang sering berada di area minim sinyal tetap dapat dicatat lengkap bersama foto maupun lampiran dokumen, disimpan sementara secara aman di perangkat, lalu dikirim otomatis ke server begitu koneksi internet kembali tersedia.

### Tujuan Utama Aplikasi

1. Menyatukan seluruh alur kerja proyek konstruksi dari tahap pendataan klien, survei lokasi, pelaksanaan progres fisik, pengadaan material, peminjaman alat berat, pengarsipan dokumen, pencatatan keuangan, penerbitan tagihan, hingga ekspor laporan resmi.
2. Menjamin pencatatan pekerjaan lapangan tidak terhambat oleh gangguan sinyal melalui penyimpanan SQLite terenkripsi dan antrean sinkronisasi otomatis di latar belakang.
3. Menerapkan pemisahan hak akses ketat berbasis jabatan dan izin modular agar informasi sensitif seperti nominal anggaran, belanja material, dan buku kas hanya tampil pada akun yang berwenang.
4. Menyediakan antarmuka yang sederhana bagi pengguna non IT lengkap dengan panduan interaktif terarah (*Spotlight Tour*) yang menyesuaikan jabatan masing masing akun.
5. Menjaga keselarasan penuh aturan bisnis, validasi status proyek, dan keamanan antara aplikasi mobile Android dan portal web SIMPRO.

## 2. Struktur Akun Pengguna dan Jabatan

Pengaturan hak akses SIMPRO menggunakan sistem **RBAC (Role Based Access Control)** yang terpusat di backend melalui Spatie Laravel Permission dan disinkronkan secara otomatis ke aplikasi Flutter melalui `AccessControl` serta 55 konstanta izin pada `AppPermissions`.

Secara keseluruhan, sistem memiliki **9 akun inti produksi** yang dibuat oleh `UserSeeder` dan **11 definisi peran (role)** yang tersedia pada `RoleAndPermissionSeeder` serta enum `UserRole`. Seluruh izin bersifat dinamis dan tetap dapat ditambah atau dicabut oleh Direktur per akun maupun per jabatan tanpa mengubah kode aplikasi.

### Daftar 9 Akun Inti Produksi

| No | Username | Nama Tampilan | Kode Peran | Ringkasan Wewenang Utama |
| :--- | :--- | :--- | :--- | :--- |
| 1 | `m_yulianti` | Direktur | `owner` | Akses penuh ke seluruh 55 izin sistem, pemegang eksklusif Keuangan, Invoice, Kwitansi, Validasi Material, manajemen peran jabatan, log aktivitas sistem, serta pengatur akses dokumen sensitif. |
| 2 | `it_admin` | IT Admin | `admin_it` | Jabatan pengelola teknis sistem dengan cakupan seluruh 55 izin operasional dan pemeliharaan cadangan database bulanan melalui cPanel. |
| 3 | `komanditer` | Komanditer | `komanditer` | Penghubung pengawasan lintas divisi: memantau beranda, aktivitas, klien, daftar dan detail proyek tanpa nominal keuangan, progres, stok gudang, pengajuan material, alat berat, dokumen, laporan, serta validasi survei lokasi. |
| 4 | `administrasi` | Administrasi Proyek | `administrasi` | Mengelola pendataan klien, pembukaan dan pembaruan proyek konstruksi, pengunggahan serta pengarsipan dokumen proyek, dan ekspor laporan. |
| 5 | `legal_sdm` | Legal dan SDM | `legal_sdm` | Mengelola dokumen keperluan hukum proyek beserta arsipnya, memantau data klien, proyek, laporan, serta melihat daftar pengguna. |
| 6 | `logistik` | Logistik dan Gudang | `logistik` | Mengelola stok gudang utama, mutasi barang, material proyek tanpa tampilan nominal Rupiah, inventaris serta penugasan alat berat, pemrosesan pengiriman dan unggah nota toko, serta dokumen terbatas yang diunggah sendiri atau dibagikan Direktur. |
| 7 | `konsultan` | Konsultan Lapangan | `konsultan` | Melayani konsultasi rencana pembangunan rumah klien, mengelola data klien, memantau proyek dan progres, mengunggah dokumen kerja, serta melihat dan mengajukan survei lokasi. |
| 8 | `pengawas` | Pengawas Lapangan atau Mandor | `pengawas` | Melaporkan progres fisik harian beserta foto lapangan, membuat pengajuan kebutuhan material atau peminjaman alat berat, mengajukan survei lokasi, serta melihat stok gudang, alat berat, dokumen, dan laporan. |
| 9 | `marketing` | Marketing | `marketing` | Mengelola relasi dan pendataan klien baru, memantau daftar proyek, mengunggah dokumen pemasaran, dan melihat laporan sesuai izin. |

### Dua Peran Sistem Tambahan

Selain 9 jabatan inti di atas, sistem juga menyediakan 2 peran tambahan pada definisi RBAC untuk kebutuhan operasional khusus:

1. **Tim Survei Lapangan (`survei`)**: Peran khusus petugas survei lapangan untuk pencatatan dan pengajuan survei lokasi, pemantauan proyek, dokumen, serta laporan tanpa akses pengubahan klien.
2. **Administrator Sistem (`admin`)**: Peran administratif sistem bawaan untuk pengelolaan operasional non keuangan, manajemen akun, dan pengaturan umum apabila diperlukan.

### Ketentuan Keamanan Hak Akses

1. **Visibilitas Menu Otomatis**: Ikon modul pada halaman Beranda dan Direktori Modul hanya ditampilkan jika akun yang sedang login benar benar memiliki izin aksesnya.
2. **Proteksi Rute Halaman**: Setiap rute di aplikasi dibungkus oleh `PermissionGuard` yang memverifikasi izin aktif pengguna sebelum merender halaman.
3. **Pemisahan Detail Proyek dan Data Keuangan**: Izin `projects.detail` memisahkan akses halaman rincian proyek, sementara nominal nilai kontrak, anggaran, belanja material proyek, dan mutasi kas tetap disembunyikan kecuali akun memiliki izin `finance.view`.
4. **Pembatasan Dokumen Spesifik per Pengguna**: Untuk akun non Direktur seperti Logistik, dokumen proyek bersifat terbatas sehingga hanya dokumen yang diunggah sendiri atau yang secara khusus dicentang aksesnya oleh Direktur yang dapat dilihat.

## 3. Alur Kerja Operasional Aplikasi dan Workflow per Jabatan

### Diagram Alur Operasional Hulu ke Hilir

```mermaid
flowchart TD
    A["Marketing dan Konsultan: Pendataan Klien Baru"] --> B["Konsultan, Pengawas, atau Tim Survei: Pengajuan Survei Lokasi"]
    B --> C["Komanditer atau Direktur: Validasi Survei Lokasi"]
    C --> D["Administrasi atau Direktur: Pembuatan Proyek Baru (Status Perencanaan)"]
    D --> E["Direktur atau Administrasi: Aktivasi Status Proyek Menjadi Aktif"]
    E --> F["Pengawas Lapangan: Input Progres Fisik dan Foto Dokumentasi"]
    E --> G["Pengawas atau Logistik: Pengajuan Material dan Sewa Alat Berat"]
    G --> H["Direktur atau Pemegang Izin: Validasi Material dan Pembayaran"]
    H --> I["Logistik: Pengiriman Barang, Penugasan Alat Berat, dan Unggah Nota Toko"]
    I --> J["Otomatisasi Backend: Sinkronisasi Stok Gudang, Material Proyek, dan Buku Kas"]
    E --> K["Administrasi dan Legal SDM: Unggah Dokumen Proyek dan Arsip Google Drive"]
    J --> L["Direktur: Pencatatan Keuangan, Invoice, Kwitansi, dan Laporan Eksekutif"]
    F --> M["Penyelesaian Proyek (Status Selesai): Penutupan Input dan Penarikan Alat Berat"]
```

### Alur Kerja Spesifik per Jabatan

#### 1. Direktur (`owner`)
1. Memantau ringkasan eksekutif, serapan anggaran, kas masuk dan keluar, serta aktivitas terbaru seluruh staf melalui Beranda.
2. Memvalidasi pengajuan survei lokasi dan memvalidasi pengajuan pembelian atau sewa material secara satuan maupun gabungan satu nota pembayaran.
3. Mengatur perubahan status siklus proyek, menentukan hak akses dokumen proyek bagi pengguna tertentu, mencatat transaksi keuangan, menerbitkan invoice serta kwitansi PDF, dan mengekspor laporan perusahaan.
4. Mengelola seluruh akun pengguna, hak akses per akun maupun per jabatan, identitas perusahaan, serta memantau cadangan database bulanan.

#### 2. IT Admin (`admin_it`)
1. Menjalankan pemeliharaan teknis aplikasi, pemeriksaan hak akses pengguna, pengaturan identitas perusahaan, serta verifikasi seluruh modul operasional.
2. Memantau status pencadangan database otomatis bulanan (setiap tanggal 1 pukul 02.00 WIB ke Google Drive folder `Database-Backup`), mengunduh salinan `.sql`, serta melakukan pemulihan data lewat cPanel phpMyAdmin apabila diperlukan.

#### 3. Komanditer (`komanditer`)
1. Berperan sebagai jembatan pengawasan lintas divisi antara lapangan, logistik, dan manajemen.
2. Memantau daftar proyek beserta halaman detail proyek, progres fisik lapangan, data klien, ketersediaan gudang, alat berat, dokumen proyek, dan laporan.
3. Melakukan peninjauan serta validasi persetujuan pada pengajuan survei lokasi yang masuk dari tim lapangan.

#### 4. Administrasi Proyek (`administrasi`)
1. Mendaftarkan data klien dan membuat catatan proyek konstruksi beserta jadwal pelaksanaannya.
2. Mengunggah berkas administrasi proyek, merapikan arsip dokumen, serta mengekspor laporan operasional yang dibutuhkan kantor.

#### 5. Legal dan SDM (`legal_sdm`)
1. Mengelola dokumen legalitas proyek seperti kontrak, perizinan, dan berita acara, termasuk memindahkan dokumen lama ke halaman Arsip Dokumen.
2. Memantau daftar proyek, klien, laporan terkait, dan direktori pengguna perusahaan.

#### 6. Logistik dan Gudang (`logistik`)
1. Mengelola katalog stok gudang utama, mencatat barang masuk maupun keluar, serta memantau peringatan stok menipis.
2. Memantau daftar material per proyek tanpa menampilkan informasi nominal belanja sensitif, serta mengembalikan sisa material proyek ke stok gudang utama.
3. Memproses pengajuan material yang telah disetujui Direktur, mengunggah foto atau PDF nota belanja toko, serta mengelola inventaris, peminjaman, dan pengembalian alat berat.
4. Mengakses dokumen proyek secara terbatas sesuai dokumen miliknya atau yang diberi izin khusus oleh Direktur.

#### 7. Konsultan Lapangan (`konsultan`)
1. Melakukan konsultasi kebutuhan pembangunan rumah bersama klien dan mencatat profil klien baru.
2. Mengajukan dan meninjau data survei lokasi (luas lahan, elevasi, kontur, jenis tanah, aksesibilitas, dan foto lokasi), mengunggah dokumen pendukung, serta memantau progres proyek berjalan.

#### 8. Pengawas Lapangan atau Mandor (`pengawas`)
1. Mencatat pembaruan persentase progres fisik di lapangan beserta uraian pekerjaan dan foto dokumentasi secara berkala, baik saat online maupun offline.
2. Mengajukan kebutuhan material proyek (ambil dari gudang, beli baru, atau sewa) maupun peminjaman alat berat ketika proyek berstatus Aktif.
3. Mengajukan survei lokasi apabila diperlukan dan mengunggah dokumen lapangan terkait.

#### 9. Marketing (`marketing`)
1. Mendaftarkan dan memperbarui data klien prospek maupun klien tetap perusahaan.
2. Memantau daftar proyek berjalan, mengunggah dokumen terkait pemasaran atau penawaran, serta meninjau laporan yang relevan.

### Pengendalian Siklus Status Proyek

Aplikasi menerapkan penguncian otomatis berdasarkan 5 status proyek yang dapat diubah secara cepat melalui dropdown status pada kartu dan detail proyek:

1. **Perencanaan**: Proyek masih dalam tahap persiapan sehingga terkunci dari pencatatan progres fisik lapangan, pengajuan material, dan penyewaan alat berat.
2. **Aktif**: Seluruh aktivitas operasional lapangan, pengajuan material, transaksi gudang, sewa alat, dan unggah dokumen berjalan penuh.
3. **Tertunda**: Aktivitas input progres lapangan dan pengajuan baru dijeda sementara hingga proyek kembali diaktifkan, serta alat berat disarankan untuk ditarik.
4. **Selesai**: Proyek telah serah terima sehingga input progres dan pengajuan baru ditutup otomatis, serta alat berat yang masih dipinjam disarankan atau diproses kembali ke gudang.
5. **Dibatalkan**: Seluruh mutasi operasional baru pada proyek ditutup sambil tetap menjaga integritas riwayat data historis.

## 4. Tech Stack dan Pustaka Utama

### Ringkasan Tech Stack

| Lapisan | Teknologi | Versi di `pubspec.yaml` | Fungsi Utama |
| :--- | :--- | :--- | :--- |
| Framework Mobile | Flutter | 3.x (SDK Dart `^3.10.7`) | Antarmuka aplikasi Android lintas ukuran layar dengan animasi motion halus. |
| Manajemen State | `flutter_bloc` dan `equatable` | `^9.1.1` dan `^3.0.0` | Pemisahan logika state per fitur secara reaktif, terstruktur, dan mudah diuji. |
| Basis Data Lokal | `drift`, `drift_dev`, dan `build_runner` | `^2.35.4`, `^2.35.3`, dan `^2.17.1` | Penyimpanan SQLite terstruktur skema versi 5 untuk cache, entitas lokal, pemetaan ID, dan antrean offline. |
| Keamanan Lokal | `cryptography` dan `flutter_secure_storage` | `^2.7.0` dan `^10.3.4` | Enkripsi payload cache dan outbox memakai AES 256 GCM serta penyimpanan kunci dan token Sanctum aman. |
| Jaringan dan Koneksi | `http` dan `connectivity_plus` | `^1.6.0` dan `^7.3.2` | Komunikasi REST API v1 multipart serta deteksi otomatis status jaringan online atau offline. |
| Sinkronisasi Latar Belakang | `workmanager` | `^0.10.10` | Menjalankan pengiriman antrean offline dan pengecekan notifikasi Android secara berkala walau aplikasi ditutup. |
| Notifikasi | `firebase_core`, `firebase_messaging`, `flutter_local_notifications` | `^4.2.1`, `^16.0.4`, `^23.0.4` | Penerimaan push notification Firebase Cloud Messaging dan notifikasi lokal di perangkat Android. |
| Dokumen dan Media | `pdfrx`, `file_picker`, `image_picker`, `flutter_svg`, `url_launcher` | `^3.0.0`, `^8.1.7`, `^1.2.4`, `^2.5.1`, `^6.3.2` | Pratinjau PDF di dalam aplikasi, pemilihan berkas, pengambilan foto kamera, ikon vektor SVG, dan tautan eksternal. |
| Utilitas dan Pemrograman Fungsional | `fpdart`, `intl`, `path`, `path_provider`, `shared_preferences` | `^1.2.0`, `^0.20.3`, `^1.9.1`, `^2.1.6`, `^2.5.5` | Penanganan hasil operasi secara aman, format Rupiah dan tanggal Indonesia, lokasi direktori perangkat, serta preferensi lokal. |
| Pengujian | `flutter_test`, `mocktail`, `flutter_lints` | `^1.0.5` dan `^6.0.0` | Pengujian unit BLoC, integrasi offline, dan widget test serta standar analisis kode Dart. |
| Backend Terhubung | Laravel 12, MariaDB 10.11, Laravel Sanctum, Google Drive OAuth 2.0 | API v1 | Pusat otorisasi RBAC, penjurnalan keuangan, pembuatan PDF atau Excel, dan pengarsipan berkas cloud. |

## 5. Arsitektur dan Pemrosesan Data

Aplikasi dibangun menggunakan pola **Feature First Clean Architecture** yang memisahkan lapisan tampilan (`presentation`), aturan bisnis (`domain`), dan akses data (`data`) di dalam setiap modul `lib/features`, serta lapisan inti bersama di `lib/core` yang dirangkai melalui singleton injeksi dependensi `AppServices`.

### Diagram Arsitektur Pemrosesan Data

```mermaid
flowchart LR
    UI["Layar Flutter dan Widget"] --> BLOC["BLoC atau Cubit"]
    BLOC --> UC["Use Case Domain"]
    UC --> REPO["Repository Fitur"]
    REPO --> CACHE["Drift SQLite CacheEntries Terenkripsi"]
    REPO --> API["ApiClient HTTP Bearer Sanctum"]
    REPO --> OUTBOX["OutboxService Antrean Offline"]
    OUTBOX --> DB["Drift SQLite OutboxItems dan LocalEntities"]
    OUTBOX --> FILEDIR["Penyimpanan Permanen outbox_files"]
    API --> SERVER["Laravel 12 REST API v1"]
    OUTBOX --> SERVER
    SERVER --> MARIADB["Database MariaDB 10.11"]
    SERVER --> GDRIVE["Google Drive OAuth 2.0"]
    SERVER --> FCM["Firebase Cloud Messaging"]
```

### Pola Pemrosesan Baca Data (*Stale While Revalidate*)

1. Ketika pengguna membuka suatu halaman (misalnya Daftar Proyek, Stok Gudang, atau Beranda), repository terlebih dahulu membaca salinan cache JSON terenkripsi dari tabel SQLite `CacheEntries`.
2. Jika cache tersedia, layar langsung menampilkan data secara instan tanpa menunggu jaringan selesai.
3. Secara bersamaan, `ApiClient` mengirim permintaan `GET` ke REST API v1 Laravel dengan token Bearer Sanctum.
4. Begitu respons terbaru tiba, repository mengenkripsi dan menyimpan ulang data ke `CacheEntries` lalu memperbarui tampilan secara mulus. Jika perangkat sedang offline, data cache tetap tampil disertai penanda status offline agar pengguna mengetahui sumber datanya.

### Pola Pemrosesan Tulis Data

1. Setiap aksi penyimpanan melewati validasi formulir lokal (termasuk validasi angka, format tanggal Indonesia, dan kelengkapan proyek aktif).
2. Jika perangkat sedang online, `OutboxService.submitOrQueue` langsung mengirim permintaan ke server.
3. Jika server menolak karena kesalahan logika bisnis atau hak akses (HTTP `403`, `404`, `422`, atau `409`), pesan error langsung ditampilkan ke pengguna agar dapat diperbaiki tanpa masuk ke antrean ulang.
4. Jika perangkat sedang offline atau terjadi kegagalan jaringan yang dapat diulang (*socket error* atau *timeout*), data otomatis dialihkan ke mekanisme antrean offline.

## 6. Mekanisme Mode Offline dan Pengunggahan Berkas

Mode offline pada SIMPRO Mobile tidak hanya menyimpan teks formulir, melainkan juga mendukung **pengunggahan foto lapangan dan dokumen PDF saat tidak ada sinyal internet** secara aman melalui kolaborasi `OutboxService`, `AppDatabase` (skema versi 5), `LocalDataProtector`, `platform_io_native.dart`, dan `Workmanager`.

### Diagram Siklus Unggah Data dan Berkas Saat Offline

```mermaid
flowchart TD
    S["Pengguna Menekan Tombol Simpan dengan Lampiran Foto atau PDF"] --> C{"Apakah Internet Tersedia?"}
    C -->|Ya| SEND["Kirim Langsung Multipart HTTP ke API Laravel"]
    SEND --> RES{"Status Respons Server"}
    RES -->|Berhasil 200 atau 201| DONE["Data Tersimpan di MariaDB dan Google Drive"]
    RES -->|Error Validasi 422 atau Izin 403| ERR["Tampilkan Pesan Kesalahan ke Pengguna"]
    RES -->|Gangguan Jaringan atau Timeout| COPY
    C -->|Tidak| COPY["Salin Berkas Fisik ke Folder Permanen outbox_files"]
    COPY --> ENC["Enkripsi Payload JSON dan Metadata Berkas Memakai AES 256 GCM"]
    ENC --> SAVE["Simpan ke Tabel SQLite OutboxItems dan LocalEntities Status Pending"]
    SAVE --> SHOW["Tampilkan Data di Layar dengan Penanda Antrean Lokal"]
    SAVE --> SCHED["Jadwalkan Tugas Latar Belakang Android WorkManager"]
    SCHED --> ONLINE{"Internet Kembali Tersambung?"}
    ONLINE -->|Ya| FLUSH["OutboxService Dekripsi Data dan Petakan Ulang ID Lokal ke ID Server"]
    FLUSH --> PUSH["Kirim Multipart HTTP dengan Header Idempotency Key Unik"]
    PUSH --> PRES{"Hasil Pengiriman Antrean"}
    PRES -->|Berhasil| CLEAN["Perbarui Status Synced, Hapus Baris Outbox, dan Hapus Berkas Lokal di outbox_files"]
    PRES -->|Konflik 409 atau Gagal 422| MARK["Tandai Conflict atau Failed untuk Ditinjau, Dicoba Ulang, atau Dibatalkan Pengguna"]
    PRES -->|Koneksi Putus Lagi| RETRY["Tandai Pending Retry dan Ulang Otomatis Memakai Exponential Backoff"]
```

### Penjelasan Rinci Pemrosesan Berkas Offline

1. **Penyalinan Berkas ke Direktori Permanen Aplikasi (`outbox_files`)**:
   Saat pengguna mengambil foto dari kamera atau memilih PDF dari penyimpanan perangkat dalam kondisi offline, berkas asli umumnya masih berada di direktori cache sementara Android yang sewaktu waktu dapat dihapus sistem operasi. Fungsi `persistOutboxFilesPlatform` segera menyalin berkas fisik tersebut ke direktori permanen aplikasi `ApplicationDocumentsDirectory/outbox_files` dengan penamaan berstempel waktu mikrodetik sehingga berkas tidak hilang walaupun aplikasi ditutup paksa atau ponsel dimatikan.
2. **Enkripsi Data Lokal Menggunakan AES 256 GCM**:
   Seluruh payload formulir dan daftar path berkas dienkripsi oleh `LocalDataProtector` memakai algoritma `AES 256 GCM` lengkap dengan *nonce* acak dan *Message Authentication Code* (MAC) untuk mendeteksi kerusakan atau manipulasi data. Kunci enkripsi 256 bit dibuat sekali per perangkat dan disimpan di `FlutterSecureStorage`.
3. **Proyeksi Instan dan Pemetaan ID Berantai (`EntityIdMappings`)**:
   Data yang masih mengantre langsung dicatat di `LocalEntities` dengan status `pending` sehingga pengguna dapat langsung melihat laporan atau pengajuan yang baru dibuat. Jika sebuah entitas induk dibuat saat offline dengan ID lokal sementara lalu ada data lanjutan yang bergantung padanya (`dependsOn`), fungsi `_rewriteMappedIds` otomatis mengganti ID lokal tersebut dengan ID resmi dari MariaDB segera setelah entitas induk selesai dikirim.
4. **Sinkronisasi Otomatis Saat Aplikasi Dibuka Maupun Ditutup**:
   Pengiriman antrean (`flushPending`) dipicu secara otomatis dari dua sumber: pertama melalui pendengar koneksi waktu nyata `ConnectivityService.onlineStream` ketika aplikasi aktif, dan kedua melalui `simproOutboxDispatcher` di **Android WorkManager** (tugas satu kali saat jaringan tersedia dengan *exponential backoff* 30 detik serta tugas periodik tiap 15 menit) ketika aplikasi ditutup.
5. **Anti Duplikasi dengan `Idempotency Key` dan Pembersihan Memori**:
   Setiap item antrean dikirim bersama header `Idempotency Key` bertipe `simpro-outbox-<id>` sehingga server Laravel mengenali permintaan ulang dan tidak membuat data atau unggahan Google Drive ganda apabila koneksi terputus tepat setelah server menyimpan data. Begitu respons sukses diterima, `cleanupOutboxFilesPlatform` segera menghapus salinan berkas fisik di `outbox_files` agar kapasitas penyimpanan ponsel tidak membengkak.
6. **Penanganan Konflik, Gagal, dan Fitur Wajib Online**:
   Respons `HTTP 409` ditandai `conflict` sedangkan `HTTP 422`, `403`, atau `404` ditandai `failed` agar pengguna dapat meninjau penyebab kegagalan, menekan coba ulang (`retryItem`), atau membatalkan antrean (`discardItem` yang juga ikut menghapus berkas sementara di `outbox_files`). Apabila sesi token kedaluwarsa (`HTTP 401`), pengiriman dihentikan aman tanpa menghapus antrean hingga pengguna login kembali. Sementara itu, penerbitan **Invoice**, **Kwitansi**, dan **Ekspor Laporan PDF atau Excel** mensyaratkan koneksi langsung ke server agar penomoran dokumen resmi dan perhitungan ledger tetap akurat.

## 7. Penjelasan Detail Fitur demi Fitur (17 Modul)

Berikut rincian seluruh 17 modul fitur yang terdapat di dalam direktori `lib/features`:

### 1. Autentikasi dan Layar Sambutan (`authentication`)
Menyediakan layar pembuka (`StartupWelcomePage`) yang memeriksa sesi login aktif, halaman login (`AuthenticationPage`) dengan username dan kata sandi, dialog umpan balik animasi sukses atau gagal, klasifikasi kesalahan jaringan maupun HTTP secara jelas, serta penyimpanan token Sanctum terenkripsi.

### 2. Beranda Adaptif dan Direktori Modul (`dashboard`)
Menampilkan halaman Beranda yang menyesuaikan kartu KPI, ringkasan proyek, pintasan cepat, dan daftar aktivitas terbaru berdasarkan jabatan pengguna. Dilengkapi direktori modul 4 kolom yang otomatis menyembunyikan modul tanpa izin, pencarian modul cepat, serta panduan interaktif menyeluruh (*Spotlight Tour*) per jabatan.

### 3. Manajemen Klien, Vendor, dan Subkontraktor (`clients`)
Mengelola data klien perorangan maupun perusahaan, vendor, dan subkontraktor lengkap dengan pencarian, filter kategori, formulir tambah dan ubah klien, proteksi penghapusan klien yang masih terikat proyek aktif, serta daftar proyek terkait pada setiap klien.

### 4. Manajemen Proyek dan Detail Proyek (`projects`)
Menyediakan daftar proyek berdasarkan kategori status, pergantian status proyek secara instan melalui dropdown modern pada kartu maupun halaman detail, formulir pembuatan dan pembaruan proyek, serta halaman `ProjectDetailPage` terproteksi izin `projects.detail` yang menampilkan ringkasan progres, material proyek, alat berat, dokumen, dan tab keuangan yang otomatis tersembunyi tanpa izin `finance.view`.

### 5. Progres Fisik Lapangan dan Riwayat (`progress`)
Mendukung pencatatan pembaruan persentase capaian fisik proyek, catatan pekerjaan, serta unggah beberapa foto dokumentasi lapangan dari kamera atau galeri lengkap dengan dukungan antrean offline. Dilengkapi halaman `ProgressHistoryPage` untuk menelusuri kronologi progres proyek.

### 6. Survei Lokasi, Pengajuan, dan Validasi Survei (`surveys`)
Terbagi menjadi 3 halaman terstruktur: `SurveysPage` (daftar master hasil survei beserta tombol pengaturan wajib foto survei bagi pemegang izin), `SurveySubmissionPage` (formulir pengajuan survei lokasi mencakup luas area, elevasi, jenis tanah, kontur, aksesibilitas, opsi proyek baru atau klien instan, dan lampiran foto atau dokumen), serta `SurveyApprovalsPage` (antrean peninjauan untuk menyetujui atau menolak hasil survei lengkap dengan catatan reviewer).

### 7. Katalog Stok Gudang Utama dan Material Proyek (`materials`)
Memisahkan secara jelas antara `MaterialsPage` (katalog stok gudang utama, indikator stok aman atau menipis, pencatatan mutasi barang masuk dan keluar beserta foto surat jalan, dan opsi lewati pembebanan kas) dengan `ProjectMaterialsPage` (daftar material yang terpakai pada masing masing proyek, penyembunyian otomatis nilai Rupiah belanja bagi jabatan tanpa izin keuangan seperti Logistik, serta fitur simpan sisa material proyek kembali ke stok gudang).

### 8. Pengajuan Material dan Validasi Material (`material_requests`)
Mendukung pembuatan pengajuan multi item pada `MaterialRequestCreateSheet` (memilih sumber dari stok gudang, beli baru, atau sewa alat berat) serta dua mode tampilan pada `MaterialRequestsPage`: mode **Pengajuan Material** untuk pemohon dan Logistik (termasuk unggah atau ganti nota belanja toko) serta mode **Validasi Material** khusus pemegang izin `material_requests.approve` untuk menyetujui, menolak disertai alasan, maupun merealisasikan pembayaran.

### 9. Alat Berat dan Aset (`equipments`)
Mengelola inventaris alat berat perusahaan berkode otomatis beserta kondisi unit, status (`tersedia`, `dipinjam`, `perbaikan`), tarif sewa harian, riwayat peminjaman per proyek, pencatatan pengembalian alat, serta proteksi penghapusan unit yang memiliki riwayat penagihan sewa.

### 10. Keuangan Proyek (`finance`)
Khusus bagi pemegang izin keuangan (`finance.view` dan `finance.create`). Menyediakan ringkasan total anggaran, dana terpakai, saldo kas, filter periode (bulanan, tahunan, atau seluruh periode), grafik proporsi kategori pengeluaran dan pemasukan, pencatatan batch beberapa transaksi sekaligus dengan rincian kolom dinamis, serta fitur pembatalan transaksi (*void*) beserta alasan yang menjaga integritas saldo.

### 11. Invoice Tagihan dan Kwitansi Pembayaran (`invoices`)
Memfasilitasi penerbitan dokumen resmi Invoice Tagihan dan Kwitansi Pembayaran dengan nomor dokumen otomatis dari server, perhitungan item pekerjaan, diskon, pajak, tautan ke invoice referensi belum lunas, pengubahan status Lunas atau Belum Lunas melalui dialog konfirmasi modern, pembatalan dokumen (*revoke*), serta pratinjau dan unduh berkas PDF langsung di dalam aplikasi menggunakan `pdfrx`.

### 12. Manajemen Dokumen Proyek dan Arsip Google Drive (`documents`)
Mengelola berkas proyek (RAB, kontrak, gambar kerja, laporan, dan tautan eksternal) dengan pemisahan tampilan dokumen aktif dan halaman Arsip Dokumen khusus pemegang izin `documents.archive`. Terintegrasi penuh dengan Google Drive OAuth 2.0: saat dokumen diarsipkan, berkas otomatis dipindahkan ke folder **`Archive`** di Google Drive proyek dengan penamaan **`Archived_YYYYMMDD_HHMMSS_namafileaslinya`**, dan saat dipulihkan nama berkas dikembalikan ke nama aslinya. Direktur juga dapat mengatur daftar pengguna tertentu yang diizinkan melihat dokumen sensitif.

### 13. Pusat Laporan dan Ekspor (`reports`)
Menyediakan pratinjau data laporan secara dinamis berdasarkan jenis laporan (`proyek`, `keuangan`, `material`, `progres`, `invoice`, `aset`, `bulanan`), filter proyek, status, serta rentang tanggal, diikuti pengunduhan langsung berkas **PDF** berformat resmi perusahaan maupun **Excel** tabular sesuai hak akses masing masing modul.

### 14. Pusat Notifikasi (`notifications`)
Menampilkan daftar pemberitahuan operasional (persetujuan survei, validasi material, unggah nota, peminjaman atau pengembalian alat berat, dan aktivitas terkait) secara terpusat pada `NotificationsBody`, lengkap dengan penanda jumlah belum dibaca, tombol tandai sudah dibaca, serta integrasi notifikasi sistem Android melalui Firebase Cloud Messaging dan `LocalNotificationService`.

### 15. Profil dan Keamanan Akun (`profile`)
Memungkinkan setiap pengguna memperbarui informasi profil akun, mengganti kata sandi (yang secara otomatis membatalkan token sesi di perangkat lain), melihat daftar izin aktif milik akunnya sendiri, memantau status antrean sinkronisasi offline, dan melakukan logout aman.

### 16. Manajemen Pengguna dan Hak Akses Dinamis (`users`)
Memungkinkan Direktur dan pemegang izin pengelolaan pengguna untuk melihat statistik akun, menambah, mengubah, mengaktifkan atau menonaktifkan akun, serta mengatur 55 izin modular secara dinamis baik per akun maupun per jabatan tanpa perlu restart server.

### 17. Pengaturan Sistem dan Cadangan Rutin Database Bulanan (`settings`)
Terdiri atas dua halaman terpisah: `SystemSettingsPage` untuk mengubah identitas perusahaan (nama aplikasi, alamat, kontak, dan logo perusahaan), serta `DatabaseBackupPage` yang mengatur **jadwal cadangan otomatis database bulanan (setiap tanggal 1 pukul 02.00 WIB)** ke Google Drive, menjalankan pencadangan instan, menyalin tautan arsip, dan menampilkan panduan penggunaan berkas `.sql` bagi pengguna non IT serta langkah pemulihan melalui cPanel phpMyAdmin bagi Admin IT.

## 8. Struktur Direktori Proyek

```text
Simpro_Flutter/
  android/
    app/
      src/main/
        AndroidManifest.xml          Konfigurasi izin Android, label aplikasi SIMPRO, dan ikon launcher
        res/mipmap-*/ic_launcher.png Ikon aplikasi resmi SIMPRO untuk seluruh kepadatan layar
  assets/
    fonts/                           Font PlusJakartaSans (400, 500, 600, 700, 800)
    icons/                           15 aset ikon modul berformat SVG
    images/                          Aset icon.png resmi SIMPRO dan latar belakang halaman
  lib/
    main.dart                        Titik masuk aplikasi, tema global, dan seluruh PermissionGuard rute
    core/
      access_control.dart            Definisi 55 AppPermissions, AccessControl, dan widget PermissionGuard
      config/                        Pembaca konfigurasi API_BASE_URL dan preferensi server
      db/                            Definisi AppDatabase Drift SQLite (skema versi 5)
      di/                            Injeksi dependensi terpusat AppServices
      media/                         Pratinjau dan cache media gambar maupun dokumen
      network/                       ApiClient HTTP Sanctum, ApiException, dan ConnectivityService
      notifications/                 Integrasi Firebase Cloud Messaging dan notifikasi lokal Android
      observability/                 Pelaporan kesalahan sinkronisasi internal
      platform/                      Abstraksi operasi berkas native (outbox_files dan unduhan)
      security/                      Enkripsi lokal AES 256 GCM (LocalDataProtector)
      storage/                       Penyimpanan token Sanctum terenkripsi (SecureTokenStore)
      sync/                          OutboxService dan simproOutboxDispatcher untuk Android WorkManager
      ui/                            Komponen animasi motion, formulir modern, spotlight tour, dan PDF viewer
    features/                        17 modul fitur (authentication, clients, dashboard, documents,
                                     equipments, finance, invoices, material_requests, materials,
                                     notifications, profile, progress, projects, reports, settings,
                                     surveys, users) masing masing berisi data, domain, dan presentation
  test/                              17 berkas pengujian otomatis (total 74 skenario uji)
  .github/
    workflows/
      build-apk.yml                  Alur otomatisasi pengujian dan kompilasi APK Android di GitHub Actions
  pubspec.yaml                       Deklarasi versi aplikasi 1.0.0+1, SDK Dart, dan seluruh dependensi
```

## 9. Konfigurasi, Menjalankan di Lokal, dan Pengujian

### Konfigurasi Alamat Server (`API_BASE_URL`)

Aplikasi membaca alamat dasar API melalui `env.prod.json` (yang diabaikan oleh Git demi keamanan) atau flag `--dart-define`. Pastikan alamat menunjuk ke root API versi 1 tanpa garis miring penutup:

| Lingkungan Pengujian | Nilai `API_BASE_URL` |
| :--- | :--- |
| Android Emulator dengan backend lokal | `http://10.0.2.2:8080/api/v1` |
| Perangkat Android fisik pada WiFi yang sama | `http://<IP_LAN_KOMPUTER>:8080/api/v1` |
| Desktop Linux pada mesin yang sama dengan backend | `http://127.0.0.1:8080/api/v1` |
| Server Produksi cPanel | `https://simpro.arthamasgraha.com/api/v1` |

### Langkah Menjalankan di Komputer Lokal

1. Pastikan backend Laravel SIMPRO sudah berjalan dan database telah diisi akun melalui `UserSeeder` serta `RoleAndPermissionSeeder`.
2. Masuk ke direktori proyek mobile lalu buat berkas konfigurasi lokal dari contoh yang tersedia:

```bash
cd Simpro_Flutter
cp env.example.json env.prod.json
```

3. Pasang seluruh dependensi Dart dan Flutter lalu jalankan pada perangkat atau emulator Android:

```bash
flutter pub get
flutter run --dart-define-from-file=env.prod.json
```

### Pengujian Otomatis dan Analisis Kode

Proyek dilengkapi **17 berkas pengujian** dengan total **74 skenario uji** yang mencakup pengujian state BLoC seluruh modul, verifikasi enkripsi dan antrean offline (`core_offline_test.dart`), integrasi 15 modul API dengan cache SQLite (`api_connectivity_integration_test.dart`), pratinjau PDF, animasi motion, hingga widget test antar halaman (`widget_test.dart`).

1. Menjalankan analisis statis kode Dart:

```bash
flutter analyze
```

2. Menjalankan seluruh rangkaian pengujian:

```bash
flutter test
```

3. Menjalankan khusus pengujian mekanisme offline dan antrean outbox:

```bash
flutter test test/core_offline_test.dart
```

## 10. Otomatisasi Build APK Android di GitHub Actions

Kompilasi APK Android dilakukan secara terpusat melalui workflow `.github/workflows/build-apk.yml` (pemicu `workflow_dispatch` dengan pilihan varian `release` atau `debug`).

### Variabel dan Secret yang Diperlukan di GitHub

| Nama Konfigurasi | Lokasi di GitHub | Keterangan |
| :--- | :--- | :--- |
| `API_BASE_URL` | Variables (prioritas utama) atau Secrets | Alamat URL produksi backend SIMPRO yang disuntikkan ke `env.prod.json`. |
| `FIREBASE_GOOGLE_SERVICES_JSON_B64` | Secrets | Isi berkas `google-services.json` Firebase (mendukung format JSON mentah maupun Base64 satu baris). |
| `ANDROID_KEYSTORE_B64` | Secrets (khusus `release`) | Berkas `upload-keystore.jks` dalam format Base64 satu baris untuk penandatanganan APK rilis. |
| `ANDROID_KEY_ALIAS` | Secrets (khusus `release`) | Nama alias kunci pada keystore Android. |
| `ANDROID_KEYSTORE_PASSWORD` | Secrets (khusus `release`) | Kata sandi berkas keystore. |
| `ANDROID_KEY_PASSWORD` | Secrets (khusus `release`) | Kata sandi kunci penandatanganan rilis. |

### Tahapan Eksekusi Pipeline

1. **Checkout dan Persiapan Lingkungan**: Mengunduh kode repositori, menyiapkan Java 17 (Temurin) beserta cache Gradle, serta Flutter kanal stabil.
2. **Validasi dan Injeksi Konfigurasi**: Memvalidasi format `API_BASE_URL` lalu menulis `env.prod.json`, serta memvalidasi dan menempatkan `android/app/google-services.json`.
3. **Gerbang Kualitas Otomatis**: Menjalankan `flutter pub get`, `flutter analyze --no-fatal-infos`, dan seluruh 74 pengujian pada `flutter test` sebelum proses kompilasi dimulai.
4. **Konfigurasi Penandatanganan Rilis**: Khusus varian `release`, mendekode `ANDROID_KEYSTORE_B64` ke `android/upload-keystore.jks` dan menulis `android/key.properties`.
5. **Kompilasi dan Unggah Artefak APK**: Membangun berkas APK bernama aplikasi **SIMPRO** dengan ikon resmi SIMPRO serta nomor build otomatis dari `github.run_number`, lalu mengunggah hasilnya sebagai artefak GitHub Actions (`simpro-release-apk-<nomor>` atau `simpro-debug-apk-<nomor>`) yang tersimpan selama 14 hari.
