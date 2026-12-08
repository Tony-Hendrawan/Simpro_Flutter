import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../../core/di/app_services.dart';
import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/app_formatters.dart';
import '../../../authentication/domain/entities/authentication.dart';
import '../../../clients/presentation/pages/clients_page.dart';
import '../../../documents/presentation/pages/documents_page.dart';
import '../../../equipments/presentation/pages/equipments_page.dart';
import '../../../finance/presentation/pages/finance_page.dart';
import '../../../material_requests/presentation/pages/material_requests_page.dart';
import '../../../materials/presentation/pages/materials_page.dart';
import '../../../projects/presentation/pages/projects_page.dart';
import '../../../surveys/presentation/pages/survey_approvals_page.dart';
import '../../../surveys/presentation/pages/surveys_page.dart';
import '../../domain/entities/dashboard_summary.dart';
import 'dashboard_widgets.dart';

/// Pembungkus animasi sentuh halus (scale feedback) kompatibel Android 9+ & Web.
class _SmoothPressTile extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  final BorderRadius borderRadius;

  const _SmoothPressTile({
    required this.child,
    required this.onTap,
    this.borderRadius = const BorderRadius.all(Radius.circular(14)),
  });

  @override
  State<_SmoothPressTile> createState() => _SmoothPressTileState();
}

class _SmoothPressTileState extends State<_SmoothPressTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.94 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: widget.borderRadius,
            onTap: widget.onTap,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// Efek animasi masuk bertahap (fade + slide naik halus) untuk komponen dashboard.
class _SmoothReveal extends StatelessWidget {
  final int index;
  final Widget child;

  const _SmoothReveal({required this.index, required this.child});

  @override
  Widget build(BuildContext context) {
    final ms = 260 + (index.clamp(0, 10) * 40);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: ms),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, 12 * (1 - value)),
          child: child,
        ),
      ),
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
                            'Menampilkan Data API Sebelumnya',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF92400E),
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            '${summary.cacheReason ?? 'Koneksi belum terhubung.'} · ${AppFormatters.dateTimeShort(summary.fetchedAt)}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: const Color(0xFF92400E).withValues(alpha: 0.9),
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

/// Kartu ringkasan utama 16:9 solid korporat tanpa gradient dan tanpa badge Live API.
class DashboardHeroCard16x9 extends StatelessWidget {
  final DashboardSummary summary;

  const DashboardHeroCard16x9({
    super.key,
    required this.summary,
  });

  @override
  Widget build(BuildContext context) {
    final config = _resolveCardContent();

    return _SmoothReveal(
      index: 0,
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            color: const Color(0xFF1E3A8A),
            boxShadow: const [
              BoxShadow(
                color: Color(0x241E3A8A),
                blurRadius: 18,
                offset: Offset(0, 9),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Positioned(
                  right: -18,
                  bottom: -22,
                  child: Icon(
                    config.badgeIcon,
                    size: 132,
                    color: Colors.white.withValues(alpha: 0.06),
                  ),
                ),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final cardColumn = Padding(
                      padding: const EdgeInsets.all(16),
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
                              borderRadius: BorderRadius.circular(20),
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
                                    letterSpacing: 0.5,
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
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                                letterSpacing: -0.4,
                              ),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            config.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: Colors.white.withValues(alpha: 0.88),
                            ),
                          ),
                          if (config.progressFraction != null) ...[
                            const SizedBox(height: 8),
                            TweenAnimationBuilder<double>(
                              tween: Tween(
                                begin: 0,
                                end: config.progressFraction!.clamp(0.0, 1.0),
                              ),
                              duration: const Duration(milliseconds: 650),
                              curve: Curves.easeOutCubic,
                              builder: (context, animatedPct, _) => ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  minHeight: 5,
                                  value: animatedPct,
                                  backgroundColor:
                                      Colors.white.withValues(alpha: 0.2),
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
                                      horizontal: 8,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          config.metrics[i].label,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 9.5,
                                            color: Colors.white
                                                .withValues(alpha: 0.8),
                                          ),
                                        ),
                                        const SizedBox(height: 1),
                                        FittedBox(
                                          fit: BoxFit.scaleDown,
                                          alignment: Alignment.centerLeft,
                                          child: Text(
                                            config.metrics[i].value,
                                            maxLines: 1,
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w800,
                                              color: Colors.white,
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
                    if (constraints.maxHeight >= 168 &&
                        constraints.maxWidth >= 290) {
                      return cardColumn;
                    }
                    return FittedBox(
                      fit: BoxFit.contain,
                      alignment: Alignment.center,
                      child: SizedBox(
                        width: math.max(constraints.maxWidth, 296.0),
                        height: math.max(constraints.maxHeight, 172.0),
                        child: cardColumn,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  _HeroCardConfig _resolveCardContent() {
    final canFinance =
        summary.cap('can_view_finance') && summary.totalBudgetValue != null;
    if (canFinance) {
      return _HeroCardConfig(
        badgeIcon: Icons.analytics_outlined,
        badgeLabel: 'RINGKASAN EKSEKUTIF',
        headline:
            'Total RAB ${AppFormatters.rupiahCompact(summary.totalBudgetValue)}',
        subtitle:
            'Realisasi ${AppFormatters.rupiahCompact(summary.totalSpentValue)} (${summary.realisasiPercent.toStringAsFixed(1)}%) · Status ${summary.budgetStatus}',
        progressFraction: summary.realisasiPercent / 100.0,
        metrics: [
          (label: 'Proyek Aktif', value: '${summary.activeProjects}'),
          (label: 'Proyek Selesai', value: '${summary.finishedProjects}'),
          (
            label: 'Sisa Anggaran',
            value: AppFormatters.rupiahCompact(summary.totalRemainingBudgetValue),
          ),
        ],
      );
    }

    final isLogistics = summary.showWidget('logistics_overview') ||
        summary.cap('can_view_materials') ||
        summary.cap('can_view_material_requests');
    if (isLogistics) {
      final op = summary.operationalStats;
      return _HeroCardConfig(
        badgeIcon: Icons.inventory_2_outlined,
        badgeLabel: 'RINGKASAN LOGISTIK',
        headline: '${op.mrPending} Pengajuan Menunggu',
        subtitle:
            '${op.warehouseTotal} stok gudang · ${op.warehouseLowStock} item stok menipis',
        progressFraction: null,
        metrics: [
          (label: 'Proyek Aktif', value: '${summary.activeProjects}'),
          (label: 'Proyek Selesai', value: '${summary.finishedProjects}'),
          (
            label: 'Alat Siap',
            value:
                '${op.equipAvailable}/${op.equipAvailable + op.equipBorrowed}',
          ),
        ],
      );
    }

    final isSurvey =
        summary.showWidget('field_surveys') || summary.cap('can_approve_surveys');
    if (isSurvey) {
      final fs = summary.fieldSurveys;
      final pending = fs?.pending ?? summary.pendingSurveysCount;
      final attention = fs?.attention ?? 0;
      return _HeroCardConfig(
        badgeIcon: Icons.pin_drop_outlined,
        badgeLabel: 'RINGKASAN SURVEI',
        headline: '$pending Survei Menunggu',
        subtitle:
            '${summary.activeProjects} proyek berjalan · $attention draf/revisi perlu aksi',
        progressFraction: null,
        metrics: [
          (label: 'Proyek Aktif', value: '${summary.activeProjects}'),
          (label: 'Proyek Selesai', value: '${summary.finishedProjects}'),
          (label: 'Total Survei', value: '${fs?.total ?? pending}'),
        ],
      );
    }

    final op = summary.operationalStats;
    return _HeroCardConfig(
      badgeIcon: Icons.business_center_outlined,
      badgeLabel: 'RINGKASAN OPERASIONAL',
      headline: '${summary.activeProjects} Proyek Aktif',
      subtitle:
          summary.headerSubtitle ??
          '${op.clientsTotal} klien terdaftar · ${op.documentsTotal} dokumen proyek',
      progressFraction: null,
      metrics: [
        (label: 'Proyek Selesai', value: '${summary.finishedProjects}'),
        (label: 'Klien', value: '${op.clientsTotal}'),
        (label: 'Dokumen', value: '${op.documentsTotal}'),
      ],
    );
  }
}

class _HeroCardConfig {
  final IconData badgeIcon;
  final String badgeLabel;
  final String headline;
  final String subtitle;
  final double? progressFraction;
  final List<({String label, String value})> metrics;

  const _HeroCardConfig({
    required this.badgeIcon,
    required this.badgeLabel,
    required this.headline,
    required this.subtitle,
    required this.progressFraction,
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

/// Kontainer Scaffold bawah Card 16:9 dengan grid 4 ikon SVG modern + judul rata tengah
/// tanpa sekat kategori, tombol `Lihat semua >`, dan ringkasan monitoring web versi mobile simple.
class DashboardAccessiblePagesScaffold extends StatelessWidget {
  final Authentication? user;

  const DashboardAccessiblePagesScaffold({
    super.key,
    required this.user,
  });

  @override
  Widget build(BuildContext context) {
    final allItems = collectAccessiblePages(user);
    final homeItems = allItems;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D0F172A),
            blurRadius: 16,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: Colors.white,
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: Color(0xFFDCE6F4)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(18, 15, 14, 13),
              decoration: const BoxDecoration(
                color: Color(0xFFFAFBFD),
                border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
              ),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Halaman & Layanan',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  if (allItems.isNotEmpty)
                    _SmoothPressTile(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => AllAccessiblePagesScreen.push(
                        context,
                        user: user,
                      ),
                      child: Container(
                        key: const Key('dashboard_see_all_pages'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primarySoft,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Lihat semua',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.primary,
                              ),
                            ),
                            SizedBox(width: 2),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 16,
                              color: AppColors.primary,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 16, 14, 18),
              child: homeItems.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        'Tidak ada halaman aktif untuk akun ini.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12.5, color: AppColors.muted),
                      ),
                    )
                  : _CenteredServicesGrid(
                      items: homeItems,
                      animateEntrance: true,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CenteredServicesGrid extends StatelessWidget {
  final List<AppModuleDestination> items;
  final bool animateEntrance;

  const _CenteredServicesGrid({
    required this.items,
    this.animateEntrance = false,
  });

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.35);
    return GridView.builder(
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      itemCount: items.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        crossAxisSpacing: 8,
        mainAxisSpacing: 14,
        mainAxisExtent: (96 * textScale).ceilToDouble(),
      ),
      itemBuilder: (context, index) => _CenteredPageGridItem(
        item: items[index],
        index: index,
        animateEntrance: animateEntrance,
      ),
    );
  }
}

class _CenteredPageGridItem extends StatelessWidget {
  final AppModuleDestination item;
  final int index;
  final bool animateEntrance;

  const _CenteredPageGridItem({
    required this.item,
    required this.index,
    required this.animateEntrance,
  });

  @override
  Widget build(BuildContext context) {
    final tile = _SmoothPressTile(
      onTap: () => Navigator.pushNamed(context, item.route),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: item.accentColor.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(15),
              ),
              alignment: Alignment.center,
              child: AppModuleIcon(
                svgAsset: item.svgAsset,
                fallbackIcon: item.icon,
                color: item.accentColor,
                size: 24,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              item.shortLabel,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                height: 1.15,
                fontWeight: FontWeight.w600,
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

/// Sheet Scaffold ~3/4 layar (menyisakan ~1/4 background atas dengan warna gelap)
/// yang meluncur mulus dari bawah ketika pengguna mengetuk `Lihat semua >`.
class AllAccessiblePagesScreen extends StatelessWidget {
  final Authentication? user;

  const AllAccessiblePagesScreen({super.key, required this.user});

  /// Membuka daftar lengkap layanan dengan transisi swap naik smooth ~3/4 layar (Android 9+ & Web)
  /// tanpa menggeser halaman Dashboard di belakangnya (menggunakan [PopupRoute]).
  static Future<void> push(
    BuildContext context, {
    required Authentication? user,
  }) {
    return Navigator.of(context).push(
      _StaticBackdropSheetRoute<void>(
        builder: (_) => AllAccessiblePagesScreen(user: user),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final allItems = collectAccessiblePages(user);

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
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Scaffold(
            backgroundColor: Colors.white,
            appBar: AppBar(
              backgroundColor: Colors.white,
              elevation: 0,
              scrolledUnderElevation: 0,
              surfaceTintColor: Colors.transparent,
              automaticallyImplyLeading: false,
              titleSpacing: 18,
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE2E8F0),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const Text(
                    'Semua Halaman & Layanan',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                ],
              ),
              actions: [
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
                const SizedBox(width: 6),
              ],
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(1),
                child: Container(height: 1, color: const Color(0xFFF1F5F9)),
              ),
            ),
            body: allItems.isEmpty
                ? const Center(
                    child: Text(
                      'Tidak ada halaman yang tersedia untuk akun ini.',
                      style: TextStyle(fontSize: 13, color: AppColors.muted),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(14, 18, 14, 28),
                    children: [
                      _CenteredServicesGrid(
                        items: allItems,
                        animateEntrance: true,
                      ),
                    ],
                  ),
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
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFDCE6F4)),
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

  const DashboardSimpleInsightsSection({super.key, required this.summary});

  @override
  Widget build(BuildContext context) {
    final blocks = <Widget>[];
    var revealIdx = 1;

    void addCardBlock(
      Widget child, {
      EdgeInsetsGeometry padding = const EdgeInsets.all(16),
    }) {
      if (blocks.isNotEmpty) {
        blocks.add(const SizedBox(height: 16));
      }
      blocks.add(
        _SmoothReveal(
          index: revealIdx++,
          child: _ComponentCardShell(padding: padding, child: child),
        ),
      );
    }

    if (summary.showWidget('kpi_cards') &&
        _SimpleKpiMonitoringBlock.itemsFor(summary).isNotEmpty) {
      addCardBlock(_SimpleKpiMonitoringBlock(summary: summary));
    }

    if (summary.showWidget('budget_status') && summary.totalBudgetValue != null) {
      addCardBlock(
        _SimpleBudgetBlock(summary: summary),
        padding: EdgeInsets.zero,
      );
    }

    if (summary.showWidget('projects_progress')) {
      addCardBlock(
        _SimpleProjectsBlock(
          items: summary.projectProgress,
          showFinance: summary.cap('can_view_finance'),
        ),
        padding: const EdgeInsets.symmetric(vertical: 16),
      );
    }

    if (summary.showWidget('expenses_category')) {
      addCardBlock(
        _SimpleExpensesCategoryBlock(categories: summary.expenseCategories),
      );
    }

    if (summary.showWidget('survey_approvals') &&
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
      addCardBlock(_SimpleActivitiesBlock(items: summary.recentActivities));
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
    final cleanLabel =
        (actionText ?? '').replaceAll('>', '').trim();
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
                    color: const Color(0xFFF1F5F9),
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

  const _SimpleKpiMonitoringBlock({required this.summary});

  static List<
      ({
        String label,
        String value,
        String sub,
        Color accent,
        String route,
      })> itemsFor(DashboardSummary summary) {
    final op = summary.operationalStats;
    final items = <({
      String label,
      String value,
      String sub,
      Color accent,
      String route,
    })>[];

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

    if (summary.showWidget('kpi_finance') && summary.totalBudgetValue != null) {
      final spentAccent = summary.realisasiPercent > 90
          ? AppColors.danger
          : (summary.realisasiPercent > 70
              ? AppColors.warning
              : AppColors.success);
      items.add((
        label: 'TOTAL RAB',
        value: AppFormatters.rupiahCompact(summary.totalBudgetValue),
        sub: 'Total alokasi anggaran',
        accent: AppColors.ink,
        route: FinancePage.routeName,
      ));
      items.add((
        label: 'REALISASI BIAYA',
        value: AppFormatters.rupiahCompact(summary.totalSpentValue),
        sub: '${summary.realisasiPercent.toStringAsFixed(1)}% dari RAB',
        accent: spentAccent,
        route: FinancePage.routeName,
      ));
    }

    final isOwnerOrApprover = summary.cap('is_owner') ||
        summary.cap('can_approve_material_requests');
    if (isOwnerOrApprover && summary.cap('can_view_material_requests')) {
      items.add((
        label: 'VALIDASI MATERIAL',
        value: '${op.mrPending}',
        sub: op.mrPending > 0
            ? '${op.mrPending} menunggu ACC owner'
            : 'Tidak ada antrean ACC',
        accent: op.mrPending > 0 ? AppColors.warning : AppColors.success,
        route: MaterialRequestsPage.approvalsRouteName,
      ));
    } else if (summary.cap('can_view_material_requests')) {
      items.add((
        label: 'PENGAJUAN MATERIAL',
        value: '${op.mrPending + op.mrApproved}',
        sub: '${op.mrPending} menunggu proses',
        accent: op.mrPending > 0 ? AppColors.warning : AppColors.primary,
        route: MaterialRequestsPage.routeName,
      ));
    }
    if (summary.cap('can_view_materials')) {
      items.add((
        label: 'STOK GUDANG',
        value: '${op.warehouseTotal}',
        sub: op.warehouseLowStock > 0
            ? '${op.warehouseLowStock} item stok menipis'
            : 'Semua stok mencukupi',
        accent: op.warehouseLowStock > 0 ? AppColors.danger : AppColors.success,
        route: MaterialsPage.routeName,
      ));
    }
    if (summary.cap('can_view_equipments')) {
      items.add((
        label: 'ALAT TERSEDIA',
        value: '${summary.availableEquipmentsCount}',
        sub: '${summary.borrowedEquipmentsCount} sedang dipinjam',
        accent: AppColors.primary,
        route: EquipmentsPage.routeName,
      ));
    }
    if (summary.cap('can_view_clients')) {
      items.add((
        label: 'DATA KLIEN',
        value: '${op.clientsTotal}',
        sub: 'Mitra & klien terdaftar',
        accent: AppColors.primary,
        route: ClientsPage.routeName,
      ));
    }
    if (summary.cap('can_view_documents')) {
      items.add((
        label: 'DOKUMEN PROYEK',
        value: '${op.documentsTotal}',
        sub: 'Berkas proyek aktif',
        accent: AppColors.primary,
        route: DocumentsPage.routeName,
      ));
    }
    if (summary.cap('can_approve_surveys') ||
        summary.cap('can_view_site_surveys')) {
      items.add((
        label: 'SURVEI MENUNGGU',
        value: '${summary.fieldSurveys?.pending ?? summary.pendingSurveysCount}',
        sub: 'Perlu tinjauan',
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
    final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.35);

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
            return _SmoothPressTile(
              borderRadius: BorderRadius.circular(14),
              onTap: () => Navigator.pushNamed(context, item.route),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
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
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: AppColors.muted,
                        letterSpacing: 0.4,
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
          color: Colors.white,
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
                  backgroundColor: const Color(0xFFE2E8F0),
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
                    value: AppFormatters.rupiahCompact(summary.totalBudgetValue),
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
                    valueColor: remaining >= 0 ? AppColors.success : AppColors.danger,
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

  const _SimpleProjectsBlock({
    required this.items,
    required this.showFinance,
  });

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
            badgeText:
                items.isEmpty ? null : '${_currentPage + 1}/${items.length}',
            actionText: 'Semua >',
            onAction: () => Navigator.pushNamed(context, ProjectsPage.routeName),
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
            height: (widget.showFinance ? 168.0 : 134.0) *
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
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE2E8F0)),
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
              style: const TextStyle(
                fontSize: 11.5,
                color: AppColors.muted,
              ),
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
                  backgroundColor: const Color(0xFFE2E8F0),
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
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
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
            color: const Color(0xFFF8FAFC),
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
                                  backgroundColor: const Color(0xFFE2E8F0),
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
      ..color = const Color(0xFFE2E8F0)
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
          color: req.status == 'pending' ? AppColors.warning : AppColors.primary,
          route: MaterialRequestsPage.routeName,
        ),
      for (final item in data.lowStockItems.take(2))
        _CleanRowData(
          title: item.name,
          subtitle: 'Min. ${AppFormatters.number(item.minimumStock)} ${item.unit}',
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
          actionText: 'Kelola >',
          onAction: () =>
              Navigator.pushNamed(context, MaterialRequestsPage.routeName),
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
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              for (var i = 0; i < preview.length; i++) ...[
                _SmoothPressTile(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () =>
                      showDashboardActivitiesFilterSheet(context, items),
                  child: _ModernActivityTile(
                    item: preview[i],
                  ),
                ),
                if (i < preview.length - 1)
                  const Divider(
                    height: 1,
                    indent: 58,
                    endIndent: 14,
                    color: Color(0xFFE2E8F0),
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
      return (icon: Icons.verified_user_rounded, color: const Color(0xFF4F46E5));
    }
    if (hay.contains('material') || hay.contains('stok') || hay.contains('gudang')) {
      return (icon: Icons.inventory_2_rounded, color: const Color(0xFFD97706));
    }
    if (hay.contains('survei')) {
      return (icon: Icons.location_on_rounded, color: const Color(0xFF0284C7));
    }
    if (hay.contains('keuangan') || hay.contains('anggaran') || hay.contains('transaksi')) {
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
    final isSystemAdmin = AppServices.isInitialized &&
        (AppServices.instance.currentUserNotifier.value?.role.trim().toLowerCase() ?? '') == 'admin';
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
                      color: Colors.white,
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
          color: const Color(0xFFF8FAFC),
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
    final slide = Tween<Offset>(
      begin: const Offset(0, 1),
      end: Offset.zero,
    ).animate(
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
      child: SlideTransition(
        position: slide,
        child: child,
      ),
    );
  }
}

