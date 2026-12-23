import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/access_control.dart';
import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/app_motion.dart';
import '../../../dashboard/presentation/widgets/dashboard_bottom_nav.dart';
import '../../../equipments/presentation/pages/equipments_page.dart';
import '../../../finance/presentation/pages/finance_page.dart';
import '../../../invoices/presentation/pages/invoices_page.dart';
import '../../../material_requests/presentation/pages/material_requests_page.dart';
import '../../../projects/presentation/pages/projects_page.dart';
import '../../../surveys/presentation/pages/survey_approvals_page.dart';
import '../../../surveys/presentation/pages/surveys_page.dart';
import '../../domain/entities/notification_entity.dart';
import '../../domain/repositories/notification_repository_contract.dart';
import '../../domain/use_cases/get_notifications_use_case.dart';
import '../../domain/use_cases/mark_all_notifications_read_use_case.dart';
import '../../domain/use_cases/mark_notification_read_use_case.dart';
import '../blocs/notifications_bloc.dart';
import '../blocs/notifications_state.dart';

class NotificationsBody extends StatefulWidget {
  final ValueChanged<int>? onUnreadCountChanged;
  final NotificationRepositoryContract repository;
  final ValueListenable<int>? refreshSignal;
  final int staggerEpoch;
  final GlobalKey? headerTourKey;

  const NotificationsBody({
    super.key,
    required this.repository,
    this.onUnreadCountChanged,
    this.refreshSignal,
    this.staggerEpoch = 0,
    this.headerTourKey,
  });

  @override
  State<NotificationsBody> createState() => _NotificationsBodyState();
}

class _NotificationsBodyState extends State<NotificationsBody> {
  late final NotificationsBloc _bloc;
  int _localEpoch = 0;

  @override
  void initState() {
    super.initState();
    final repository = widget.repository;
    _bloc = NotificationsBloc(
      getNotificationsUseCase: GetNotificationsUseCase(repository),
      markNotificationReadUseCase: MarkNotificationReadUseCase(repository),
      markAllNotificationsReadUseCase: MarkAllNotificationsReadUseCase(
        repository,
      ),
    );
    widget.refreshSignal?.addListener(_onExternalRefresh);
    unawaited(_load());
  }

  @override
  void didUpdateWidget(covariant NotificationsBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshSignal != widget.refreshSignal) {
      oldWidget.refreshSignal?.removeListener(_onExternalRefresh);
      widget.refreshSignal?.addListener(_onExternalRefresh);
    }
  }

  @override
  void dispose() {
    widget.refreshSignal?.removeListener(_onExternalRefresh);
    unawaited(_bloc.close());
    super.dispose();
  }

  void _onExternalRefresh() {
    unawaited(_load(silent: _bloc.state.items.isNotEmpty));
  }

  Future<void> _load({bool silent = false}) async {
    if (!mounted || _bloc.isClosed) return;
    await _bloc.load(silent: silent);
    if (mounted && !silent) {
      setState(() => _localEpoch++);
    }
  }

  Future<void> _markAllRead() {
    return _bloc.markAllAsRead();
  }

  void _showSnack(String message, {required bool isSuccess}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isSuccess ? AppColors.success : AppColors.danger,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
  }

  Future<void> _handleTap(AppNotificationEntity item) async {
    if (!item.isRead) {
      await _bloc.markAsRead(item.id);
    }

    if (!mounted) return;
    switch (item.targetType) {
      case 'project':
        Navigator.pushNamed(context, ProjectsPage.routeName);
      case 'site_survey':
        final canApproveSurvey = AccessControl.canPermission(
          AppPermissions.siteSurveysApprove,
        );
        final isSubmissionNotif =
            item.title.toLowerCase().contains('diajukan') ||
            item.message.toLowerCase().contains('diajukan') ||
            item.message.toLowerCase().contains('direview');
        Navigator.pushNamed(
          context,
          (canApproveSurvey && isSubmissionNotif)
              ? SurveyApprovalsPage.routeName
              : SurveysPage.routeName,
        );
      case 'material_request':
        Navigator.pushNamed(context, MaterialRequestsPage.routeName);
      case 'equipment':
        Navigator.pushNamed(context, EquipmentsPage.routeName);
      case 'finance_transaction':
        Navigator.pushNamed(context, FinancePage.routeName);
      case 'invoice':
        Navigator.pushNamed(context, InvoicesPage.routeName);
    }
  }

  ({IconData icon, Color color, String label}) _visualFor(String? targetType) {
    switch (targetType) {
      case 'project':
        return (
          icon: Icons.apartment_rounded,
          color: AppColors.primary,
          label: 'Proyek',
        );
      case 'site_survey':
        return (
          icon: Icons.fact_check_rounded,
          color: const Color(0xFF0D9488),
          label: 'Survei',
        );
      case 'material_request':
        return (
          icon: Icons.inventory_2_rounded,
          color: AppColors.warning,
          label: 'Material',
        );
      case 'equipment':
        return (
          icon: Icons.construction_rounded,
          color: const Color(0xFFEA580C),
          label: 'Alat Berat',
        );
      case 'finance_transaction':
        return (
          icon: Icons.account_balance_wallet_rounded,
          color: AppColors.success,
          label: 'Keuangan',
        );
      case 'invoice':
        return (
          icon: Icons.receipt_long_rounded,
          color: AppColors.primary,
          label: 'Invoice / Dokumen',
        );
      default:
        return (
          icon: Icons.notifications_rounded,
          color: const Color(0xFF4F46E5),
          label: 'Sistem',
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<NotificationsBloc, NotificationsState>(
      bloc: _bloc,
      listenWhen: (previous, current) =>
          previous.unreadCount != current.unreadCount ||
          previous.completedLoadId != current.completedLoadId ||
          previous.feedbackId != current.feedbackId,
      listener: (context, state) {
        if (state.error == null) {
          widget.onUnreadCountChanged?.call(state.unreadCount);
        }
        if (state.feedbackMessage != null) {
          _showSnack(state.feedbackMessage!, isSuccess: state.feedbackSuccess);
        }
      },
      builder: (context, state) {
        final hasAnyUnread =
            state.unreadCount > 0 || state.items.any((item) => !item.isRead);
        final effectiveEpoch = '${widget.staggerEpoch}_$_localEpoch';

        return ColoredBox(
          color: AppColors.background,
          child: RefreshIndicator(
            color: AppColors.primary,
            onRefresh: _load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: ClampingScrollPhysics(),
              ),
              padding: EdgeInsets.fromLTRB(
                0,
                12,
                0,
                DashboardBottomNavBar.reservedScrollBottomPadding(context),
              ),
              children: [
                Container(
                  key: widget.headerTourKey,
                  child: _NotificationHeaderSection(
                    unreadOnly: state.unreadOnly,
                    unreadCount: state.unreadCount,
                    hasAnyUnread: hasAnyUnread,
                    markingAll: state.markingAll,
                    onSelectFilter: (unreadOnly) {
                      if (state.unreadOnly == unreadOnly) return;
                      setState(() => _localEpoch++);
                      unawaited(_bloc.load(unreadOnly: unreadOnly));
                    },
                    onMarkAllRead: _markAllRead,
                  ),
                ),
                if (state.loading && state.items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.fromLTRB(20, 16, 20, 0),
                    child: AppLoadingSkeleton(itemCount: 4),
                  )
                else if (state.error != null && state.items.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                    child: AppErrorCard(message: state.error!, onRetry: _load),
                  )
                else if (state.items.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 72,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: const BoxDecoration(
                            color: AppColors.primarySoft,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.notifications_none_rounded,
                            size: 28,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          state.unreadOnly
                              ? 'Semua notifikasi sudah dibaca'
                              : 'Belum ada notifikasi',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          state.unreadOnly
                              ? 'Tidak ada pemberitahuan baru yang menunggu dibaca.'
                              : 'Aktivitas proyek dan persetujuan akan tampil di sini.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  for (var i = 0; i < state.items.length; i++) ...[
                    _CleanNotificationRow(
                      item: state.items[i],
                      index: i,
                      staggerEpoch: effectiveEpoch,
                      visual: _visualFor(state.items[i].targetType),
                      onTap: () => _handleTap(state.items[i]),
                    ),
                    if (i < state.items.length - 1)
                      const Divider(
                        height: 1,
                        thickness: 1,
                        indent: 78,
                        endIndent: 20,
                        color: AppColors.border,
                      ),
                  ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _NotificationHeaderSection extends StatelessWidget {
  final bool unreadOnly;
  final int unreadCount;
  final bool hasAnyUnread;
  final bool markingAll;
  final ValueChanged<bool> onSelectFilter;
  final VoidCallback onMarkAllRead;

  const _NotificationHeaderSection({
    required this.unreadOnly,
    required this.unreadCount,
    required this.hasAnyUnread,
    required this.markingAll,
    required this.onSelectFilter,
    required this.onMarkAllRead,
  });

  @override
  Widget build(BuildContext context) {
    final unreadTabLabel = unreadCount > 0
        ? 'Belum Dibaca ($unreadCount)'
        : 'Belum Dibaca';

    return ColoredBox(
      color: AppColors.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _NotificationPillTab(
                          label: 'Semua',
                          selected: !unreadOnly,
                          onTap: () => onSelectFilter(false),
                        ),
                        const SizedBox(width: 8),
                        _NotificationPillTab(
                          label: unreadTabLabel,
                          selected: unreadOnly,
                          onTap: () => onSelectFilter(true),
                        ),
                      ],
                    ),
                  ),
                ),
                if (hasAnyUnread) ...[
                  const SizedBox(width: 8),
                  SpringPressButton(
                    borderRadius: BorderRadius.circular(10),
                    enabled: !markingAll,
                    onTap: onMarkAllRead,
                    child: Padding(
                      key: const Key('notifications_mark_all_read_button'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      child: markingAll
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.primary,
                              ),
                            )
                          : const Text(
                              'Tandai dibaca',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const Divider(height: 1, thickness: 1, color: AppColors.border),
        ],
      ),
    );
  }
}

class _NotificationPillTab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _NotificationPillTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SpringPressButton(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppMotion.resolveDuration(
          context,
          const Duration(milliseconds: 180),
        ),
        curve: AppMotion.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.primarySoft : AppColors.tileNeutral,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? AppColors.primary.withValues(alpha: 0.25)
                : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? AppColors.primary : AppColors.muted,
          ),
        ),
      ),
    );
  }
}

class _CleanNotificationRow extends StatelessWidget {
  final AppNotificationEntity item;
  final int index;
  final Object staggerEpoch;
  final ({IconData icon, Color color, String label}) visual;
  final VoidCallback onTap;

  const _CleanNotificationRow({
    required this.item,
    required this.index,
    required this.staggerEpoch,
    required this.visual,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final unread = !item.isRead;

    return StaggeredEntrance(
      index: index,
      triggerKey: staggerEpoch,
      child: SpringPressButton(
        borderRadius: BorderRadius.zero,
        onTap: onTap,
        child: ColoredBox(
          color: unread
              ? AppColors.primarySoft.withValues(alpha: 0.45)
              : AppColors.surface,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 13,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: unread
                        ? AppColors.primarySoft
                        : visual.color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    visual.icon,
                    size: 22,
                    color: unread ? AppColors.primary : visual.color,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          if (unread) ...[
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: AppColors.primary,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 7),
                          ],
                          Expanded(
                            child: Text(
                              item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: unread
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: AppColors.ink,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            item.timeAgo,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppColors.subtle,
                            ),
                          ),
                        ],
                      ),
                      if (item.message.trim().isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          item.message,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.muted,
                            height: 1.35,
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
      ),
    );
  }
}
