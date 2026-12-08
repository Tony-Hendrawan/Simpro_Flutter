import 'package:flutter/material.dart';

class DashboardSummary {
  final int activeProjects;
  final int finishedProjects;
  final int planningProjects;
  final int totalProjects;
  final int pendingSurveysCount;
  final int pendingMaterialRequestsCount;
  final int availableEquipmentsCount;
  final int borrowedEquipmentsCount;
  final int unreadNotificationsCount;

  // Null bila user tidak punya izin finance.view
  final double? totalBudgetValue;
  final double? totalSpentValue;
  final double? totalRemainingBudgetValue;
  final double? materialDeliveredValue;

  final String totalRab;
  final String realisasiBiaya;
  final String sisaAnggaran;
  final double realisasiPercent;
  final String budgetStatus;

  final Map<String, bool> capabilities;
  final Map<String, bool> widgets;
  final String? headerSubtitle;
  final DashboardOperationalStats operationalStats;
  final DashboardLogisticsData? logisticsOverview;
  final DashboardFieldSurveyData? fieldSurveys;
  final DashboardWorkspaceData? workspaceOverview;

  final List<ProjectProgressItem> projectProgress;
  final List<ExpenseCategoryItem> expenseCategories;
  final List<DashboardSurveyPreview> pendingSurveys;
  final List<DashboardActivityItem> recentActivities;

  final bool isFromCache;
  final DateTime? fetchedAt;
  final String? cacheReason;

  const DashboardSummary({
    required this.activeProjects,
    required this.finishedProjects,
    this.planningProjects = 0,
    required this.totalProjects,
    this.pendingSurveysCount = 0,
    this.pendingMaterialRequestsCount = 0,
    this.availableEquipmentsCount = 0,
    this.borrowedEquipmentsCount = 0,
    this.unreadNotificationsCount = 0,
    this.totalBudgetValue,
    this.totalSpentValue,
    this.totalRemainingBudgetValue,
    this.materialDeliveredValue,
    required this.totalRab,
    required this.realisasiBiaya,
    required this.sisaAnggaran,
    required this.realisasiPercent,
    required this.budgetStatus,
    this.capabilities = const {},
    this.widgets = const {},
    this.headerSubtitle,
    this.operationalStats = const DashboardOperationalStats(),
    this.logisticsOverview,
    this.fieldSurveys,
    this.workspaceOverview,
    required this.projectProgress,
    required this.expenseCategories,
    this.pendingSurveys = const [],
    this.recentActivities = const [],
    this.isFromCache = false,
    this.fetchedAt,
    this.cacheReason,
  });

  bool showWidget(String key) => widgets[key] == true;

  bool cap(String key) => capabilities[key] == true;

  /// Salin ringkasan dengan metadata cache terbaru (offline / fallback server).
  DashboardSummary copyWithCacheState({
    required bool isFromCache,
    DateTime? fetchedAt,
    String? cacheReason,
  }) {
    return DashboardSummary(
      activeProjects: activeProjects,
      finishedProjects: finishedProjects,
      planningProjects: planningProjects,
      totalProjects: totalProjects,
      pendingSurveysCount: pendingSurveysCount,
      pendingMaterialRequestsCount: pendingMaterialRequestsCount,
      availableEquipmentsCount: availableEquipmentsCount,
      borrowedEquipmentsCount: borrowedEquipmentsCount,
      unreadNotificationsCount: unreadNotificationsCount,
      totalBudgetValue: totalBudgetValue,
      totalSpentValue: totalSpentValue,
      totalRemainingBudgetValue: totalRemainingBudgetValue,
      materialDeliveredValue: materialDeliveredValue,
      totalRab: totalRab,
      realisasiBiaya: realisasiBiaya,
      sisaAnggaran: sisaAnggaran,
      realisasiPercent: realisasiPercent,
      budgetStatus: budgetStatus,
      capabilities: capabilities,
      widgets: widgets,
      headerSubtitle: headerSubtitle,
      operationalStats: operationalStats,
      logisticsOverview: logisticsOverview,
      fieldSurveys: fieldSurveys,
      workspaceOverview: workspaceOverview,
      projectProgress: projectProgress,
      expenseCategories: expenseCategories,
      pendingSurveys: pendingSurveys,
      recentActivities: recentActivities,
      isFromCache: isFromCache,
      fetchedAt: fetchedAt ?? this.fetchedAt,
      cacheReason: cacheReason,
    );
  }
}

class ProjectProgressItem {
  final int id;
  final String projectCode;
  final String projectName;
  final String location;
  final String status;
  final double progressFisik;
  final String rab;
  final String realisasi;
  final double realisasiPercent;

  const ProjectProgressItem({
    this.id = 0,
    this.projectCode = '',
    required this.projectName,
    this.location = '',
    this.status = 'aktif',
    required this.progressFisik,
    this.rab = '-',
    this.realisasi = '-',
    this.realisasiPercent = 0,
  });
}

class ExpenseCategoryItem {
  final String category;
  final double amount;
  final String amountFormatted;
  final Color color;

  const ExpenseCategoryItem({
    required this.category,
    required this.amount,
    required this.amountFormatted,
    required this.color,
  });
}

class DashboardSurveyPreview {
  final int id;
  final String projectName;
  final String surveyorName;
  final String status;
  final String soilType;

  const DashboardSurveyPreview({
    required this.id,
    required this.projectName,
    required this.surveyorName,
    required this.status,
    required this.soilType,
  });
}

class DashboardActivityItem {
  final int id;
  final int? projectId;
  final String user;
  final String action;
  final String target;
  final String timeAgo;
  final String? createdAt;

  const DashboardActivityItem({
    required this.id,
    this.projectId,
    required this.user,
    required this.action,
    required this.target,
    required this.timeAgo,
    this.createdAt,
  });

  factory DashboardActivityItem.fromJson(Map<String, dynamic> json) {
    return DashboardActivityItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      projectId: (json['project_id'] as num?)?.toInt(),
      user: json['user']?.toString() ?? 'Sistem',
      action: json['action']?.toString() ?? '',
      target: json['target']?.toString() ?? '',
      timeAgo: json['time_ago']?.toString() ?? '',
      createdAt: json['created_at']?.toString(),
    );
  }

  /// Kategori sederhana untuk filter UX: `akses` (Login/User/Sistem) atau `operasional` (Proyek/Keuangan/Logistik).
  String get simpleCategory {
    final hay = '$target $action'.toLowerCase();
    if (hay.contains('login') ||
        hay.contains('logout') ||
        hay.contains('autentikasi') ||
        hay.contains('pengguna') ||
        hay.contains('user') ||
        hay.contains('role') ||
        hay.contains('akses') ||
        hay.contains('pengaturan') ||
        hay.contains('sistem')) {
      return 'akses';
    }
    return 'operasional';
  }

  /// Memformat teks aktivitas agar ramah pengguna:
  /// - Menghapus label teknis `(flutter_android)` / `(flutter_ios)`.
  /// - Menyembunyikan alamat IP untuk Owner/non-admin; tetap menampilkannya untuk Admin Sistem.
  String displayAction({required bool showIpAddress}) {
    var text = action.trim();
    if (text.isEmpty) return '';

    text = text
        .replaceAll(RegExp(r'\s*\((?:flutter_android|flutter_ios|flutter_web|mobile_app)\)', caseSensitive: false), ' melalui Aplikasi Mobile')
        .replaceAll(RegExp(r'\b(?:flutter_android|flutter_ios|flutter_web)\b', caseSensitive: false), 'Aplikasi Mobile');

    if (!showIpAddress) {
      text = text
          .replaceAll(RegExp(r'\s*[\(\[]?\s*(?:dari\s+)?ip(?:\s*address)?\s*[:=]?\s*[0-9a-fA-F:\.]+\s*[\)\]]?', caseSensitive: false), '')
          .replaceAll(RegExp(r'\s*\(\s*\d{1,3}(?:\.\d{1,3}){3}\s*\)'), '')
          .replaceAll(RegExp(r'\s+dari\s+\d{1,3}(?:\.\d{1,3}){3}\b', caseSensitive: false), '')
          .replaceAll(RegExp(r'\b\d{1,3}(?:\.\d{1,3}){3}\b'), '');
    }

    text = text.replaceAll(RegExp(r'\s{2,}'), ' ').replaceAll(RegExp(r'\s+([.,])'), r'$1').trim();
    return text;
  }
}

/// Statistik operasional lintas peran dari API `/api/v1/dashboard`.
class DashboardOperationalStats {
  final int mrPending;
  final int mrApproved;
  final int warehouseTotal;
  final int warehouseLowStock;
  final int equipAvailable;
  final int equipBorrowed;
  final int clientsTotal;
  final int documentsTotal;

  const DashboardOperationalStats({
    this.mrPending = 0,
    this.mrApproved = 0,
    this.warehouseTotal = 0,
    this.warehouseLowStock = 0,
    this.equipAvailable = 0,
    this.equipBorrowed = 0,
    this.clientsTotal = 0,
    this.documentsTotal = 0,
  });

  factory DashboardOperationalStats.fromJson(Map<String, dynamic> json) {
    return DashboardOperationalStats(
      mrPending: (json['mr_pending'] as num?)?.toInt() ?? 0,
      mrApproved: (json['mr_approved'] as num?)?.toInt() ?? 0,
      warehouseTotal: (json['warehouse_total'] as num?)?.toInt() ?? 0,
      warehouseLowStock: (json['warehouse_low_stock'] as num?)?.toInt() ?? 0,
      equipAvailable: (json['equip_available'] as num?)?.toInt() ?? 0,
      equipBorrowed: (json['equip_borrowed'] as num?)?.toInt() ?? 0,
      clientsTotal: (json['clients_total'] as num?)?.toInt() ?? 0,
      documentsTotal: (json['documents_total'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Ringkasan modul Logistik & Aset untuk akun non-keuangan.
class DashboardLogisticsData {
  final List<LogisticsRequestPreview> recentRequests;
  final List<LowStockMaterialPreview> lowStockItems;
  final List<BorrowedEquipmentPreview> borrowedEquipments;

  const DashboardLogisticsData({
    this.recentRequests = const [],
    this.lowStockItems = const [],
    this.borrowedEquipments = const [],
  });

  factory DashboardLogisticsData.fromJson(Map<String, dynamic> json) {
    return DashboardLogisticsData(
      recentRequests: (json['recent_requests'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => LogisticsRequestPreview.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      lowStockItems: (json['low_stock_items'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => LowStockMaterialPreview.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      borrowedEquipments: (json['borrowed_equipments'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => BorrowedEquipmentPreview.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}

class LogisticsRequestPreview {
  final int id;
  final String materialName;
  final String materialUnit;
  final double quantity;
  final String status;
  final String projectName;

  const LogisticsRequestPreview({
    required this.id,
    required this.materialName,
    required this.materialUnit,
    required this.quantity,
    required this.status,
    required this.projectName,
  });

  factory LogisticsRequestPreview.fromJson(Map<String, dynamic> json) {
    return LogisticsRequestPreview(
      id: (json['id'] as num?)?.toInt() ?? 0,
      materialName: json['material_name']?.toString() ?? '-',
      materialUnit: json['material_unit']?.toString() ?? '',
      quantity: (json['quantity'] as num?)?.toDouble() ?? 0,
      status: json['status']?.toString() ?? 'pending',
      projectName: json['project_name']?.toString() ?? 'Tanpa proyek',
    );
  }
}

class LowStockMaterialPreview {
  final int id;
  final String name;
  final double stock;
  final double minimumStock;
  final String unit;

  const LowStockMaterialPreview({
    required this.id,
    required this.name,
    required this.stock,
    required this.minimumStock,
    required this.unit,
  });

  factory LowStockMaterialPreview.fromJson(Map<String, dynamic> json) {
    return LowStockMaterialPreview(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? '-',
      stock: (json['stock'] as num?)?.toDouble() ?? 0,
      minimumStock: (json['minimum_stock'] as num?)?.toDouble() ?? 0,
      unit: json['unit']?.toString() ?? '',
    );
  }
}

class BorrowedEquipmentPreview {
  final int id;
  final String name;
  final String code;
  final String projectName;
  final String borrowedAt;

  const BorrowedEquipmentPreview({
    required this.id,
    required this.name,
    required this.code,
    required this.projectName,
    required this.borrowedAt,
  });

  factory BorrowedEquipmentPreview.fromJson(Map<String, dynamic> json) {
    return BorrowedEquipmentPreview(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? '-',
      code: json['code']?.toString() ?? '',
      projectName: json['project_name']?.toString() ?? '-',
      borrowedAt: json['borrowed_at']?.toString() ?? '-',
    );
  }
}

/// Ringkasan survei lapangan untuk Pengawas / Konsultan.
class DashboardFieldSurveyData {
  final int total;
  final int attention;
  final int pending;
  final List<FieldSurveyOverviewItem> items;

  const DashboardFieldSurveyData({
    this.total = 0,
    this.attention = 0,
    this.pending = 0,
    this.items = const [],
  });

  factory DashboardFieldSurveyData.fromJson(Map<String, dynamic> json) {
    return DashboardFieldSurveyData(
      total: (json['total'] as num?)?.toInt() ?? 0,
      attention: (json['attention'] as num?)?.toInt() ?? 0,
      pending: (json['pending'] as num?)?.toInt() ?? 0,
      items: (json['items'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => FieldSurveyOverviewItem.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}

class FieldSurveyOverviewItem {
  final int id;
  final String projectName;
  final String status;
  final String soilType;
  final String updatedAt;

  const FieldSurveyOverviewItem({
    required this.id,
    required this.projectName,
    required this.status,
    required this.soilType,
    required this.updatedAt,
  });

  factory FieldSurveyOverviewItem.fromJson(Map<String, dynamic> json) {
    return FieldSurveyOverviewItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      projectName: json['project_name']?.toString() ?? '-',
      status: json['status']?.toString() ?? 'pending',
      soilType: json['soil_type']?.toString() ?? '-',
      updatedAt: json['updated_at']?.toString() ?? '-',
    );
  }
}

/// Ringkasan klien & dokumen untuk peran Marketing / Administrasi.
class DashboardWorkspaceData {
  final List<WorkspaceClientPreview> recentClients;
  final List<WorkspaceDocumentPreview> recentDocuments;

  const DashboardWorkspaceData({
    this.recentClients = const [],
    this.recentDocuments = const [],
  });

  factory DashboardWorkspaceData.fromJson(Map<String, dynamic> json) {
    return DashboardWorkspaceData(
      recentClients: (json['recent_clients'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => WorkspaceClientPreview.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      recentDocuments: (json['recent_documents'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => WorkspaceDocumentPreview.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}

class WorkspaceClientPreview {
  final int id;
  final String name;
  final String company;
  final String status;

  const WorkspaceClientPreview({
    required this.id,
    required this.name,
    required this.company,
    required this.status,
  });

  factory WorkspaceClientPreview.fromJson(Map<String, dynamic> json) {
    return WorkspaceClientPreview(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? '-',
      company: json['company']?.toString() ?? '-',
      status: json['status']?.toString() ?? 'aktif',
    );
  }
}

class WorkspaceDocumentPreview {
  final int id;
  final String name;
  final String category;
  final String projectName;
  final String createdAt;

  const WorkspaceDocumentPreview({
    required this.id,
    required this.name,
    required this.category,
    required this.projectName,
    required this.createdAt,
  });

  factory WorkspaceDocumentPreview.fromJson(Map<String, dynamic> json) {
    return WorkspaceDocumentPreview(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? '-',
      category: json['category']?.toString() ?? '',
      projectName: json['project_name']?.toString() ?? '-',
      createdAt: json['created_at']?.toString() ?? '-',
    );
  }
}
