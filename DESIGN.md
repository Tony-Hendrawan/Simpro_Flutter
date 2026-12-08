# DESIGN.md — SIMPRO Mobile (`Simpro_Flutter`)

> Panduan Design System, Arsitektur UI/UX, Inventaris Seluruh Halaman, dan Prompt Siap Pakai untuk **Google Stitch** — Aplikasi Mobile Manajemen Proyek Konstruksi **PT Arthamas Graha (SIMPRO)**.

---

## 1. Identitas Produk & Karakter UX
- **Nama Aplikasi:** SIMPRO Mobile (Sistem Informasi Manajemen Proyek — PT Arthamas Graha)
- **Target Pengguna (Multi-Role):**
  - **Owner / Direktur:** Memantau ringkasan keuangan, progres proyek, persetujuan survei & material, invoice, dan aktivitas sistem.
  - **Admin Sistem:** Mengelola pengguna, hak akses, pengaturan sistem, dan memantau log aktivitas + traffic IP.
  - **Pengawas Lapangan:** Menginput survei lokasi, foto progres harian, dan pengajuan kebutuhan material dari lapangan.
  - **Logistik / Gudang:** Mengelola stok material gudang, transaksi masuk/keluar, dan status alat berat/peralatan proyek.
- **Prinsip Desain (Human-Centered Mobile UX):**
  - **Bersih, Solid, Modern (Tanpa Gradient Berlebihan):** Permukaan kartu putih solid (`#FFFFFF`) di atas latar abu-abu sangat lembut (`#F8FAFC`) agar nyaman dilihat di dalam ruangan maupun di bawah sinar matahari lapangan.
  - **Minimalis & Informatif:** Hierarki angka/status tegas, whitespace lega, label Bahasa Indonesia yang natural dan ringkas.
  - **Ergonomis untuk Ibu Jari:** Area sentuh minimal `48x48dp`, aksi utama mudah dijangkau di bagian bawah (*bottom sheet* & *docked footer*), tanpa komponen yang saling tumpang tindih.
  - **Animasi Halus & Ringan:** *Sliding indicator*, *micro-bounce* ringan, transisi halus 60fps tanpa efek blur berat (`BackdropFilter`).

---

## 2. Design Tokens (Warna, Tipografi, Radius, Spasi)

### Palet Warna Solid (`AppColors`)
| Token | Hex | Penggunaan |
| :--- | :--- | :--- |
| `background` | `#F8FAFC` | Latar belakang utama kanvas halaman |
| `surface` | `#FFFFFF` | Kartu, bottom sheet, docked footer, input field |
| `border` | `#E2E8F0` | Garis tepi halus kartu, pemisah, dan tepi footer |
| `ink` | `#0F172A` | Teks judul utama, nominal, angka KPI |
| `muted` | `#64748B` | Teks sekunder, label metadata, ikon non-aktif |
| `subtle` | `#94A3B8` | Placeholder input, timestamp ringan |
| `primary` | `#1D4ED8` | Warna aksen utama, tombol CTA, tab aktif |
| `primarySoft` | `#EFF6FF` | Latar kapsul aktif (*pill*), chip terpilih, badge info |
| `success` | `#059669` | Status selesai/disetujui/lunas |
| `successSoft` | `#ECFDF5` | Latar badge sukses |
| `warning` | `#D97706` | Status pending/menunggu/stok menipis/mode offline |
| `warningSoft` | `#FFFBEB` | Latar badge peringatan |
| `danger` | `#E11D48` | Status ditolak/belum lunas/stok habis/badge notifikasi |
| `dangerSoft` | `#FFF1F2` | Latar badge bahaya |

### Tipografi
- **Font Family:** `Plus Jakarta Sans` atau `Inter` (clean geometric sans-serif dengan *tabular numbers* untuk nominal Rupiah & persentase).
- **Skala Teks:**
  - `Display / KPI Angka`: `22–26px`, SemiBold/Bold (`w700`), `#0F172A`
  - `Page Title`: `18–20px`, Bold (`w700`), `#0F172A`
  - `Section Title`: `15–16px`, SemiBold (`w600`), `#0F172A`
  - `Body / Card Title`: `13–14px`, Medium/SemiBold (`w500–w600`), `#0F172A`
  - `Caption / Metadata`: `11–12px`, Regular/Medium (`w400–w500`), `#64748B`
  - `Bottom Nav Label`: `11px`, Medium/Bold (`w500` non-aktif, `w700` aktif)

### Bentuk, Radius & Elevasi
- **Card Radius:** `16px` – `18px`, border `1px solid #E2E8F0`, shadow sangat tipis (`0 4px 14px rgba(15,23,42,0.04)`).
- **Button & Input Radius:** `12px` – `14px`, tinggi tombol utama `48px`.
- **Chip / Badge Radius:** `999px` (pill) atau `10px`.
- **Bottom Sheet Radius:** `topLeft: 24px`, `topRight: 24px`.
- **Docked Bottom Navigation Bar:** Full-width menyatu dengan dasar layar + *safe area*, sudut atas membulat `BorderRadius.vertical(top: Radius.circular(22))`, latar putih solid `#FFFFFF`, border `#E2E8F0`, *sliding top accent bar* `#1D4ED8`, *sliding soft pill* `#EFF6FF`.
- **Grid & Padding Standar:** Padding horizontal layar `16px`, jarak antar kartu `12px`, jarak antar seksi `20px`.

---

## 3. Komponen Inti yang Konsisten di Semua Halaman
1. **Docked Bottom Navigation Bar (4 Tab):**
   - **Beranda** (ikon rumah `home_outlined` / `home_rounded`)
   - **Modul** (ikon grid `grid_view_outlined` / `grid_view_rounded`)
   - **Notifikasi** (ikon lonceng `notifications_outlined` / `notifications_rounded` + badge angka merah)
   - **Profil** (ikon akun `person_outline_rounded` / `person_rounded`)
2. **Offline Sync Banner:** Strip tipis di atas konten saat offline atau ada antrean sinkronisasi data lokal.
3. **Minimalist View Document Button:** Tombol modern minimalis teks **`Lihat`** dengan ikon mata (`visibility_outlined`) pada seluruh halaman dokumen/invoice/keuangan/laporan.
4. **Filter Sheet & Search Bar:** Pencarian ringkas + chip filter sederhana (maksimal 2–3 kategori jelas agar tidak membingungkan pengguna).
5. **Status Pill & Feedback Dialog:** Popup sukses (centang hijau modern) dan gagal (silang merah modern), bukan banner error mentah.

---

## 4. Inventaris Lengkap Seluruh Halaman (`Simpro_Flutter`)

### A. Autentikasi
1. **Welcome & Login (`authentication_page.dart`)**
   - Layar pembuka bersih dengan logo PT Arthamas Graha / SIMPRO, transisi mulus ke form masuk (Email/Username, Password dengan toggle tampil/sembunyi, tombol Masuk solid biru, pesan validasi & proteksi percobaan login).

### B. Navigasi Utama (4 Tab Dashboard)
2. **Beranda / Dashboard (`dashboard_page.dart`)**
   - Header sapaan pengguna + peran + tanggal Indonesia + tombol notifikasi.
   - Kartu ringkasan utama (16:9 / KPI cards): Proyek Aktif, Progres Rata-rata, Ringkasan Keuangan/Stok sesuai peran.
   - Monitoring Ringkas (Validasi Survei, Pengajuan Material, Stok Gudang).
   - **Aktivitas Sistem** dengan filter sederhana (`Semua`, `Operasional`, `Akses & Sistem`) + daftar log bersih tanpa teks teknis perangkat (IP hanya tampil untuk Admin Sistem).
3. **Menu Modul (`dashboard_page.dart` — Tab Modul)**
   - Grid kategori rapi berisi seluruh modul sesuai hak akses pengguna (Proyek, Klien, Survei, Validasi Survei, Progres, Material, Pengajuan Material, Alat, Keuangan, Invoice, Dokumen, Laporan, Pengguna, Pengaturan).
4. **Notifikasi (`notifications_body.dart`)**
   - Filter Semua / Belum Dibaca, tombol *Tandai semua dibaca*, daftar kartu notifikasi dengan indikator titik biru untuk yang belum dibaca, dan navigasi langsung ke modul terkait.
5. **Profil & Akun (`profile_page.dart`)**
   - Kartu identitas pengguna (avatar inisial, nama, email, peran), info aplikasi & sinkronisasi offline, ubah kata sandi, dan tombol Keluar.

### C. Operasional & Proyek
6. **Daftar & Detail Proyek (`projects_page.dart`)**
   - Filter status proyek, kartu proyek dengan nama, klien, progres bar persentase, rentang tanggal, nilai kontrak Rupiah, serta *bottom sheet* detail & form edit/tambah.
7. **Manajemen Klien (`clients_page.dart`)**
   - Pencarian klien, kartu perusahaan/kontak klien (nama, telepon, email, alamat, jumlah proyek), *detail sheet*, dan form tambah/edit.
8. **Pengajuan Survei (`survey_submission_page.dart`)**
   - Form input survei lokasi oleh pengawas: pilih proyek/klien, tanggal, keterangan, unggah foto lapangan (batas 20 MB dengan preview gambar), simpan draf atau ajukan.
9. **Daftar Survei (`surveys_page.dart`)**
   - Daftar hasil survei beserta status (Draft, Diajukan, Disetujui, Ditolak), preview foto zoomable, aksi revisi/ajukan/hapus.
10. **Validasi Survei (`survey_approvals_page.dart`)**
    - Khusus approver/Owner: tinjau foto & catatan survei, tombol Setujui (hijau solid) dan Tolak (dialog alasan penolakan modern).
11. **Laporan Progres Harian (`progress_report_page.dart`)**
    - Pilih proyek aktif, slider/input persentase progres, catatan pekerjaan, unggah foto dokumentasi (batas 20 MB), tombol kirim progres.
12. **Riwayat Progres (`progress_history_page.dart`)**
    - Timeline vertikal riwayat progres per proyek, foto dokumentasi, persentase kenaikan, dan nama pengawas.

### D. Logistik & Peralatan
13. **Stok Material & Transaksi (`materials_page.dart`)**
    - Tab Material Gudang & Material Proyek, indikator stok (Aman / Menipis / Habis), pencarian, dan riwayat transaksi material masuk/keluar.
14. **Pengajuan Material (`material_requests_page.dart`)**
    - Daftar permintaan material dari lapangan, filter status, aksi buat pengajuan baru, serta aksi persetujuan/penolakan khusus Owner.
15. **Aset & Peralatan Proyek (`equipments_page.dart`)**
    - Daftar alat berat & peralatan, status (Tersedia, Dipakai di Proyek, Perawatan), dan *bottom sheet* ubah status/penempatan proyek.

### E. Keuangan, Dokumen & Laporan
16. **Keuangan (`finance_page.dart`)**
    - Ringkasan Pemasukan, Pengeluaran, Saldo Bersih, daftar transaksi keuangan dengan kategori & proyek, tombol **`Lihat`** (ikon mata) untuk bukti/dokumen PDF.
17. **Invoice & Penagihan (`invoices_page.dart`)**
    - Kartu statistik Lunas / Belum Lunas / Total Tagihan, filter status & tipe, kartu invoice dengan nominal Rupiah, toggle status lunas, dan tombol **`Lihat`** (ikon mata) ke pratinjau PDF.
18. **Dokumen Perusahaan (`documents_page.dart`)**
    - Daftar dokumen legal/kontrak/proyek, kategori dokumen, tanggal unggah, tombol **`Lihat`** (ikon mata) untuk membuka PDF, dan tombol unggah dokumen.
19. **Pratinjau Dokumen PDF (`pdf_preview_page.dart`)**
    - Header bersih dengan judul dokumen, indikator halaman (`1 / 5`), area viewer PDF penuh layar yang tajam, tombol bagikan/unduh di sudut kanan atas.
20. **Ekspor Laporan (`reports_export_page.dart`)**
    - Pilih jenis laporan (Proyek, Keuangan, Material, Progres), pilih proyek, pilih format (PDF/Excel), tombol ekspor, dan daftar riwayat ekspor terbaru lengkap dengan tombol **`Lihat`** (ikon mata).

### F. Administrasi Sistem
21. **Manajemen Pengguna (`users_management_page.dart`)**
    - Daftar pengguna dengan badge peran (Owner, Admin, Pengawas, Logistik), status aktif/non-aktif, pencarian, dan form tambah/edit akun & hak akses.
22. **Pengaturan Sistem (`system_settings_page.dart`)**
    - Pengaturan profil perusahaan (nama, email, telepon, alamat), preferensi notifikasi (*switch*), dan informasi versi aplikasi.

---

## 5. Prompt Siap Pakai untuk Google Stitch

### Prompt Utama (Paste Pertama Kali di Stitch + Lampirkan `DESIGN.md`)
```text
Design a modern, clean, minimalist Indonesian mobile app UI (390x844 mobile viewport) for "SIMPRO — Construction Project Management" by PT Arthamas Graha.

Visual Style & Tokens:
- Clean enterprise SaaS mobile aesthetic (inspired by Linear, Stripe, and modern fintech apps), NO heavy gradients, NO dark glassmorphism blur.
- Background: #F8FAFC, Surface Cards: solid #FFFFFF with 1px #E2E8F0 border and subtle elevation shadow, Primary Accent: solid #1D4ED8 with soft tint #EFF6FF, Ink text: #0F172A, Muted text: #64748B, Success: #059669, Warning: #D97706, Danger: #E11D48.
- Typography: Plus Jakarta Sans, clear visual hierarchy, tabular numbers for Indonesian Rupiah (Rp) and percentages.
- Generous spacing (16px screen padding, 12px card gap, 16px card radius), comfortable 48dp touch targets for field & executive users.
- Bottom Navigation Bar: Docked full-width white solid bar (#FFFFFF) with rounded top-left and top-right corners (22px radius), subtle #E2E8F0 border, sliding blue top indicator + soft blue active pill (#EFF6FF). 4 tabs in Bahasa Indonesia: Beranda (house icon), Modul (grid icon), Notifikasi (bell icon with red badge), Profil (user icon).

Start by designing the 4 core screens with 100% consistent design language in Bahasa Indonesia:
1. Beranda (Dashboard): Greeting header with role badge & date, 2x2 clean KPI summary cards (Proyek Aktif, Rata-rata Progres, Menunggu Validasi, Saldo/Tagihan), Monitoring Ringkas horizontal cards, and a clean Aktivitas Sistem list with simple filter chips (Semua, Operasional, Akses & Sistem).
2. Modul: Categorized modern 2-column or 3-column icon grid (Operasional & Proyek, Logistik & Aset, Keuangan & Dokumen, Administrasi).
3. Notifikasi: Filter chips (Semua, Belum Dibaca), "Tandai semua dibaca" action, clean notification list with unread blue dot.
4. Profil: User profile card with role badge, sync status tile, change password, and clean logout button.
```

### Prompt Lanjutan per Grup Halaman (Paste Setelah 4 Layar Utama Jadi)

**Batch 2 — Login & Operasional Proyek:**
```text
Using the exact same SIMPRO design system (solid white cards on #F8FAFC, #1D4ED8 primary, Plus Jakarta Sans, Bahasa Indonesia, no gradients), design the following mobile screens (390x844):
1. Halaman Login: Minimalist centered corporate logo, clean email & password inputs with eye toggle, solid #1D4ED8 "Masuk" button, clean modern feel.
2. Daftar Proyek: Search bar, status filter pills (Semua, Berjalan, Selesai), project cards showing project name, client name, linear progress bar with %, contract value in Rp, and date range.
3. Pengajuan & Daftar Survei: Clean survey cards with status pills (Diajukan, Disetujui, Ditolak), thumbnail photo preview, and a clean survey submission form with photo upload card (20 MB hint).
4. Validasi Survei: Review card with large site photo, notes, and clear bottom action bar with solid green "Setujui" and outlined red "Tolak" buttons.
5. Laporan & Riwayat Progres: Project selector, interactive progress percentage slider, photo attachment grid, and vertical timeline history.
```

**Batch 3 — Logistik, Keuangan, Dokumen & Admin:**
```text
Using the exact same SIMPRO design system (solid white cards on #F8FAFC, #1D4ED8 primary, Plus Jakarta Sans, Bahasa Indonesia, no gradients), design the following mobile screens (390x844):
1. Stok Material & Pengajuan Material: Segmented tab (Gudang / Proyek), stock cards with color-coded status pills (Aman, Menipis, Habis), and material request approval cards.
2. Aset & Peralatan: Equipment cards with availability status and assigned project label.
3. Keuangan & Invoice: Summary stat cards (Pemasukan, Pengeluaran, Lunas, Belum Lunas), clean invoice/transaction cards featuring a minimalist "Lihat" button with an eye icon to open PDF preview.
4. Dokumen & Pratinjau PDF: Document list with category badges and minimalist "Lihat" eye-icon button, plus a full-screen clean PDF Preview screen with page indicator and share/download button.
5. Ekspor Laporan, Manajemen Pengguna & Pengaturan Sistem: Report export form (type, project, PDF/Excel) + recent exports list; User list with role badges; Clean system settings switches.
```
