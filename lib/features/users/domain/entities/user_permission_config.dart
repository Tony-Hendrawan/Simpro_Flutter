import 'user_account_entity.dart';

class UserPermissionConfigData {
  final UserAccountEntity user;
  final Map<String, List<String>> groups;
  final Set<String> effectivePermissions;
  final List<DashboardWidgetToggle> dashboardWidgets;

  const UserPermissionConfigData({
    required this.user,
    required this.groups,
    required this.effectivePermissions,
    required this.dashboardWidgets,
  });

  static String moduleLabel(String group) {
    switch (group.trim().toLowerCase()) {
      case 'dashboard':
        return 'Beranda (Dashboard)';
      case 'clients':
        return 'Klien & Vendor';
      case 'projects':
        return 'Proyek';
      case 'progress':
        return 'Progres Lapangan';
      case 'materials':
        return 'Stok & Gudang Material';
      case 'material_requests':
        return 'Pengajuan Material & Pinjam Alat';
      case 'equipments':
        return 'Alat Berat & Aset';
      case 'finance':
        return 'Keuangan Proyek';
      case 'documents':
        return 'Dokumen Proyek';
      case 'invoices':
        return 'Invoice & Kwitansi';
      case 'reports':
        return 'Pusat Laporan & Ekspor';
      case 'users':
        return 'Kelola Pengguna & Akses';
      case 'site-surveys':
      case 'site_surveys':
        return 'Survei Lokasi';
      case 'settings':
        return 'Pengaturan & Backup Database';
      default:
        final clean = group.replaceAll('-', ' ').replaceAll('_', ' ').trim();
        if (clean.isEmpty) return 'Modul Lainnya';
        return clean[0].toUpperCase() + clean.substring(1);
    }
  }

  static String describe(String permission) {
    switch (permission.trim()) {
      case 'dashboard.view':
        return 'Membuka halaman Beranda dan melihat ringkasan utama proyek';
      case 'dashboard.activities':
        return 'Melihat daftar aktivitas terbaru pengguna pada halaman Beranda';
      case 'clients.view':
        return 'Melihat daftar serta informasi lengkap Klien dan Vendor';
      case 'clients.create':
        return 'Menambahkan dan mendaftarkan data Klien atau Vendor baru';
      case 'clients.edit':
        return 'Mengubah atau memperbarui data Klien dan Vendor yang sudah ada';
      case 'clients.delete':
        return 'Menghapus data Klien atau Vendor dari sistem';
      case 'projects.view':
        return 'Melihat daftar proyek dan jadwal pelaksanaan proyek';
      case 'projects.detail':
        return 'Melihat halaman detail lengkap proyek (nominal keuangan tetap tersembunyi tanpa izin Lihat Keuangan)';
      case 'projects.create':
        return 'Membuat dan mendaftarkan proyek baru beserta target anggarannya';
      case 'projects.edit':
        return 'Mengubah informasi, status, dan detail proyek yang berjalan';
      case 'projects.delete':
        return 'Menghapus atau mengarsipkan data proyek dari sistem';
      case 'progress.view':
        return 'Melihat riwayat dan capaian persentase progres fisik lapangan';
      case 'progress.create':
        return 'Mengirim laporan pembaruan progres fisik beserta foto lapangan';
      case 'materials.view':
        return 'Melihat daftar stok bahan, material gudang, dan inventaris';
      case 'materials.create':
        return 'Menambahkan data bahan atau stok material baru ke gudang';
      case 'materials.edit':
        return 'Mengubah data stok, satuan, atau harga bahan di gudang';
      case 'materials.delete':
        return 'Menghapus data bahan atau stok material dari daftar gudang';
      case 'materials.delete_requested':
        return 'Menghapus riwayat pengajuan material yang sudah disetujui';
      case 'material_requests.view':
        return 'Melihat daftar pengajuan material dan peminjaman alat';
      case 'material_requests.view_all':
        return 'Melihat seluruh pengajuan material dari semua pemohon';
      case 'material_requests.approve':
        return 'Halaman Validasi Material: menyetujui, menolak, dan memvalidasi pengajuan material';
      case 'material_requests.create':
        return 'Membuat pengajuan pembelian material atau peminjaman alat baru';
      case 'material_requests.edit':
        return 'Mengunggah nota pembelian, bukti bayar, dan memperbarui pengajuan material';
      case 'material_requests.delete':
        return 'Membatalkan atau menghapus pengajuan material yang masih menunggu';
      case 'equipments.view':
        return 'Melihat daftar inventaris alat berat, aset, dan status pemakaiannya';
      case 'equipments.create':
        return 'Mendaftarkan alat berat atau aset baru beserta kode inventarisnya';
      case 'equipments.edit':
        return 'Mengubah status ketersediaan, lokasi proyek, atau detail alat berat';
      case 'equipments.delete':
        return 'Menghapus data alat berat atau aset dari daftar inventaris';
      case 'finance.view':
        return 'Melihat ringkasan arus kas, pemasukan, pengeluaran, dan kategori keuangan';
      case 'finance.create':
        return 'Mencatat transaksi kas masuk/keluar, mengelola kategori, dan membatalkan transaksi';
      case 'documents.view':
        return 'Melihat, mencari, dan mengunduh dokumen proyek yang tersimpan';
      case 'documents.create':
        return 'Mengunggah dokumen proyek baru dan mengubah rincian dokumen';
      case 'documents.delete':
        return 'Menghapus berkas dokumen proyek secara permanen';
      case 'documents.archive':
        return 'Memindahkan dokumen ke folder arsip proyek atau memulihkannya kembali';
      case 'invoices.view':
        return 'Melihat daftar serta pratinjau Invoice Tagihan dan Kwitansi Pembayaran';
      case 'invoices.create':
        return 'Membuat, mengubah, menandai lunas, dan mengarsipkan Invoice atau Kwitansi';
      case 'invoices.delete':
        return 'Menghapus dokumen Invoice atau Kwitansi dari daftar';
      case 'reports.view':
        return 'Membuka halaman Pusat Laporan dan melihat pratinjau data laporan';
      case 'reports.export':
        return 'Mengunduh dan mencetak laporan proyek dalam format PDF atau Excel';
      case 'reports.recent_exports':
        return 'Melihat riwayat aktivitas ekspor laporan terbaru';
      case 'users.view':
        return 'Melihat daftar akun pengguna dan role yang terdaftar';
      case 'users.create':
        return 'Menambahkan dan mendaftarkan akun pengguna baru';
      case 'users.edit':
        return 'Mengubah profil, role, atau kata sandi akun pengguna';
      case 'users.delete':
        return 'Menghapus akun pengguna dari sistem';
      case 'users.manage_permissions':
        return 'Mengatur hak akses modul dan tampilan beranda per pengguna maupun role';
      case 'site-surveys.view':
        return 'Melihat daftar hasil survei lokasi beserta foto dan dokumentasinya';
      case 'site-surveys.requests.view':
        return 'Halaman Pengajuan Survei: melihat pengajuan survei milik sendiri';
      case 'site-surveys.requests.view_all':
        return 'Halaman Pengajuan Survei: melihat seluruh pengajuan survei dari semua pemohon';
      case 'site-surveys.requests.create':
        return 'Halaman Pengajuan Survei: membuat pengajuan survei lokasi baru';
      case 'site-surveys.requests.edit':
        return 'Halaman Pengajuan Survei: mengubah draf atau revisi pengajuan survei';
      case 'site-surveys.create':
        return 'Membuat dan mengirimkan laporan survei lokasi baru';
      case 'site-surveys.edit':
        return 'Mengubah atau merevisi laporan survei lokasi yang belum disetujui';
      case 'site-surveys.approve':
        return 'Halaman Validasi Survei: meninjau, menyetujui, atau menolak laporan survei lokasi';
      case 'site-surveys.delete':
        return 'Menghapus laporan survei lokasi dari sistem';
      case 'site-surveys.photo_setting':
        return 'Mengatur kewajiban unggah foto saat survei lokasi';
      case 'settings.view':
        return 'Membuka halaman Info Perusahaan dan pengaturan identitas aplikasi';
      case 'settings.edit':
        return 'Mengubah nama aplikasi, logo, dan identitas perusahaan';
      case 'settings.backup_database':
        return 'Mengakses halaman Backup Database serta menjalankan pencadangan ke Google Drive atau unduh SQL';
      default:
        final parts = permission.split('.');
        final mod = moduleLabel(parts.isNotEmpty ? parts.first : '');
        final act = parts.length > 1 ? parts[1] : 'akses';
        switch (act) {
          case 'view':
            return 'Melihat data pada modul $mod';
          case 'create':
            return 'Menambahkan data baru pada modul $mod';
          case 'edit':
            return 'Mengubah data pada modul $mod';
          case 'delete':
            return 'Menghapus data pada modul $mod';
          case 'export':
            return 'Mengunduh atau mengekspor data pada modul $mod';
          case 'approve':
            return 'Menyetujui atau menolak pengajuan pada modul $mod';
          default:
            return 'Mengakses fitur ${act.replaceAll('_', ' ')} pada modul $mod';
        }
    }
  }
}

class DashboardWidgetToggle {
  final String key;
  final String label;
  final String description;
  final bool visible;

  const DashboardWidgetToggle({
    required this.key,
    required this.label,
    required this.description,
    required this.visible,
  });
}
