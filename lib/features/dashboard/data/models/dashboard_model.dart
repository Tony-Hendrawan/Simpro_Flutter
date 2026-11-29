import 'package:flutter/material.dart';

import '../../../../core/ui/app_formatters.dart';
import '../../domain/entities/dashboard_summary.dart';

class DashboardModel extends DashboardSummary {
  const DashboardModel({
    required super.activeProjects,
    required super.finishedProjects,
    super.planningProjects,
    required super.totalProjects,
    super.pendingSurveysCount,
    super.pendingMaterialRequestsCount,
    super.availableEquipmentsCount,
    super.borrowedEquipmentsCount,
    super.unreadNotificationsCount,
    super.totalBudgetValue,
    super.totalSpentValue,
    super.totalRemainingBudgetValue,
    super.materialDeliveredValue,
    required super.totalRab,
    required super.realisasiBiaya,
    required super.sisaAnggaran,
    required super.realisasiPercent,
    required super.budgetStatus,
    super.capabilities,
    super.widgets,
    super.headerSubtitle,
    super.operationalStats,
    super.logisticsOverview,
    super.fieldSurveys,
    super.workspaceOverview,
    required super.projectProgress,
    required super.expenseCategories,
    super.pendingSurveys,
    super.recentActivities,
    super.isFromCache,
    super.fetchedAt,
    super.cacheReason,
  });

  /// Menyederhanakan label kategori pengeluaran agar ramah dibaca pengguna mobile
  /// tanpa istilah teknis seperti `termin`, `pos`, atau `lainnya`.
  static String friendlyCategoryLabel(String? raw) {
    final trimmed = (raw ?? '').trim();
    if (trimmed.isEmpty || trimmed.toLowerCase() == 'lainnya') {
      return 'Biaya Umum';
    }
    const exactMap = {
      'biaya operasional & termin': 'Biaya Operasional',
      'keperluan lainnya': 'Biaya Tambahan',
      'belanja material (logistik manual)': 'Belanja Material (Gudang)',
      'reimburse': 'Penggantian Biaya',
      'kasbon karyawan': 'Pinjaman Karyawan',
    };
    final mapped = exactMap[trimmed.toLowerCase()];
    if (mapped != null) return mapped;

    var cleaned = trimmed
        .replaceAll(RegExp(r'\s*&\s*termin\b', caseSensitive: false), '')
        .replaceAll(RegExp(r'\btermin\b', caseSensitive: false), 'Tahap')
        .replaceAll(RegExp(r'\bpos\b', caseSensitive: false), 'Kategori')
        .replaceAll(RegExp(r'\blainnya\b', caseSensitive: false), 'Tambahan')
        .replaceAll(RegExp(r'\s{2,}'), ' ')
        .trim();
    return cleaned.isEmpty ? 'Biaya Umum' : cleaned;
  }

  static const List<Color> _categoryPalette = [
    Color(0xFF1D4ED8),
    Color(0xFF059669),
    Color(0xFFD97706),
    Color(0xFF0284C7),
    Color(0xFF7C3AED),
    Color(0xFFE11D48),
  ];

  factory DashboardModel.fromApiMap(
    Map<String, dynamic> data, {
    bool isFromCache = false,
    DateTime? fetchedAt,
    String? cacheReason,
  }) {
    final stats = data['stats'] is Map
        ? Map<String, dynamic>.from(data['stats'] as Map)
        : const <String, dynamic>{};

    final capsRaw = data['capabilities'] is Map
        ? Map<String, dynamic>.from(data['capabilities'] as Map)
        : const <String, dynamic>{};
    final capabilities = capsRaw.map((k, v) => MapEntry(k, v == true));

    final widgetsRaw = data['widgets'] is Map
        ? Map<String, dynamic>.from(data['widgets'] as Map)
        : const <String, dynamic>{};
    final widgets = widgetsRaw.map((k, v) => MapEntry(k, v == true));

    final activeProjects = (stats['active_projects'] as num?)?.toInt() ?? 0;
    final finishedProjects = (stats['finished_projects'] as num?)?.toInt() ?? 0;
    final planningProjects = (stats['planning_projects'] as num?)?.toInt() ?? 0;

    final totalBudgetVal = (stats['total_budget'] as num?)?.toDouble();
    final totalSpentVal = (stats['total_spent'] as num?)?.toDouble();
    final remainingVal = (stats['total_remaining_budget'] as num?)?.toDouble();
    final materialDeliveredVal =
        (stats['material_delivered_value'] as num?)?.toDouble();

    final percent = (totalBudgetVal != null && totalBudgetVal > 0 && totalSpentVal != null)
        ? (totalSpentVal / totalBudgetVal) * 100.0
        : 0.0;

    final budgetStatus = percent > 90
        ? 'Kritis'
        : (percent > 70 ? 'Perhatian' : 'Aman');

    final rawProjects = data['recent_projects'] as List? ?? const [];
    final projectProgress = rawProjects.whereType<Map>().map((raw) {
      final p = Map<String, dynamic>.from(raw);
      final budget = (p['budget'] as num?)?.toDouble();
      final spent = (p['spent'] as num?)?.toDouble();
      final pct = (p['budget_percentage'] as num?)?.toDouble() ??
          ((budget != null && budget > 0 && spent != null)
              ? (spent / budget) * 100.0
              : 0.0);
      return ProjectProgressItem(
        id: (p['id'] as num?)?.toInt() ?? 0,
        projectCode: p['project_code']?.toString() ?? '',
        projectName: p['name']?.toString() ?? '-',
        location: p['location']?.toString() ?? '',
        status: p['status']?.toString() ?? 'aktif',
        progressFisik: (p['progress'] as num?)?.toDouble() ?? 0.0,
        rab: budget != null ? AppFormatters.rupiahCompact(budget) : '-',
        realisasi: spent != null ? AppFormatters.rupiahCompact(spent) : '-',
        realisasiPercent: pct,
      );
    }).toList();

    final rawCategories = data['categories_data'] as List? ?? const [];
    final mergedTotals = <String, double>{};
    for (final raw in rawCategories) {
      if (raw is! Map) continue;
      final item = Map<String, dynamic>.from(raw);
      final label = friendlyCategoryLabel(item['category']?.toString());
      final total = (item['total'] as num?)?.toDouble() ?? 0.0;
      mergedTotals[label] = (mergedTotals[label] ?? 0.0) + total;
    }
    final expenseCategories = <ExpenseCategoryItem>[];
    var colorIdx = 0;
    mergedTotals.forEach((label, total) {
      expenseCategories.add(
        ExpenseCategoryItem(
          category: label,
          amount: total,
          amountFormatted: AppFormatters.rupiah(total),
          color: _categoryPalette[colorIdx % _categoryPalette.length],
        ),
      );
      colorIdx++;
    });

    final rawSurveys = data['pending_surveys'] as List? ?? const [];
    final pendingSurveys = rawSurveys.whereType<Map>().map((raw) {
      final s = Map<String, dynamic>.from(raw);
      final project = s['project'] is Map
          ? Map<String, dynamic>.from(s['project'] as Map)
          : null;
      final surveyor = s['surveyor'] is Map
          ? Map<String, dynamic>.from(s['surveyor'] as Map)
          : null;
      return DashboardSurveyPreview(
        id: (s['id'] as num?)?.toInt() ?? 0,
        projectName: project?['name']?.toString() ?? 'Proyek #${s['project_id'] ?? ''}',
        surveyorName: surveyor?['name']?.toString() ?? 'Tim Survei',
        status: s['status']?.toString() ?? 'pending',
        soilType: s['soil_type']?.toString() ?? '-',
      );
    }).toList();

    final rawActivities = data['recent_activities'] as List? ?? const [];
    final recentActivities = rawActivities
        .whereType<Map>()
        .map((e) => DashboardActivityItem.fromJson(Map<String, dynamic>.from(e)))
        .toList();

    final opStatsRaw = data['operational_stats'] is Map
        ? Map<String, dynamic>.from(data['operational_stats'] as Map)
        : const <String, dynamic>{};
    final logisticsRaw = data['logistics_overview'] is Map
        ? Map<String, dynamic>.from(data['logistics_overview'] as Map)
        : null;
    final fieldSurveysRaw = data['field_surveys'] is Map
        ? Map<String, dynamic>.from(data['field_surveys'] as Map)
        : null;
    final workspaceRaw = data['workspace_overview'] is Map
        ? Map<String, dynamic>.from(data['workspace_overview'] as Map)
        : null;

    return DashboardModel(
      activeProjects: activeProjects,
      finishedProjects: finishedProjects,
      planningProjects: planningProjects,
      totalProjects: activeProjects + finishedProjects + planningProjects,
      pendingSurveysCount: (stats['pending_surveys_count'] as num?)?.toInt() ?? 0,
      pendingMaterialRequestsCount:
          (stats['pending_material_requests_count'] as num?)?.toInt() ?? 0,
      availableEquipmentsCount:
          (stats['available_equipments_count'] as num?)?.toInt() ?? 0,
      borrowedEquipmentsCount:
          (stats['borrowed_equipments_count'] as num?)?.toInt() ?? 0,
      unreadNotificationsCount:
          (stats['unread_notifications_count'] as num?)?.toInt() ?? 0,
      totalBudgetValue: totalBudgetVal,
      totalSpentValue: totalSpentVal,
      totalRemainingBudgetValue: remainingVal,
      materialDeliveredValue: materialDeliveredVal,
      totalRab: totalBudgetVal != null ? AppFormatters.rupiah(totalBudgetVal) : '-',
      realisasiBiaya:
          totalSpentVal != null ? AppFormatters.rupiah(totalSpentVal) : '-',
      sisaAnggaran:
          remainingVal != null ? AppFormatters.rupiah(remainingVal) : '-',
      realisasiPercent: percent,
      budgetStatus: budgetStatus,
      capabilities: capabilities,
      widgets: widgets,
      headerSubtitle: data['header_subtitle']?.toString(),
      operationalStats: DashboardOperationalStats.fromJson(opStatsRaw),
      logisticsOverview: logisticsRaw != null
          ? DashboardLogisticsData.fromJson(logisticsRaw)
          : null,
      fieldSurveys: fieldSurveysRaw != null
          ? DashboardFieldSurveyData.fromJson(fieldSurveysRaw)
          : null,
      workspaceOverview: workspaceRaw != null
          ? DashboardWorkspaceData.fromJson(workspaceRaw)
          : null,
      projectProgress: projectProgress,
      expenseCategories: expenseCategories,
      pendingSurveys: pendingSurveys,
      recentActivities: recentActivities,
      isFromCache: isFromCache,
      fetchedAt: fetchedAt,
      cacheReason: cacheReason,
    );
  }
}
