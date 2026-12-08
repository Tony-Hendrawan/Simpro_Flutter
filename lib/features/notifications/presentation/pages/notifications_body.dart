import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/access_control.dart';
import '../../../../core/ui/app_components.dart';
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

  const NotificationsBody({
    super.key,
    required this.repository,
    this.onUnreadCountChanged,
    this.refreshSignal,
  });

  @override
  State<NotificationsBody> createState() => _NotificationsBodyState();
}

class _NotificationsBodyState extends State<NotificationsBody> {
  late final NotificationsBloc _bloc;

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
  }

  Future<void> _markSingleAsRead(
    AppNotificationEntity item, {
    bool showFeedback = false,
  }) {
    return _bloc.markAsRead(item.id, showFeedback: showFeedback);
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

        return DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFEEF4FD), AppColors.background],
              stops: [0.0, 0.38],
            ),
          ),
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                DashboardBottomNavBar.reservedScrollBottomPadding(context),
              ),
              children: [
                _NotificationToolbarCard(
                  unreadOnly: state.unreadOnly,
                  unreadCount: state.unreadCount,
                  hasAnyUnread: hasAnyUnread,
                  markingAll: state.markingAll,
                  fromCache: state.fromCache,
                  onSelectFilter: (unreadOnly) {
                    if (state.unreadOnly == unreadOnly) return;
                    unawaited(_bloc.load(unreadOnly: unreadOnly));
                  },
                  onMarkAllRead: _markAllRead,
                ),
                const SizedBox(height: 14),
                if (state.loading && state.items.isEmpty)
                  const AppLoadingSkeleton(itemCount: 4)
                else if (state.error != null && state.items.isEmpty)
                  AppErrorCard(message: state.error!, onRetry: _load)
                else if (state.items.isEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 34,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFDCE6F4)),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x0A0F172A),
                          blurRadius: 14,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: const BoxDecoration(
                            color: AppColors.primarySoft,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.notifications_none_rounded,
                            size: 32,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          state.unreadOnly
                              ? 'Semua notifikasi sudah dibaca'
                              : 'Belum ada notifikasi',
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          state.unreadOnly
                              ? 'Tidak ada pemberitahuan baru yang menunggu dibaca.'
                              : 'Aktivitas proyek dan persetujuan akan tampil di sini.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  for (var i = 0; i < state.items.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _ModernNotificationCard(
                        item: state.items[i],
                        visual: _visualFor(state.items[i].targetType),
                        isMarking: state.markingIds.contains(state.items[i].id),
                        onTap: () => _handleTap(state.items[i]),
                        onMarkRead: () => _markSingleAsRead(
                          state.items[i],
                          showFeedback: true,
                        ),
                      ),
                    ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _NotificationToolbarCard extends StatelessWidget {
  final bool unreadOnly;
  final int unreadCount;
  final bool hasAnyUnread;
  final bool markingAll;
  final bool fromCache;
  final ValueChanged<bool> onSelectFilter;
  final VoidCallback onMarkAllRead;

  const _NotificationToolbarCard({
    required this.unreadOnly,
    required this.unreadCount,
    required this.hasAnyUnread,
    required this.markingAll,
    required this.fromCache,
    required this.onSelectFilter,
    required this.onMarkAllRead,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFDCE6F4)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A0F172A),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _FilterSegmentChip(
                      label: 'Semua',
                      selected: !unreadOnly,
                      onTap: () => onSelectFilter(false),
                    ),
                    _FilterSegmentChip(
                      label: unreadCount > 0
                          ? 'Belum Dibaca ($unreadCount)'
                          : 'Belum Dibaca',
                      selected: unreadOnly,
                      onTap: () => onSelectFilter(true),
                    ),
                  ],
                ),
              ),
              if (fromCache) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.warningSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'Offline',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.warning,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(
                  hasAnyUnread
                      ? Icons.mark_chat_unread_outlined
                      : Icons.mark_email_read_outlined,
                  size: 16,
                  color: hasAnyUnread ? AppColors.primary : AppColors.success,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    hasAnyUnread
                        ? '$unreadCount notifikasi belum dibaca'
                        : 'Seluruh notifikasi sudah terbaca',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.muted,
                    ),
                  ),
                ),
                TextButton.icon(
                  key: const Key('notifications_mark_all_read_button'),
                  onPressed: (hasAnyUnread && !markingAll)
                      ? onMarkAllRead
                      : null,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: markingAll
                      ? const SizedBox(
                          width: 13,
                          height: 13,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.done_all_rounded, size: 15),
                  label: const Text(
                    'Tandai Semua',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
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
}

class _FilterSegmentChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterSegmentChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.primary : const Color(0xFFF1F5F9),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : AppColors.muted,
            ),
          ),
        ),
      ),
    );
  }
}

class _ModernNotificationCard extends StatelessWidget {
  final AppNotificationEntity item;
  final ({IconData icon, Color color, String label}) visual;
  final bool isMarking;
  final VoidCallback onTap;
  final VoidCallback onMarkRead;

  const _ModernNotificationCard({
    required this.item,
    required this.visual,
    required this.isMarking,
    required this.onTap,
    required this.onMarkRead,
  });

  @override
  Widget build(BuildContext context) {
    final unread = !item.isRead;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: unread ? const Color(0xFFF5F9FF) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: unread ? const Color(0xFFBFDBFE) : const Color(0xFFE2E8F0),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x080F172A),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: visual.color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(visual.icon, size: 20, color: visual.color),
                    ),
                    if (unread)
                      Positioned(
                        right: -2,
                        top: -2,
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 1.5),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: visual.color.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              visual.label,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: visual.color,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Text(
                            item.timeAgo,
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: AppColors.subtle,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        item.title,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: unread
                              ? FontWeight.w700
                              : FontWeight.w600,
                          color: AppColors.ink,
                        ),
                      ),
                      if (item.message.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          item.message,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.muted,
                            height: 1.4,
                          ),
                        ),
                      ],
                      if (unread) ...[
                        const SizedBox(height: 10),
                        Align(
                          alignment: Alignment.centerRight,
                          child: OutlinedButton.icon(
                            key: Key('mark_read_item_${item.id}'),
                            onPressed: isMarking ? null : onMarkRead,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.primary,
                              backgroundColor: Colors.white,
                              side: const BorderSide(color: Color(0xFFBFDBFE)),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                            ),
                            icon: isMarking
                                ? const SizedBox(
                                    width: 12,
                                    height: 12,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 1.8,
                                    ),
                                  )
                                : const Icon(Icons.check_rounded, size: 14),
                            label: const Text(
                              'Tandai dibaca',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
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
