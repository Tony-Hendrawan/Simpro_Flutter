import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../../core/access_control.dart';
import '../../../../core/di/app_services.dart';
import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/app_formatters.dart';
import '../../../../core/ui/app_motion.dart';
import '../../../authentication/domain/entities/authentication.dart';
import '../../../clients/presentation/pages/clients_page.dart';
import '../../../documents/presentation/pages/documents_page.dart';
import '../../../equipments/presentation/pages/equipments_page.dart';
import '../../../finance/presentation/pages/finance_page.dart';
import '../../../material_requests/presentation/pages/material_requests_page.dart';
import '../../../materials/presentation/pages/materials_page.dart';
import '../../../progress/presentation/pages/progress_report_page.dart';
import '../../../projects/presentation/pages/projects_page.dart';
import '../../../reports/presentation/pages/reports_export_page.dart';
import '../../../surveys/presentation/pages/survey_approvals_page.dart';
import '../../../surveys/presentation/pages/survey_submission_page.dart';
import '../../../surveys/presentation/pages/surveys_page.dart';
import '../../domain/entities/dashboard_summary.dart';
import 'dashboard_widgets.dart';

/// Pembungkus animasi sentuh premium (scale 0.96 + spring release).
class _SmoothPressTile extends StatelessWidget {
  final Widget child;
  final VoidCallback onTap;
  final BorderRadius borderRadius;

  const _SmoothPressTile({
    required this.child,
    required this.onTap,
    this.borderRadius = const BorderRadius.all(Radius.circular(14)),
  });

  @override
  Widget build(BuildContext context) {
    return SpringPressButton(
      borderRadius: borderRadius,
      onTap: onTap,
      child: child,
    );
  }
}

/// Efek animasi masuk bertahap (fade + slide naik 10px, jeda 50ms per item).
class _SmoothReveal extends StatelessWidget {
  final int index;
  final Widget child;
  final Object? triggerKey;

  const _SmoothReveal({
    super.key,
    required this.index,
    required this.child,
    this.triggerKey,
  });

  @override
  Widget build(BuildContext context) {
    return StaggeredEntrance(
      index: index,
      triggerKey: triggerKey,
      child: child,
    );
  }
}

/// Banner ringkas ketika Dashboard menampilkan data API sebelumnya yang tersimpan di cache.
class DashboardApiCacheBanner extends StatelessWidget {
  final DashboardSummary summary;
  final VoidCallback onRetry;

  const DashboardApiCacheBanner({
    super.key,
    required this.summary,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      child: !summary.isFromCache
          ? const SizedBox.shrink()
          : Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: AppColors.warningSoft,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: InkWell(
                onTap: onRetry,
                borderRadius: BorderRadius.circular(10),
                child: Row(
                  children: [
                    const Icon(
                      Icons.history_toggle_off_rounded,
                      size: 18,
                      color: Color(0xFF92400E),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Menampilkan data terakhir tersimpan',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF92400E),
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            'Koneksi ke server belum tersedia · diperbarui ${AppFormatters.dateTimeShort(summary.fetchedAt)} · ketuk untuk mencoba lagi',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: const Color(
                                0xFF92400E,
                              ).withValues(alpha: 0.9),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

/// Carousel kartu ringkasan 16:9 yang dapat digeser (swipe) berisi informasi
/// eksekutif/peran, progres proyek, tugas perlu tindakan, serta stok & alat.
class DashboardHeroCard16x9 extends StatefulWidget {
  final DashboardSummary summary;

  const DashboardHeroCard16x9({super.key, required this.summary});

  @override
  State<DashboardHeroCard16x9> createState() => _DashboardHeroCard16x9State();
}

class _DashboardHeroCard16x9State extends State<DashboardHeroCard16x9> {
  late final PageController _pageController;
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cards = _resolveAllCards(widget.summary);
    final safePage = _currentPage.clamp(0, cards.length - 1);

    return _SmoothReveal(
      index: 0,
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: Stack(
          children: [
            PageView.builder(
              key: const Key('dashboard_hero_pageview'),
              controller: _pageController,
              physics: const BouncingScrollPhysics(),
              itemCount: cards.length,
              onPageChanged: (index) {
                if (_currentPage != index) {
                  setState(() => _currentPage = index);
                }
              },
              itemBuilder: (context, index) => _HeroSlideCard(
                config: cards[index],
                hasIndicators: cards.length > 1,
              ),
            ),
            if (cards.length > 1)
              Positioned(
                left: 0,
                right: 0,
                bottom: 5,
                child: IgnorePointer(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(cards.length, (i) {
                      final active = i == safePage;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: active ? 18 : 6,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(
                            alpha: active ? 0.95 : 0.38,
                          ),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      );
                    }),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  List<_HeroCardConfig> _resolveAllCards(DashboardSummary summary) {
    final cards = <_HeroCardConfig>[_resolvePrimaryCard(summary)];
    final op = summary.operationalStats;

    // Kartu dinamis 2: Progres Proyek (hanya untuk user yang punya izin lihat proyek atau data progres tersedia)
    final canProjects =
        summary.cap('can_view_projects') || summary.projectProgress.isNotEmpty;
    if (canProjects) {
      final projects = summary.projectProgress;
      double avgProgress = 0;
      String topName = '';
      String topPct = '';
      if (projects.isNotEmpty) {
        avgProgress =
            projects.fold<double>(0, (sum, p) => sum + p.progressFisik) /
            projects.length;
        final sorted = [...projects]
          ..sort((a, b) => b.progressFisik.compareTo(a.progressFisik));
        topName = sorted.first.projectName;
        topPct = '${sorted.first.progressFisik.toStringAsFixed(0)}%';
      }
      cards.add(
        _HeroCardConfig(
          backgroundColor: const Color(0xFF1E40AF),
          badgeIcon: Icons.trending_up_rounded,
          badgeLabel: 'PROGRES PROYEK',
          headline: projects.isEmpty
              ? '${summary.activeProjects} Proyek Berjalan'
              : 'Rata-rata ${avgProgress.toStringAsFixed(1)}% Selesai',
          subtitle: projects.isEmpty
              ? '${summary.finishedProjects} sudah selesai · ${summary.planningProjects} direncanakan'
              : 'Paling cepat: $topName ($topPct)',
          progressFraction: projects.isEmpty ? null : (avgProgress / 100.0),
          routeName: ProjectsPage.routeName,
          metrics: [
            (label: 'Berjalan', value: '${summary.activeProjects}'),
            (label: 'Selesai', value: '${summary.finishedProjects}'),
            (label: 'Semua Proyek', value: '${summary.totalProjects}'),
          ],
        ),
      );
    }

    // Kartu dinamis 3: Pengeluaran Terbesar (hanya muncul jika user punya izin keuangan & ada data kategori biaya dari API)
    final canFinance =
        summary.cap('can_view_finance') && summary.expenseCategories.isNotEmpty;
    if (canFinance) {
      final sortedExpenses = [...summary.expenseCategories]
        ..sort((a, b) => b.amount.compareTo(a.amount));
      final topExpense = sortedExpenses.first;
      final totalExpense = sortedExpenses.fold<double>(
        0,
        (sum, e) => sum + e.amount,
      );
      final topShare = totalExpense > 0
          ? ((topExpense.amount / totalExpense) * 100)
          : 0.0;
      cards.add(
        _HeroCardConfig(
          backgroundColor: const Color(0xFF1D4ED8),
          badgeIcon: Icons.account_balance_wallet_outlined,
          badgeLabel: 'PENGELUARAN TERBESAR',
          headline: '${topExpense.category} (${topShare.toStringAsFixed(0)}%)',
          subtitle:
              'Terpakai ${topExpense.amountFormatted} dari ${sortedExpenses.length} jenis biaya',
          progressFraction: (topShare / 100.0).clamp(0.0, 1.0),
          routeName: FinancePage.routeName,
          metrics: [
            (label: 'Biaya Terbesar', value: topExpense.amountFormatted),
            (label: 'Total Keluar', value: AppFormatters.rupiah(totalExpense)),
            (label: 'Jenis Biaya', value: '${sortedExpenses.length}'),
          ],
        ),
      );
    }

    // Kartu dinamis 4: Tugas Menunggu (hanya menghitung item sesuai izin user)
    final canSurveyQueue =
        summary.cap('can_approve_surveys') ||
        summary.cap('can_view_site_surveys');
    final canMaterialQueue =
        summary.cap('can_approve_material_requests') ||
        summary.cap('can_view_material_requests');
    if (canSurveyQueue || canMaterialQueue) {
      final pendingSurveys = canSurveyQueue
          ? (summary.fieldSurveys?.pending ?? summary.pendingSurveysCount)
          : 0;
      final pendingMaterial = canMaterialQueue ? op.mrPending : 0;
      final totalQueue = pendingSurveys + pendingMaterial;
      final subtitleParts = <String>[
        if (canSurveyQueue) '$pendingSurveys survei lokasi',
        if (canMaterialQueue) '$pendingMaterial permintaan barang',
      ];
      cards.add(
        _HeroCardConfig(
          backgroundColor: const Color(0xFF0F4C81),
          badgeIcon: Icons.task_alt_rounded,
          badgeLabel: 'TUGAS MENUNGGU',
          headline: totalQueue > 0
              ? '$totalQueue Hal Perlu Dicek'
              : 'Semua Sudah Beres',
          subtitle: subtitleParts.join(' · '),
          progressFraction: null,
          routeName: pendingSurveys > 0 && canSurveyQueue
              ? SurveyApprovalsPage.routeName
              : MaterialRequestsPage.routeName,
          metrics: [
            if (canSurveyQueue) (label: 'Survei', value: '$pendingSurveys'),
            if (canMaterialQueue) (label: 'Barang', value: '$pendingMaterial'),
            (label: 'Notifikasi', value: '${summary.unreadNotificationsCount}'),
          ],
        ),
      );
    }

    // Kartu dinamis 5: Stok & Peralatan (tidak duplikat bila Slide 1 sudah Ringkasan Logistik)
    final primaryIsLogistics =
        !(summary.cap('can_view_finance') &&
            summary.totalBudgetValue != null) &&
        (summary.showWidget('logistics_overview') ||
            summary.cap('can_view_materials') ||
            summary.cap('can_view_material_requests'));
    final canInventory =
        summary.cap('can_view_materials') || summary.cap('can_view_equipments');
    if (canInventory && !primaryIsLogistics) {
      final lowItems = summary.logisticsOverview?.lowStockItems ?? const [];
      final lowHighlight = lowItems.isNotEmpty
          ? '${lowItems.first.name} hampir habis'
          : '${summary.availableEquipmentsCount} alat siap dipakai';
      cards.add(
        _HeroCardConfig(
          backgroundColor: const Color(0xFF173B66),
          badgeIcon: Icons.warehouse_outlined,
          badgeLabel: 'STOK & PERALATAN',
          headline: '${op.warehouseTotal} Barang di Gudang',
          subtitle: lowHighlight,
          progressFraction: null,
          routeName: MaterialsPage.routeName,
          metrics: [
            (label: 'Hampir Habis', value: '${op.warehouseLowStock}'),
            (label: 'Alat Siap', value: '${summary.availableEquipmentsCount}'),
            (label: 'Dipakai', value: '${summary.borrowedEquipmentsCount}'),
          ],
        ),
      );
    }

    return cards;
  }

  _HeroCardConfig _resolvePrimaryCard(DashboardSummary summary) {
    final canFinance =
        summary.cap('can_view_finance') && summary.totalBudgetValue != null;
    if (canFinance) {
      final totalRabFormatted = summary.totalBudgetValue != null
          ? AppFormatters.rupiah(summary.totalBudgetValue)
          : summary.totalRab;
      final terbilangText = summary.totalBudgetValue != null
          ? AppFormatters.rupiahTerbilang(summary.totalBudgetValue)
          : null;
      final spentFormatted = summary.totalSpentValue != null
          ? AppFormatters.rupiah(summary.totalSpentValue)
          : summary.realisasiBiaya;
      final remainingVal =
          summary.totalRemainingBudgetValue ??
          ((summary.totalBudgetValue != null && summary.totalSpentValue != null)
              ? (summary.totalBudgetValue! - summary.totalSpentValue!)
              : null);
      final remainingFormatted = remainingVal != null
          ? AppFormatters.rupiah(remainingVal)
          : summary.sisaAnggaran;

      return _HeroCardConfig(
        backgroundColor: const Color(0xFF1E3A8A),
        badgeIcon: Icons.analytics_outlined,
        badgeLabel: 'RINGKASAN EKSEKUTIF',
        headline: 'Total RAB $totalRabFormatted',
        terbilang: terbilangText,
        subtitle:
            'Terpakai $spentFormatted (${summary.realisasiPercent.toStringAsFixed(1)}%)',
        progressFraction: summary.realisasiPercent / 100.0,
        routeName: FinancePage.routeName,
        metrics: [
          (label: 'Proyek Aktif', value: '${summary.activeProjects}'),
          (label: 'Selesai', value: '${summary.finishedProjects}'),
          (label: 'Sisa Anggaran', value: remainingFormatted),
        ],
      );
    }

    final isLogistics =
        summary.showWidget('logistics_overview') ||
        summary.cap('can_view_materials') ||
        summary.cap('can_view_material_requests');
    if (isLogistics) {
      final op = summary.operationalStats;
      return _HeroCardConfig(
        backgroundColor: const Color(0xFF1E3A8A),
        badgeIcon: Icons.inventory_2_outlined,
        badgeLabel: 'INFO GUDANG & MATERIAL',
        headline: '${op.mrPending} Permintaan Menunggu',
        subtitle:
            '${op.warehouseTotal} barang di gudang · ${op.warehouseLowStock} hampir habis',
        progressFraction: null,
        routeName: summary.cap('can_view_material_requests')
            ? MaterialRequestsPage.routeName
            : (summary.cap('can_view_materials')
                ? MaterialsPage.routeName
                : (summary.cap('can_view_equipments')
                    ? EquipmentsPage.routeName
                    : ProjectsPage.routeName)),
        metrics: [
          (label: 'Proyek Aktif', value: '${summary.activeProjects}'),
          (label: 'Selesai', value: '${summary.finishedProjects}'),
          (
            label: 'Alat Siap',
            value:
                '${op.equipAvailable}/${op.equipAvailable + op.equipBorrowed}',
          ),
        ],
      );
    }

    final isSurvey =
        summary.showWidget('field_surveys') ||
        summary.cap('can_approve_surveys');
    if (isSurvey) {
      final fs = summary.fieldSurveys;
      final pending = fs?.pending ?? summary.pendingSurveysCount;
      final attention = fs?.attention ?? 0;
      return _HeroCardConfig(
        backgroundColor: const Color(0xFF1E3A8A),
        badgeIcon: Icons.pin_drop_outlined,
        badgeLabel: 'INFO SURVEI LAPANGAN',
        headline: '$pending Survei Menunggu',
        subtitle:
            '${summary.activeProjects} proyek berjalan · $attention perlu ditindak',
        progressFraction: null,
        routeName: SurveyApprovalsPage.routeName,
        metrics: [
          (label: 'Proyek Aktif', value: '${summary.activeProjects}'),
          (label: 'Selesai', value: '${summary.finishedProjects}'),
          (label: 'Total Survei', value: '${fs?.total ?? pending}'),
        ],
      );
    }

    final op = summary.operationalStats;
    return _HeroCardConfig(
      backgroundColor: const Color(0xFF1E3A8A),
      badgeIcon: Icons.business_center_outlined,
      badgeLabel: 'RINGKASAN KERJA',
      headline: '${summary.activeProjects} Proyek Aktif',
      subtitle:
          summary.headerSubtitle ??
          '${op.clientsTotal} klien terdaftar · ${op.documentsTotal} dokumen proyek',
      progressFraction: null,
      routeName: ProjectsPage.routeName,
      metrics: [
        (label: 'Selesai', value: '${summary.finishedProjects}'),
        (label: 'Klien', value: '${op.clientsTotal}'),
        (label: 'Dokumen', value: '${op.documentsTotal}'),
      ],
    );
  }
}

class _HeroSlideCard extends StatelessWidget {
  final _HeroCardConfig config;
  final bool hasIndicators;

  const _HeroSlideCard({required this.config, required this.hasIndicators});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: config.backgroundColor,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: config.routeName == null
            ? null
            : () => Navigator.pushNamed(context, config.routeName!),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: config.backgroundColor,
            boxShadow: const [
              BoxShadow(
                color: Color(0x221E3A8A),
                blurRadius: 16,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final cardColumn = Padding(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    13,
                    16,
                    hasIndicators ? 18 : 14,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              config.badgeIcon,
                              size: 12,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              config.badgeLabel,
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          config.headline,
                          maxLines: 1,
                          style: AppTextStyles.kpiNumber.copyWith(
                            color: Colors.white,
                            fontSize: 23,
                          ),
                        ),
                      ),
                      if (config.terbilang != null &&
                          config.terbilang!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          config.terbilang!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w500,
                            color: Colors.white.withValues(alpha: 0.8),
                            height: 1.25,
                          ),
                        ),
                      ],
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          config.subtitle,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: Colors.white.withValues(alpha: 0.9),
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      if (config.progressFraction != null) ...[
                        const SizedBox(height: 7),
                        TweenAnimationBuilder<double>(
                          tween: Tween(
                            begin: 0,
                            end: config.progressFraction!.clamp(0.0, 1.0),
                          ),
                          duration: const Duration(milliseconds: 550),
                          curve: Curves.easeOutCubic,
                          builder: (context, animatedPct, _) => ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              minHeight: 5,
                              value: animatedPct,
                              backgroundColor: Colors.white.withValues(
                                alpha: 0.2,
                              ),
                              color: const Color(0xFF38BDF8),
                            ),
                          ),
                        ),
                      ],
                      const Spacer(),
                      Row(
                        children: [
                          for (var i = 0; i < config.metrics.length; i++) ...[
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      config.metrics[i].label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w500,
                                        color: Colors.white.withValues(
                                          alpha: 0.8,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: Text(
                                        config.metrics[i].value,
                                        maxLines: 1,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.white,
                                          fontFeatures: [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (i < config.metrics.length - 1)
                              const SizedBox(width: 8),
                          ],
                        ],
                      ),
                    ],
                  ),
                );
                if (constraints.maxHeight >= 186 &&
                    constraints.maxWidth >= 290) {
                  return cardColumn;
                }
                return FittedBox(
                  fit: BoxFit.contain,
                  alignment: Alignment.center,
                  child: SizedBox(
                    width: math.max(constraints.maxWidth, 316.0),
                    height: math.max(constraints.maxHeight, 192.0),
                    child: cardColumn,
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _HeroCardConfig {
  final Color backgroundColor;
  final IconData badgeIcon;
  final String badgeLabel;
  final String headline;
  final String? terbilang;
  final String subtitle;
  final double? progressFraction;
  final String? routeName;
  final List<({String label, String value})> metrics;

  const _HeroCardConfig({
    this.backgroundColor = const Color(0xFF1E3A8A),
    required this.badgeIcon,
    required this.badgeLabel,
    required this.headline,
    this.terbilang,
    required this.subtitle,
    required this.progressFraction,
    this.routeName,
    required this.metrics,
  });
}

/// Daftar datar halaman layanan terizin pengguna sesuai RBAC.
List<AppModuleDestination> collectAccessiblePages(Authentication? user) {
  return [
    for (final section in appModuleCatalog)
      for (final item in section.items)
        if (item.isAccessibleBy(user)) item,
  ];
}

/// Kartu putih mengambang di perbatasan banner & konten (ala GoPay Bar pada Gojek):
/// Kiri menampilkan info utama peran (Total RAB / Permintaan / Proyek),
/// kanan menampilkan 3 tombol aksi cepat dinamis sesuai hak akses user.
class DashboardFloatingSummaryBar extends StatelessWidget {
  final Authentication? user;
  final DashboardSummary? summary;
  final bool loading;
  final String? errorMessage;
  final VoidCallback onRetry;

  const DashboardFloatingSummaryBar({
    super.key,
    required this.user,
    required this.summary,
    this.loading = false,
    this.errorMessage,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final s = summary;
    final left = _resolveLeftSummary(s);
    final actions = _resolveQuickActions(user);

    return Container(
      key: const Key('dashboard_floating_summary_bar'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border, width: 1),
        boxShadow: const [
          BoxShadow(
            color: Color(0x140F172A),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: errorMessage != null && s == null
          ? Row(
              children: [
                const Icon(
                  Icons.cloud_off_rounded,
                  size: 20,
                  color: AppColors.danger,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    errorMessage!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink,
                    ),
                  ),
                ),
                TextButton(onPressed: onRetry, child: const Text('Coba Lagi')),
              ],
            )
          : Row(
              children: [
                Expanded(
                  flex: 5,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: left.routeName == null
                        ? null
                        : () => Navigator.pushNamed(context, left.routeName!),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: AppColors.primarySoft,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            left.icon,
                            size: 20,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: loading && s == null
                              ? Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      height: 12,
                                      width: 90,
                                      decoration: BoxDecoration(
                                        color: AppColors.tileNeutral,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    Container(
                                      height: 10,
                                      width: 65,
                                      decoration: BoxDecoration(
                                        color: AppColors.tileNeutral,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                  ],
                                )
                              : Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      left.eyebrow,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.muted,
                                      ),
                                    ),
                                    const SizedBox(height: 1),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: Text(
                                        left.headline,
                                        maxLines: 1,
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.ink,
                                          fontFeatures: [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ),
                                    if (left.sub != null) ...[
                                      const SizedBox(height: 1),
                                      Text(
                                        left.sub!,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w500,
                                          color: AppColors.muted,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
                Container(
                  width: 1,
                  height: 36,
                  margin: const EdgeInsets.symmetric(horizontal: 10),
                  color: AppColors.border,
                ),
                Expanded(
                  flex: 6,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      for (final act in actions)
                        Expanded(
                          child: _SmoothPressTile(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () =>
                                Navigator.pushNamed(context, act.route),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color: AppColors.primarySoft,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Icon(
                                      act.icon,
                                      size: 18,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    act.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.ink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  ({
    IconData icon,
    String eyebrow,
    String headline,
    String? sub,
    String? routeName,
  })
  _resolveLeftSummary(DashboardSummary? s) {
    if (s == null) {
      return (
        icon: Icons.analytics_outlined,
        eyebrow: 'Ringkasan',
        headline: 'Memuat...',
        sub: null,
        routeName: null,
      );
    }
    final canFinance = s.cap('can_view_finance') && s.totalBudgetValue != null;
    if (canFinance) {
      final remaining =
          s.totalRemainingBudgetValue ??
          ((s.totalBudgetValue != null && s.totalSpentValue != null)
              ? (s.totalBudgetValue! - s.totalSpentValue!)
              : null);
      return (
        icon: Icons.account_balance_wallet_rounded,
        eyebrow: 'Total RAB',
        headline: AppFormatters.rupiah(s.totalBudgetValue),
        sub: remaining != null
            ? 'Sisa ${AppFormatters.rupiahCompact(remaining)}'
            : '${s.activeProjects} proyek aktif',
        routeName: FinancePage.routeName,
      );
    }
    final isLogistics =
        s.showWidget('logistics_overview') ||
        s.cap('can_view_materials') ||
        s.cap('can_view_material_requests');
    if (isLogistics) {
      final op = s.operationalStats;
      final logRoute = s.cap('can_view_material_requests')
          ? MaterialRequestsPage.routeName
          : (s.cap('can_view_materials')
              ? MaterialsPage.routeName
              : (s.cap('can_view_equipments')
                  ? EquipmentsPage.routeName
                  : ProjectsPage.routeName));
      return (
        icon: Icons.inventory_2_rounded,
        eyebrow: 'Gudang & Barang',
        headline: '${op.mrPending} Permintaan',
        sub: '${op.warehouseTotal} stok · ${op.warehouseLowStock} menipis',
        routeName: logRoute,
      );
    }
    final isSurvey =
        s.showWidget('field_surveys') || s.cap('can_approve_surveys');
    if (isSurvey) {
      final pending = s.fieldSurveys?.pending ?? s.pendingSurveysCount;
      final surveyRoute = s.cap('can_approve_surveys')
          ? SurveyApprovalsPage.routeName
          : (AccessControl.canPermission(AppPermissions.siteSurveysView)
              ? SurveysPage.routeName
              : SurveySubmissionPage.routeName);
      return (
        icon: Icons.pin_drop_rounded,
        eyebrow: 'Survei Lokasi',
        headline: '$pending Menunggu',
        sub: '${s.activeProjects} proyek aktif',
        routeName: surveyRoute,
      );
    }
    return (
      icon: Icons.apartment_rounded,
      eyebrow: 'Proyek Aktif',
      headline: '${s.activeProjects} Proyek',
      sub: '${s.finishedProjects} selesai',
      routeName: ProjectsPage.routeName,
    );
  }

  List<({IconData icon, String label, String route})> _resolveQuickActions(
    Authentication? u,
  ) {
    bool canPerm(String perm) =>
        u != null ? u.can(perm) : AccessControl.canPermission(perm);

    final canFinance = canPerm(AppPermissions.financeView);
    final canValidateMaterial =
        (u?.isOwner ?? false) && canPerm(AppPermissions.materialRequestsView);
    final canReports = canPerm(AppPermissions.reportsView);
    if (canFinance) {
      return [
        (
          icon: Icons.payments_outlined,
          label: 'Keuangan',
          route: FinancePage.routeName,
        ),
        (
          icon: Icons.fact_check_outlined,
          label: 'Validasi',
          route: canValidateMaterial
              ? MaterialRequestsPage.approvalsRouteName
              : SurveyApprovalsPage.routeName,
        ),
        (
          icon: Icons.pie_chart_outline_rounded,
          label: 'Laporan',
          route: canReports
              ? ReportsExportPage.routeName
              : ProjectsPage.routeName,
        ),
      ];
    }

    final canMaterials = canPerm(AppPermissions.materialsView);
    if (canMaterials) {
      return [
        (
          icon: Icons.warehouse_outlined,
          label: 'Stok',
          route: MaterialsPage.routeName,
        ),
        (
          icon: Icons.shopping_cart_outlined,
          label: 'Barang',
          route: MaterialRequestsPage.routeName,
        ),
        (
          icon: Icons.construction_outlined,
          label: 'Alat',
          route: EquipmentsPage.routeName,
        ),
      ];
    }

    final canProgress = canPerm(AppPermissions.progressView);
    if (canProgress) {
      return [
        (
          icon: Icons.trending_up_rounded,
          label: 'Progres',
          route: ProgressReportPage.routeName,
        ),
        (
          icon: Icons.pin_drop_outlined,
          label: 'Survei',
          route: SurveysPage.routeName,
        ),
        (
          icon: Icons.apartment_outlined,
          label: 'Proyek',
          route: ProjectsPage.routeName,
        ),
      ];
    }

    return [
      (
        icon: Icons.apartment_outlined,
        label: 'Proyek',
        route: ProjectsPage.routeName,
      ),
      (
        icon: Icons.people_outline_rounded,
        label: 'Klien',
        route: ClientsPage.routeName,
      ),
      (
        icon: Icons.folder_outlined,
        label: 'Dokumen',
        route: DocumentsPage.routeName,
      ),
    ];
  }
}

/// Strip informasi dinamis (pengganti banner hijau PLUS di Gojek) yang muncul
/// ketika ada tugas menunggu persetujuan atau stok gudang menipis.
class DashboardDynamicPromoStrip extends StatelessWidget {
  final DashboardSummary summary;

  const DashboardDynamicPromoStrip({super.key, required this.summary});

  @override
  Widget build(BuildContext context) {
    final op = summary.operationalStats;
    final pendingSurveys =
        summary.cap('can_approve_surveys') ||
            summary.cap('can_view_site_surveys')
        ? (summary.fieldSurveys?.pending ?? summary.pendingSurveysCount)
        : 0;
    final pendingMaterial =
        summary.cap('can_approve_material_requests') ||
            summary.cap('can_view_material_requests')
        ? op.mrPending
        : 0;
    final lowStock = summary.cap('can_view_materials')
        ? op.warehouseLowStock
        : 0;

    final String message;
    final String route;
    final IconData icon;

    if (pendingSurveys > 0 && summary.cap('can_approve_surveys')) {
      message = '$pendingSurveys survei lokasi menunggu persetujuan Anda';
      route = SurveyApprovalsPage.routeName;
      icon = Icons.assignment_turned_in_rounded;
    } else if (pendingMaterial > 0 &&
        (summary.cap('is_owner') ||
            summary.cap('can_approve_material_requests') ||
            summary.cap('can_view_material_requests'))) {
      message = '$pendingMaterial pengajuan material menunggu dicek';
      route =
          summary.cap('is_owner') ||
              summary.cap('can_approve_material_requests')
          ? MaterialRequestsPage.approvalsRouteName
          : MaterialRequestsPage.routeName;
      icon = Icons.inventory_rounded;
    } else if (lowStock > 0 && summary.cap('can_view_materials')) {
      message = '$lowStock barang gudang stoknya hampir habis';
      route = MaterialsPage.routeName;
      icon = Icons.warning_amber_rounded;
    } else {
      return const SizedBox.shrink();
    }

    return _SmoothPressTile(
      borderRadius: BorderRadius.circular(14),
      onTap: () => Navigator.pushNamed(context, route),
      child: Container(
        key: const Key('dashboard_dynamic_info_strip'),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: AppColors.primarySoft,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFBFDBFE)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: AppColors.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.ink,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(999),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Cek',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  SizedBox(width: 3),
                  Icon(
                    Icons.arrow_forward_rounded,
                    size: 13,
                    color: Colors.white,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Seksi "Proyek Sedang Berjalan" geser horizontal (ala "Pilihan kamu biasanya" di Gojek).
class DashboardHorizontalProjectsStrip extends StatelessWidget {
  final List<ProjectProgressItem> projects;

  const DashboardHorizontalProjectsStrip({super.key, required this.projects});

  @override
  Widget build(BuildContext context) {
    if (projects.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppSectionHeader(
          title: 'Proyek Sedang Berjalan',
          actionLabel: 'Lihat semua',
          onAction: () => Navigator.pushNamed(context, ProjectsPage.routeName),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 96,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: projects.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final p = projects[index];
              final pct = p.progressFisik.clamp(0.0, 100.0);
              return _SmoothPressTile(
                borderRadius: BorderRadius.circular(14),
                onTap: () =>
                    Navigator.pushNamed(context, ProjectsPage.routeName),
                child: Container(
                  width: 220,
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x080F172A),
                        blurRadius: 8,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              p.projectName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '${pct.toStringAsFixed(0)}%',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primary,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        p.location.isNotEmpty ? p.location : 'Proyek aktif',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.metadata.copyWith(fontSize: 11),
                      ),
                      const Spacer(),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          minHeight: 6,
                          value: pct / 100.0,
                          backgroundColor: AppColors.tileNeutral,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Grid 4x2 layanan ala Gojek: 7 ikon layanan teratas + slot ke-8 tombol bulat "Lainnya"
/// dengan badge angka kecil di pojok kiri atas untuk item yang butuh perhatian.
class DashboardAccessiblePagesScaffold extends StatelessWidget {
  final Authentication? user;
  final DashboardSummary? summary;

  const DashboardAccessiblePagesScaffold({
    super.key,
    required this.user,
    this.summary,
  });

  int _badgeForRoute(String route) {
    final s = summary;
    if (s == null) return 0;
    final op = s.operationalStats;
    if (route == SurveyApprovalsPage.routeName) {
      return s.fieldSurveys?.pending ?? s.pendingSurveysCount;
    }
    if (route == MaterialRequestsPage.approvalsRouteName ||
        route == MaterialRequestsPage.routeName) {
      return op.mrPending;
    }
    if (route == MaterialsPage.routeName) {
      return op.warehouseLowStock;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final allItems = collectAccessiblePages(user);
    final showLainnya = allItems.length > 7;
    final homeItems = showLainnya ? allItems.take(7).toList() : allItems;
    final textScale = MediaQuery.textScalerOf(
      context,
    ).scale(1.0).clamp(1.0, 1.35);

    if (allItems.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Text(
          'Tidak ada halaman aktif untuk akun ini.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12.5, color: AppColors.muted),
        ),
      );
    }

    return GridView.builder(
      padding: EdgeInsets.zero,
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      itemCount: homeItems.length + (showLainnya ? 1 : 0),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        mainAxisExtent: (88 * textScale).ceilToDouble(),
      ),
      itemBuilder: (context, index) {
        if (showLainnya && index == homeItems.length) {
          return _SmoothReveal(
            index: index,
            child: _SmoothPressTile(
              onTap: () => AllAccessiblePagesScreen.push(
                context,
                user: user,
                summary: summary,
              ),
              child: Padding(
                key: const Key('dashboard_see_all_pages'),
                padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.start,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.border),
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.apps_rounded,
                        color: AppColors.ink,
                        size: 24,
                      ),
                    ),
                    const SizedBox(height: 5),
                    const Text(
                      'Lainnya',
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.2,
                        fontWeight: FontWeight.w500,
                        color: AppColors.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        final item = homeItems[index];
        return _CenteredPageGridItem(
          item: item,
          index: index,
          animateEntrance: true,
          badgeCount: _badgeForRoute(item.route),
        );
      },
    );
  }
}

class _CenteredPageGridItem extends StatelessWidget {
  final AppModuleDestination item;
  final int index;
  final bool animateEntrance;
  final int badgeCount;
  final VoidCallback? onTap;

  const _CenteredPageGridItem({
    required this.item,
    required this.index,
    required this.animateEntrance,
    this.badgeCount = 0,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tile = _SmoothPressTile(
      onTap: onTap ?? () => Navigator.pushNamed(context, item.route),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: item.accentColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  alignment: Alignment.center,
                  child: Icon(item.icon, color: item.accentColor, size: 24),
                ),
                if (badgeCount > 0)
                  Positioned(
                    left: -4,
                    top: -4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F172A),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: Colors.white, width: 1),
                      ),
                      child: Text(
                        badgeCount > 99 ? '99+' : '$badgeCount',
                        style: const TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          height: 1.1,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 5),
            Text(
              item.shortLabel,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11.5,
                height: 1.2,
                fontWeight: FontWeight.w500,
                color: AppColors.ink,
              ),
            ),
          ],
        ),
      ),
    );

    if (!animateEntrance) return tile;
    return _SmoothReveal(index: index, child: tile);
  }
}

/// Sheet Scaffold ~3/4 layar yang meluncur mulus dari bawah ketika pengguna
/// mengetuk tombol `Lainnya`, menampilkan grid kotak 4 x sekian yang konsisten dengan Beranda.
class AllAccessiblePagesScreen extends StatefulWidget {
  final Authentication? user;
  final DashboardSummary? summary;

  const AllAccessiblePagesScreen({super.key, required this.user, this.summary});

  /// Membuka daftar lengkap layanan dengan transisi swap naik smooth ~3/4 layar (Android 9+ & Web)
  /// tanpa menggeser halaman Dashboard di belakangnya (menggunakan [PopupRoute]).
  static Future<void> push(
    BuildContext context, {
    required Authentication? user,
    DashboardSummary? summary,
  }) {
    return Navigator.of(context).push(
      _StaticBackdropSheetRoute<void>(
        builder: (_) => AllAccessiblePagesScreen(user: user, summary: summary),
      ),
    );
  }

  @override
  State<AllAccessiblePagesScreen> createState() =>
      _AllAccessiblePagesScreenState();
}

class _AllAccessiblePagesScreenState extends State<AllAccessiblePagesScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  int _badgeForRoute(String route) {
    final s = widget.summary;
    if (s == null) return 0;
    final op = s.operationalStats;
    if (route == SurveyApprovalsPage.routeName) {
      return s.fieldSurveys?.pending ?? s.pendingSurveysCount;
    }
    if (route == MaterialRequestsPage.approvalsRouteName ||
        route == MaterialRequestsPage.routeName) {
      return op.mrPending;
    }
    if (route == MaterialsPage.routeName) {
      return op.warehouseLowStock;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final allItems = collectAccessiblePages(widget.user);
    final needle = _query.trim().toLowerCase();
    final filtered = needle.isEmpty
        ? allItems
        : allItems.where((item) {
            return item.shortLabel.toLowerCase().contains(needle) ||
                item.label.toLowerCase().contains(needle) ||
                item.subtitle.toLowerCase().contains(needle);
          }).toList();
    final textScale = MediaQuery.textScalerOf(
      context,
    ).scale(1.0).clamp(1.0, 1.35);

    return Align(
      alignment: Alignment.bottomCenter,
      child: FractionallySizedBox(
        heightFactor: 0.75,
        widthFactor: 1.0,
        child: Material(
          color: Colors.white,
          elevation: 16,
          clipBehavior: Clip.antiAlias,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              // Sticky Header
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 12, 10),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Center(
                      child: Container(
                        width: 38,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFCBD5E1),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Semua Halaman & Layanan',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEFF6FF),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: const Color(0xFFBFDBFE)),
                          ),
                          child: Text(
                            '${filtered.length} Layanan',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF1D4ED8),
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        IconButton(
                          key: const Key('all_pages_close_button'),
                          tooltip: 'Tutup',
                          icon: const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 28,
                            color: AppColors.muted,
                          ),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                    if (allItems.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: TextField(
                          key: const Key('all_pages_search_input'),
                          controller: _searchCtrl,
                          onChanged: (v) => setState(() => _query = v),
                          decoration: InputDecoration(
                            hintText: 'Cari halaman atau layanan...',
                            hintStyle: const TextStyle(
                              fontSize: 12.5,
                              color: AppColors.muted,
                            ),
                            prefixIcon: const Icon(
                              Icons.search_rounded,
                              size: 18,
                              color: AppColors.muted,
                            ),
                            suffixIcon: _query.isEmpty
                                ? null
                                : IconButton(
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      size: 18,
                                    ),
                                    onPressed: () {
                                      _searchCtrl.clear();
                                      setState(() => _query = '');
                                    },
                                  ),
                            isDense: true,
                            filled: true,
                            fillColor: const Color(0xFFF8FAFC),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: AppColors.border,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: AppColors.border,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Container(height: 1, color: const Color(0xFFE2E8F0)),
              Expanded(
                child: allItems.isEmpty
                    ? const Center(
                        child: Text(
                          'Tidak ada halaman yang tersedia untuk akun ini.',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.muted,
                          ),
                        ),
                      )
                    : filtered.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.search_off_rounded,
                                size: 36,
                                color: AppColors.muted,
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Halaman tidak ditemukan',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.ink,
                                ),
                              ),
                              const SizedBox(height: 10),
                              OutlinedButton(
                                key: const Key('all_pages_reset_search_button'),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  setState(() => _query = '');
                                },
                                child: const Text('Reset Pencarian'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : LayoutBuilder(
                        builder: (context, constraints) {
                          final cols = constraints.maxWidth >= 600 ? 5 : 4;
                          return GridView.builder(
                            key: const Key('all_pages_grid_view'),
                            physics: const BouncingScrollPhysics(
                              parent: AlwaysScrollableScrollPhysics(),
                            ),
                            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                            itemCount: filtered.length,
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: cols,
                                  crossAxisSpacing: 8,
                                  mainAxisSpacing: 10,
                                  mainAxisExtent: (88 * textScale)
                                      .ceilToDouble(),
                                ),
                            itemBuilder: (context, i) {
                              final item = filtered[i];
                              return _CenteredPageGridItem(
                                item: item,
                                index: i,
                                animateEntrance: true,
                                badgeCount: _badgeForRoute(item.route),
                                onTap: () {
                                  Navigator.of(context).pop();
                                  Navigator.pushNamed(context, item.route);
                                },
                              );
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Mengizinkan swipe horizontal memakai sentuhan, trackpad, maupun drag mouse desktop.
class _SwipeDragScrollBehavior extends MaterialScrollBehavior {
  const _SwipeDragScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
    PointerDeviceKind.invertedStylus,
  };
}

/// Pembungkus kartu putih mandiri untuk tiap komponen Dashboard
/// sehingga jarak antar komponen memperlihatkan latar visual di belakangnya.
class _ComponentCardShell extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const _ComponentCardShell({
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D0F172A),
            blurRadius: 16,
            offset: Offset(0, 5),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: padding == EdgeInsets.zero
          ? child
          : Padding(padding: padding, child: child),
    );
  }
}

/// Bagian monitoring di bawah grid yang selaras fitur web SIMPRO
/// (Proyek Aktif/Selesai, Total RAB, Realisasi Biaya, Status Anggaran, Kategori Pengeluaran, dll)
/// dipisah menjadi kartu-kartu komponen mandiri dengan jarak agar background terlihat.
class DashboardSimpleInsightsSection extends StatelessWidget {
  final DashboardSummary summary;
  final int staggerEpoch;
  final GlobalKey? activitiesTourKey;

  const DashboardSimpleInsightsSection({
    super.key,
    required this.summary,
    this.staggerEpoch = 0,
    this.activitiesTourKey,
  });

  @override
  Widget build(BuildContext context) {
    final blocks = <Widget>[];
    var revealIdx = 1;

    void addCardBlock(
      Widget child, {
      Key? blockKey,
      Key? outerTourKey,
      EdgeInsetsGeometry padding = const EdgeInsets.all(16),
    }) {
      if (blocks.isNotEmpty) {
        blocks.add(const SizedBox(height: 16));
      }
      final revealed = _SmoothReveal(
        key: blockKey,
        index: revealIdx++,
        triggerKey: staggerEpoch,
        child: _ComponentCardShell(padding: padding, child: child),
      );
      blocks.add(
        outerTourKey != null
            ? KeyedSubtree(key: outerTourKey, child: revealed)
            : revealed,
      );
    }

    if (summary.showWidget('kpi_cards') &&
        _SimpleKpiMonitoringBlock.itemsFor(summary).isNotEmpty) {
      addCardBlock(
        _SimpleKpiMonitoringBlock(
          summary: summary,
          staggerEpoch: staggerEpoch,
        ),
      );
    }

    if (summary.showWidget('budget_status') &&
        summary.cap('can_view_finance') &&
        summary.totalBudgetValue != null) {
      addCardBlock(
        _SimpleBudgetBlock(summary: summary),
        padding: EdgeInsets.zero,
      );
    }

    if (summary.showWidget('projects_progress') &&
        summary.cap('can_view_projects')) {
      addCardBlock(
        _SimpleProjectsBlock(
          items: summary.projectProgress,
          showFinance: summary.cap('can_view_finance'),
        ),
        padding: const EdgeInsets.symmetric(vertical: 16),
      );
    }

    if (summary.showWidget('expenses_category') &&
        summary.cap('can_view_finance') &&
        summary.expenseCategories.isNotEmpty) {
      addCardBlock(
        _SimpleExpensesCategoryBlock(categories: summary.expenseCategories),
      );
    }

    if (summary.showWidget('survey_approvals') &&
        summary.cap('can_approve_surveys') &&
        summary.pendingSurveys.isNotEmpty) {
      addCardBlock(_SimpleSurveyApprovalsBlock(summary: summary));
    }

    if (summary.showWidget('logistics_overview') &&
        summary.logisticsOverview != null) {
      addCardBlock(_SimpleLogisticsBlock(data: summary.logisticsOverview!));
    }

    if (summary.showWidget('field_surveys') && summary.fieldSurveys != null) {
      addCardBlock(_SimpleSurveysBlock(data: summary.fieldSurveys!));
    }

    if (summary.showWidget('workspace_overview') &&
        summary.workspaceOverview != null &&
        (summary.workspaceOverview!.recentClients.isNotEmpty ||
            summary.workspaceOverview!.recentDocuments.isNotEmpty)) {
      addCardBlock(_SimpleWorkspaceBlock(data: summary.workspaceOverview!));
    }

    if (summary.showWidget('activities') &&
        summary.recentActivities.isNotEmpty) {
      addCardBlock(
        _SimpleActivitiesBlock(items: summary.recentActivities),
        blockKey: const ValueKey('insight_block_activities'),
        outerTourKey: activitiesTourKey,
      );
    }

    if (blocks.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: blocks,
    );
  }
}

class _SimpleSectionHeader extends StatelessWidget {
  final String title;
  final String? badgeText;
  final String? actionText;
  final VoidCallback? onAction;

  const _SimpleSectionHeader({
    required this.title,
    this.badgeText,
    this.actionText,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final cleanLabel = (actionText ?? '').replaceAll('>', '').trim();
    return Row(
      children: [
        Expanded(
          child: Row(
            children: [
              Flexible(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
              ),
              if (badgeText != null && badgeText!.isNotEmpty) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.tileNeutral,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    badgeText!,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.muted,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (cleanLabel.isNotEmpty && onAction != null)
          _SmoothPressTile(
            borderRadius: BorderRadius.circular(18),
            onTap: onAction!,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    cleanLabel,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 1),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 15,
                    color: AppColors.primary,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Grid ringkas 2 kolom KPI monitoring (mirroring `_kpi_cards.blade.php` sesuai peran).
class _SimpleKpiMonitoringBlock extends StatelessWidget {
  final DashboardSummary summary;
  final int staggerEpoch;

  const _SimpleKpiMonitoringBlock({
    required this.summary,
    this.staggerEpoch = 0,
  });

  static List<
    ({String label, String value, String sub, Color accent, String route})
  >
  itemsFor(DashboardSummary summary) {
    final op = summary.operationalStats;
    final items =
        <
          ({String label, String value, String sub, Color accent, String route})
        >[];

    if (summary.cap('can_view_projects')) {
      items.add((
        label: 'PROYEK AKTIF',
        value: '${summary.activeProjects}',
        sub: '${summary.planningProjects} perencanaan',
        accent: AppColors.primary,
        route: ProjectsPage.routeName,
      ));
      items.add((
        label: 'PROYEK SELESAI',
        value: '${summary.finishedProjects}',
        sub: 'Proyek telah selesai',
        accent: AppColors.success,
        route: ProjectsPage.routeName,
      ));
    }

    if (summary.showWidget('kpi_finance') &&
        summary.cap('can_view_finance') &&
        summary.totalBudgetValue != null) {
      final spentAccent = summary.realisasiPercent > 90
          ? AppColors.danger
          : (summary.realisasiPercent > 70
                ? AppColors.warning
                : AppColors.success);
      items.add((
        label: 'Total Anggaran Proyek',
        value: AppFormatters.rupiah(summary.totalBudgetValue),
        sub: 'Dana yang disiapkan',
        accent: AppColors.ink,
        route: FinancePage.routeName,
      ));
      items.add((
        label: 'Dana Sudah Terpakai',
        value: AppFormatters.rupiah(summary.totalSpentValue),
        sub:
            '${summary.realisasiPercent.toStringAsFixed(1)}% dari total anggaran',
        accent: spentAccent,
        route: FinancePage.routeName,
      ));
    }

    final isOwnerOrApprover =
        summary.cap('is_owner') || summary.cap('can_approve_material_requests');
    if (isOwnerOrApprover && summary.cap('can_view_material_requests')) {
      items.add((
        label: 'Persetujuan Material',
        value: '${op.mrPending}',
        sub: op.mrPending > 0
            ? '${op.mrPending} permintaan menunggu Anda'
            : 'Semua permintaan sudah diproses',
        accent: op.mrPending > 0 ? AppColors.warning : AppColors.success,
        route: MaterialRequestsPage.approvalsRouteName,
      ));
    } else if (summary.cap('can_view_material_requests')) {
      items.add((
        label: 'Permintaan Material',
        value: '${op.mrPending + op.mrApproved}',
        sub: '${op.mrPending} menunggu disetujui',
        accent: op.mrPending > 0 ? AppColors.warning : AppColors.primary,
        route: MaterialRequestsPage.routeName,
      ));
    }
    if (summary.cap('can_view_materials')) {
      items.add((
        label: 'Stok Barang Gudang',
        value: '${op.warehouseTotal}',
        sub: op.warehouseLowStock > 0
            ? '${op.warehouseLowStock} barang hampir habis'
            : 'Semua stok barang aman',
        accent: op.warehouseLowStock > 0 ? AppColors.danger : AppColors.success,
        route: MaterialsPage.routeName,
      ));
    }
    if (summary.cap('can_view_equipments')) {
      items.add((
        label: 'Peralatan Siap Pakai',
        value: '${summary.availableEquipmentsCount}',
        sub: '${summary.borrowedEquipmentsCount} sedang dipakai di proyek',
        accent: AppColors.primary,
        route: EquipmentsPage.routeName,
      ));
    }
    if (summary.cap('can_view_clients')) {
      items.add((
        label: 'Jumlah Klien',
        value: '${op.clientsTotal}',
        sub: 'Klien yang bekerja sama',
        accent: AppColors.primary,
        route: ClientsPage.routeName,
      ));
    }
    if (summary.cap('can_view_documents')) {
      items.add((
        label: 'Arsip Dokumen',
        value: '${op.documentsTotal}',
        sub: 'Berkas kontrak & surat proyek',
        accent: AppColors.primary,
        route: DocumentsPage.routeName,
      ));
    }
    if (summary.cap('can_approve_surveys') ||
        summary.cap('can_view_site_surveys')) {
      items.add((
        label: 'Survei Perlu Dicek',
        value:
            '${summary.fieldSurveys?.pending ?? summary.pendingSurveysCount}',
        sub: 'Menunggu hasil tinjauan',
        accent: AppColors.warning,
        route: summary.cap('can_approve_surveys')
            ? SurveyApprovalsPage.routeName
            : SurveysPage.routeName,
      ));
    }

    return items;
  }

  @override
  Widget build(BuildContext context) {
    final shown = itemsFor(summary);
    if (shown.isEmpty) return const SizedBox.shrink();
    final textScale = MediaQuery.textScalerOf(
      context,
    ).scale(1.0).clamp(1.0, 1.35);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SimpleSectionHeader(title: 'Monitoring Ringkas'),
        const SizedBox(height: 10),
        GridView.builder(
          physics: const NeverScrollableScrollPhysics(),
          shrinkWrap: true,
          itemCount: shown.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            mainAxisExtent: (86 * textScale).ceilToDouble(),
          ),
          itemBuilder: (context, index) {
            final item = shown[index];
            return _SmoothReveal(
              index: index,
              triggerKey: staggerEpoch,
              child: _SmoothPressTile(
                borderRadius: BorderRadius.circular(14),
                onTap: () => Navigator.pushNamed(context, item.route),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.tileNeutral,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.muted,
                        ),
                      ),
                      const SizedBox(height: 3),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          item.value,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: item.accent,
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.sub,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

/// Kartu simple `Status Anggaran` (mirroring `_budget_status.blade.php` untuk role keuangan).
class _SimpleBudgetBlock extends StatelessWidget {
  final DashboardSummary summary;

  const _SimpleBudgetBlock({required this.summary});

  @override
  Widget build(BuildContext context) {
    final pct = (summary.realisasiPercent / 100).clamp(0.0, 1.0);
    final isDanger = summary.realisasiPercent > 90;
    final isWarn = summary.realisasiPercent > 70 && !isDanger;
    final barColor = isDanger
        ? AppColors.danger
        : (isWarn ? AppColors.warning : AppColors.success);
    final remaining = summary.totalRemainingBudgetValue ?? 0;

    return _SmoothPressTile(
      borderRadius: BorderRadius.circular(22),
      onTap: () => Navigator.pushNamed(context, FinancePage.routeName),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Status Anggaran',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                      SizedBox(height: 1),
                      Text(
                        'Perbandingan total RAB & realisasi biaya',
                        style: TextStyle(fontSize: 11, color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: barColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    summary.budgetStatus,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: barColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 11),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: pct),
              duration: const Duration(milliseconds: 620),
              curve: Curves.easeOutCubic,
              builder: (context, val, _) => ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: val,
                  minHeight: 7,
                  backgroundColor: AppColors.border,
                  valueColor: AlwaysStoppedAnimation<Color>(barColor),
                ),
              ),
            ),
            const SizedBox(height: 11),
            Row(
              children: [
                Expanded(
                  child: _MiniFinanceLabel(
                    label: 'RAB',
                    value: AppFormatters.rupiahCompact(
                      summary.totalBudgetValue,
                    ),
                    valueColor: AppColors.ink,
                  ),
                ),
                Expanded(
                  child: _MiniFinanceLabel(
                    label: 'Realisasi',
                    value: AppFormatters.rupiahCompact(summary.totalSpentValue),
                    valueColor: AppColors.ink,
                  ),
                ),
                Expanded(
                  child: _MiniFinanceLabel(
                    label: 'Sisa',
                    value: AppFormatters.rupiahCompact(remaining),
                    valueColor: remaining >= 0
                        ? AppColors.success
                        : AppColors.danger,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniFinanceLabel extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;

  const _MiniFinanceLabel({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 10.5, color: AppColors.muted),
        ),
        const SizedBox(height: 1),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: valueColor,
            ),
          ),
        ),
      ],
    );
  }
}

class _SimpleProjectsBlock extends StatefulWidget {
  final List<ProjectProgressItem> items;
  final bool showFinance;

  const _SimpleProjectsBlock({required this.items, required this.showFinance});

  @override
  State<_SimpleProjectsBlock> createState() => _SimpleProjectsBlockState();
}

class _SimpleProjectsBlockState extends State<_SimpleProjectsBlock> {
  late PageController _controller;
  int _currentPage = 0;

  double get _viewportFraction => widget.items.length > 1 ? 0.87 : 1.0;

  @override
  void initState() {
    super.initState();
    _controller = PageController(viewportFraction: _viewportFraction);
  }

  @override
  void didUpdateWidget(covariant _SimpleProjectsBlock oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldMultiple = oldWidget.items.length > 1;
    final newMultiple = widget.items.length > 1;
    final maxIdx = widget.items.isEmpty ? 0 : widget.items.length - 1;
    var pageClamped = false;
    if (_currentPage > maxIdx) {
      _currentPage = maxIdx;
      pageClamped = true;
    }
    if (oldMultiple != newMultiple) {
      _controller.dispose();
      _controller = PageController(
        initialPage: _currentPage,
        viewportFraction: _viewportFraction,
      );
    } else if (pageClamped && _controller.hasClients) {
      final target = _currentPage;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _controller.hasClients) {
          _controller.jumpToPage(target);
        }
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    final hasMultiple = items.length > 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _SimpleSectionHeader(
            title: 'Progres Proyek',
            badgeText: items.isEmpty
                ? null
                : '${_currentPage + 1}/${items.length}',
            actionText: 'Semua >',
            onAction: () =>
                Navigator.pushNamed(context, ProjectsPage.routeName),
          ),
        ),
        const SizedBox(height: 12),
        if (items.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Text(
              'Belum ada proyek aktif.',
              style: TextStyle(fontSize: 12, color: AppColors.muted),
            ),
          )
        else ...[
          SizedBox(
            height:
                (widget.showFinance ? 168.0 : 134.0) *
                MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.35),
            child: ScrollConfiguration(
              behavior: const _SwipeDragScrollBehavior(),
              child: PageView.builder(
                key: const Key('dashboard_projects_pageview'),
                controller: _controller,
                padEnds: false,
                physics: const PageScrollPhysics(),
                itemCount: items.length,
                onPageChanged: (index) {
                  if (_currentPage != index && mounted) {
                    setState(() => _currentPage = index);
                  }
                },
                itemBuilder: (context, index) {
                  final project = items[index];
                  final leftPad = index == 0 ? 16.0 : 0.0;
                  final rightPad = index == items.length - 1 ? 16.0 : 12.0;
                  return Padding(
                    padding: EdgeInsets.only(left: leftPad, right: rightPad),
                    child: _ProjectCarouselCard(
                      project: project,
                      showFinance: widget.showFinance,
                      onTap: () =>
                          Navigator.pushNamed(context, ProjectsPage.routeName),
                    ),
                  );
                },
              ),
            ),
          ),
          if (hasMultiple) ...[
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        for (var i = 0; i < items.length; i++)
                          GestureDetector(
                            onTap: () => _controller.animateToPage(
                              i,
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeOutCubic,
                            ),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 240),
                              curve: Curves.easeOutCubic,
                              width: i == _currentPage ? 20 : 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: i == _currentPage
                                    ? AppColors.primary
                                    : const Color(0xFFCBD5E1),
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.swipe_rounded,
                        size: 14,
                        color: AppColors.subtle,
                      ),
                      SizedBox(width: 4),
                      Text(
                        'Geser kiri / kanan',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w500,
                          color: AppColors.subtle,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ],
    );
  }
}

class _ProjectCarouselCard extends StatelessWidget {
  final ProjectProgressItem project;
  final bool showFinance;
  final VoidCallback onTap;

  const _ProjectCarouselCard({
    required this.project,
    required this.showFinance,
    required this.onTap,
  });

  Color _progressColor() {
    if (project.progressFisik >= 80) return AppColors.success;
    if (project.progressFisik >= 40) return AppColors.primary;
    return AppColors.warning;
  }

  ({String label, Color color}) _statusBadge() {
    final s = project.status.toLowerCase();
    if (s == 'selesai' || s == 'completed') {
      return (label: 'SELESAI', color: AppColors.success);
    }
    if (s == 'perencanaan' || s == 'planning') {
      return (label: 'PERENCANAAN', color: AppColors.warning);
    }
    if (s == 'tertunda' || s == 'delayed' || s == 'on_hold') {
      return (label: 'TERTUNDA', color: AppColors.danger);
    }
    return (label: 'AKTIF', color: AppColors.primary);
  }

  @override
  Widget build(BuildContext context) {
    final progressColor = _progressColor();
    final statusBadge = _statusBadge();
    final hasFinance = showFinance && project.rab != '-';
    final subtitle = project.location.trim().isNotEmpty
        ? project.location.trim()
        : 'Progres fisik pekerjaan proyek';

    return _SmoothPressTile(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: statusBadge.color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    statusBadge.label,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: statusBadge.color,
                    ),
                  ),
                ),
                if (project.projectCode.trim().isNotEmpty) ...[
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      project.projectCode.trim(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
                ] else
                  const Spacer(),
                const SizedBox(width: 8),
                Text(
                  '${project.progressFisik.toStringAsFixed(0)}%',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: progressColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              project.projectName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11.5, color: AppColors.muted),
            ),
            const SizedBox(height: 10),
            TweenAnimationBuilder<double>(
              tween: Tween(
                begin: 0,
                end: (project.progressFisik / 100).clamp(0.0, 1.0),
              ),
              duration: const Duration(milliseconds: 550),
              curve: Curves.easeOutCubic,
              builder: (context, val, _) => ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: LinearProgressIndicator(
                  value: val,
                  minHeight: 7,
                  backgroundColor: AppColors.border,
                  valueColor: AlwaysStoppedAnimation<Color>(progressColor),
                ),
              ),
            ),
            if (hasFinance) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'RAB ${project.rab}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Realisasi ${project.realisasi} (${project.realisasiPercent.toStringAsFixed(0)}%)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: AppColors.muted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Blok mobile sederhana `Kategori Pengeluaran` (mirroring `_expenses_category.blade.php`).
class _SimpleExpensesCategoryBlock extends StatelessWidget {
  final List<ExpenseCategoryItem> categories;

  const _SimpleExpensesCategoryBlock({required this.categories});

  @override
  Widget build(BuildContext context) {
    final total = categories.fold<double>(0, (sum, c) => sum + c.amount);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SimpleSectionHeader(
          title: 'Kategori Pengeluaran',
          actionText: 'Detail >',
          onAction: () => Navigator.pushNamed(context, FinancePage.routeName),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.circular(14),
          ),
          child: categories.isEmpty
              ? const Text(
                  'Belum ada catatan pengeluaran saat ini.',
                  style: TextStyle(fontSize: 12, color: AppColors.muted),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: 1),
                          duration: const Duration(milliseconds: 680),
                          curve: Curves.easeOutCubic,
                          builder: (context, progress, _) => CustomPaint(
                            size: const Size(56, 56),
                            painter: _MiniDonutPainter(
                              categories: categories,
                              total: total,
                              sweepFactor: progress,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Total Pengeluaran',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppColors.muted,
                                ),
                              ),
                              const SizedBox(height: 2),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  AppFormatters.rupiah(total),
                                  style: const TextStyle(
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.ink,
                                  ),
                                ),
                              ),
                              Text(
                                'Tercatat ${categories.length} kategori biaya',
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  color: AppColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    for (final c in categories.take(5)) ...[
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: c.color,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    c.category,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.ink,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  total > 0
                                      ? '${((c.amount / total) * 100).toStringAsFixed(0)}%'
                                      : '0%',
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    color: AppColors.muted,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerRight,
                                    child: Text(
                                      AppFormatters.rupiah(c.amount),
                                      maxLines: 1,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.ink,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            TweenAnimationBuilder<double>(
                              tween: Tween(
                                begin: 0,
                                end: total > 0
                                    ? (c.amount / total).clamp(0.0, 1.0)
                                    : 0.0,
                              ),
                              duration: const Duration(milliseconds: 580),
                              curve: Curves.easeOutCubic,
                              builder: (context, ratio, _) => ClipRRect(
                                borderRadius: BorderRadius.circular(3),
                                child: LinearProgressIndicator(
                                  value: ratio,
                                  minHeight: 4,
                                  backgroundColor: AppColors.border,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    c.color,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

class _MiniDonutPainter extends CustomPainter {
  final List<ExpenseCategoryItem> categories;
  final double total;
  final double sweepFactor;

  const _MiniDonutPainter({
    required this.categories,
    required this.total,
    required this.sweepFactor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - 5;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = AppColors.border
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9;
    canvas.drawCircle(center, radius, trackPaint);

    if (total <= 0) return;

    var startAngle = -math.pi / 2;
    for (final c in categories) {
      final slice = (c.amount / total) * (2 * math.pi) * sweepFactor;
      if (slice <= 0) continue;
      final paint = Paint()
        ..color = c.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(rect, startAngle, slice, false, paint);
      startAngle += slice;
    }
  }

  @override
  bool shouldRepaint(covariant _MiniDonutPainter oldDelegate) =>
      oldDelegate.sweepFactor != sweepFactor ||
      oldDelegate.total != total ||
      oldDelegate.categories != categories;
}

class _SimpleLogisticsBlock extends StatelessWidget {
  final DashboardLogisticsData data;

  const _SimpleLogisticsBlock({required this.data});

  @override
  Widget build(BuildContext context) {
    final rows = <_CleanRowData>[
      for (final req in data.recentRequests.take(2))
        _CleanRowData(
          title: req.materialName,
          subtitle:
              '${AppFormatters.number(req.quantity)} ${req.materialUnit} · ${req.projectName}',
          badge: req.status.toUpperCase(),
          color: req.status == 'pending'
              ? AppColors.warning
              : AppColors.primary,
          route: MaterialRequestsPage.routeName,
        ),
      for (final item in data.lowStockItems.take(2))
        _CleanRowData(
          title: item.name,
          subtitle:
              'Min. ${AppFormatters.number(item.minimumStock)} ${item.unit}',
          badge: '${AppFormatters.number(item.stock)} ${item.unit}',
          color: AppColors.danger,
          route: MaterialsPage.routeName,
        ),
      for (final eq in data.borrowedEquipments.take(1))
        _CleanRowData(
          title: eq.name,
          subtitle: '${eq.code} · ${eq.projectName}',
          badge: eq.borrowedAt,
          color: AppColors.primary,
          route: EquipmentsPage.routeName,
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SimpleSectionHeader(
          title: 'Logistik & Gudang',
          actionText: AccessControl.canPermission(
                AppPermissions.materialRequestsView,
              )
              ? 'Kelola >'
              : (AccessControl.canPermission(AppPermissions.materialsView)
                    ? 'Gudang >'
                    : null),
          onAction: AccessControl.canPermission(
                AppPermissions.materialRequestsView,
              )
              ? () => Navigator.pushNamed(
                    context,
                    MaterialRequestsPage.routeName,
                  )
              : (AccessControl.canPermission(AppPermissions.materialsView)
                    ? () => Navigator.pushNamed(
                          context,
                          MaterialsPage.routeName,
                        )
                    : null),
        ),
        const SizedBox(height: 10),
        if (rows.isEmpty)
          const Text(
            'Belum ada antrean material atau alat pinjaman.',
            style: TextStyle(fontSize: 12, color: AppColors.muted),
          )
        else
          for (final r in rows) _SimpleCleanRow(row: r),
      ],
    );
  }
}

class _SimpleSurveysBlock extends StatelessWidget {
  final DashboardFieldSurveyData data;

  const _SimpleSurveysBlock({required this.data});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SimpleSectionHeader(
          title: 'Survei Lapangan',
          actionText: 'Buka >',
          onAction: () => Navigator.pushNamed(context, SurveysPage.routeName),
        ),
        const SizedBox(height: 10),
        if (data.items.isEmpty)
          const Text(
            'Belum ada laporan survei tercatat.',
            style: TextStyle(fontSize: 12, color: AppColors.muted),
          )
        else
          for (final s in data.items.take(3))
            _SimpleCleanRow(
              row: _CleanRowData(
                title: s.projectName,
                subtitle: 'Tanah ${s.soilType} · ${s.updatedAt}',
                badge: s.status.toUpperCase(),
                color: s.status == 'approved'
                    ? AppColors.success
                    : AppColors.warning,
                route: SurveysPage.routeName,
              ),
            ),
      ],
    );
  }
}

class _SimpleSurveyApprovalsBlock extends StatelessWidget {
  final DashboardSummary summary;

  const _SimpleSurveyApprovalsBlock({required this.summary});

  @override
  Widget build(BuildContext context) {
    final surveys = summary.pendingSurveys;
    if (surveys.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SimpleSectionHeader(
          title: 'Validasi Survei',
          actionText: 'Antrean >',
          onAction: () =>
              Navigator.pushNamed(context, SurveyApprovalsPage.routeName),
        ),
        const SizedBox(height: 10),
        for (final s in surveys.take(2))
          _SimpleCleanRow(
            row: _CleanRowData(
              title: s.projectName,
              subtitle: s.surveyorName,
              badge: s.status.toUpperCase(),
              color: AppColors.warning,
              route: SurveyApprovalsPage.routeName,
            ),
          ),
      ],
    );
  }
}

class _SimpleWorkspaceBlock extends StatelessWidget {
  final DashboardWorkspaceData data;

  const _SimpleWorkspaceBlock({required this.data});

  @override
  Widget build(BuildContext context) {
    final rows = <_CleanRowData>[
      for (final c in data.recentClients.take(2))
        _CleanRowData(
          title: c.name,
          subtitle: c.company,
          badge: c.status.toUpperCase(),
          color: AppColors.primary,
          route: ClientsPage.routeName,
        ),
      for (final d in data.recentDocuments.take(2))
        _CleanRowData(
          title: d.name,
          subtitle: d.projectName,
          badge: d.category.isEmpty ? 'DOK' : d.category.toUpperCase(),
          color: AppColors.success,
          route: DocumentsPage.routeName,
        ),
    ];

    if (rows.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SimpleSectionHeader(title: 'Klien & Dokumen Terbaru'),
        const SizedBox(height: 10),
        for (final r in rows) _SimpleCleanRow(row: r),
      ],
    );
  }
}

class _SimpleActivitiesBlock extends StatelessWidget {
  final List<DashboardActivityItem> items;

  const _SimpleActivitiesBlock({required this.items});

  @override
  Widget build(BuildContext context) {
    final preview = items.take(3).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SimpleSectionHeader(
          title: 'Aktivitas Terkini',
          actionText: 'Semua',
          onAction: () => showDashboardActivitiesFilterSheet(context, items),
        ),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              for (var i = 0; i < preview.length; i++) ...[
                _SmoothPressTile(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () =>
                      showDashboardActivitiesFilterSheet(context, items),
                  child: _ModernActivityTile(item: preview[i]),
                ),
                if (i < preview.length - 1)
                  const Divider(
                    height: 1,
                    indent: 58,
                    endIndent: 14,
                    color: AppColors.border,
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ModernActivityTile extends StatelessWidget {
  final DashboardActivityItem item;

  const _ModernActivityTile({required this.item});

  ({IconData icon, Color color}) _styleForActivity() {
    final hay = '${item.target} ${item.action}'.toLowerCase();
    if (hay.contains('login') || hay.contains('autentikasi')) {
      return (
        icon: Icons.verified_user_rounded,
        color: const Color(0xFF4F46E5),
      );
    }
    if (hay.contains('material') ||
        hay.contains('stok') ||
        hay.contains('gudang')) {
      return (icon: Icons.inventory_2_rounded, color: const Color(0xFFD97706));
    }
    if (hay.contains('survei')) {
      return (icon: Icons.location_on_rounded, color: const Color(0xFF0284C7));
    }
    if (hay.contains('keuangan') ||
        hay.contains('anggaran') ||
        hay.contains('transaksi')) {
      return (
        icon: Icons.account_balance_wallet_rounded,
        color: const Color(0xFF059669),
      );
    }
    if (hay.contains('alat')) {
      return (icon: Icons.construction_rounded, color: const Color(0xFFEA580C));
    }
    return (icon: Icons.apartment_rounded, color: AppColors.primary);
  }

  String _cleanActor(String raw) {
    return raw.replaceAll(RegExp(r'\s*\([^)]*\)'), '').trim();
  }

  String _friendlyTimeAgo(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return '';
    final lower = text.toLowerCase();
    if (lower.contains('second')) return 'Baru saja';
    if (lower.contains('minute')) {
      final n = RegExp(r'\d+').firstMatch(lower)?.group(0) ?? '1';
      return '$n mnt lalu';
    }
    if (lower.contains('hour')) {
      final n = RegExp(r'\d+').firstMatch(lower)?.group(0) ?? '1';
      return '$n jam lalu';
    }
    if (lower.contains('day')) {
      final n = RegExp(r'\d+').firstMatch(lower)?.group(0) ?? '1';
      return '$n hari lalu';
    }
    return text;
  }

  @override
  Widget build(BuildContext context) {
    final badge = _styleForActivity();
    final actor = _cleanActor(item.user);
    final timeLabel = _friendlyTimeAgo(item.timeAgo);
    final isSystemAdmin =
        AppServices.isInitialized &&
        (AppServices.instance.currentUserNotifier.value?.role
                    .trim()
                    .toLowerCase() ??
                '') ==
            'admin';
    final displayAction = item.displayAction(showIpAddress: isSystemAdmin);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: badge.color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(11),
            ),
            alignment: Alignment.center,
            child: Icon(badge.icon, size: 17, color: badge.color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        actor.isEmpty ? 'Sistem' : actor,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                    if (timeLabel.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Text(
                        timeLabel,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w500,
                          color: AppColors.subtle,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  displayAction,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.muted,
                    height: 1.35,
                  ),
                ),
                if (item.target.trim().isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      item.target,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: badge.color,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CleanRowData {
  final String title;
  final String subtitle;
  final String badge;
  final Color color;
  final String route;

  const _CleanRowData({
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.color,
    required this.route,
  });
}

class _SimpleCleanRow extends StatelessWidget {
  final _CleanRowData row;

  const _SimpleCleanRow({required this.row});

  @override
  Widget build(BuildContext context) {
    return _SmoothPressTile(
      borderRadius: BorderRadius.circular(10),
      onTap: () => Navigator.pushNamed(context, row.route),
      child: Container(
        margin: const EdgeInsets.only(bottom: 7),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    row.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    row.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              fit: FlexFit.loose,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: row.color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  row.badge,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: row.color,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Route Popup non-opaque untuk menampilkan sheet ~3/4 layar tanpa memicu
/// animasi geser (`secondaryAnimation`) pada halaman Dashboard di belakangnya.
class _StaticBackdropSheetRoute<T> extends PopupRoute<T> {
  final WidgetBuilder builder;

  _StaticBackdropSheetRoute({required this.builder});

  @override
  Color? get barrierColor => const Color(0x8A0F172A);

  @override
  bool get barrierDismissible => true;

  @override
  String? get barrierLabel => 'Tutup daftar halaman';

  @override
  Duration get transitionDuration => const Duration(milliseconds: 380);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 280);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return builder(context);
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final slide = Tween<Offset>(begin: const Offset(0, 1), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutQuart,
            reverseCurve: Curves.easeInCubic,
          ),
        );
    final fade = CurvedAnimation(
      parent: animation,
      curve: const Interval(0.0, 0.72, curve: Curves.easeOut),
    );
    return FadeTransition(
      opacity: fade,
      child: SlideTransition(position: slide, child: child),
    );
  }
}

/// Shimmer skeleton bernuansa abu-biru lembut saat data Dashboard sedang dimuat.
class DashboardSkeletonView extends StatefulWidget {
  const DashboardSkeletonView({super.key});

  @override
  State<DashboardSkeletonView> createState() => _DashboardSkeletonViewState();
}

class _DashboardSkeletonViewState extends State<DashboardSkeletonView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final shimmerColor = Color.lerp(
          const Color(0xFFEEF2F9),
          const Color(0xFFF8FAFC),
          Curves.easeInOut.transform(_controller.value),
        )!;

        Widget bar(double width, double height, {double radius = 8}) {
          return Container(
            width: width,
            height: height,
            decoration: BoxDecoration(
              color: shimmerColor,
              borderRadius: BorderRadius.circular(radius),
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  bar(40, 40, radius: 12),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        bar(110, 12),
                        const SizedBox(height: 8),
                        bar(160, 16),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  bar(130, 14),
                  const SizedBox(height: 12),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: 4,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                          mainAxisExtent: 86,
                        ),
                    itemBuilder: (_, _) => Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.tileNeutral,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          bar(72, 10),
                          const SizedBox(height: 8),
                          bar(96, 18),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
