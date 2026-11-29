import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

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
import '../../data/repositories/notification_repository.dart';
import '../../domain/entities/notification_entity.dart';

class NotificationsBody extends StatefulWidget {
  final ValueChanged<int>? onUnreadCountChanged;
  final NotificationRepository? repository;
  final ValueListenable<int>? refreshSignal;

  const NotificationsBody({
    super.key,
    this.onUnreadCountChanged,
    this.repository,
    this.refreshSignal,
  });

  @override
  State<NotificationsBody> createState() => _NotificationsBodyState();
}

class _NotificationsBodyState extends State<NotificationsBody> {
  late final NotificationRepository _repo;
  bool _unreadOnly = false;
  bool _loading = true;
  bool _markingAll = false;
  final Set<String> _markingIds = <String>{};
  String? _error;
  List<AppNotificationEntity> _items = const [];
  int _unreadCount = 0;
  bool _fromCache = false;
  int _loadSeq = 0;

  @override
  void initState() {
    super.initState();
    _repo = widget.repository ?? NotificationRepository();
    widget.refreshSignal?.addListener(_onExternalRefresh);
    _load();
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
    super.dispose();
  }

  void _onExternalRefresh() {
    _load(silent: _items.isNotEmpty);
  }

  Future<void> _load({bool silent = false}) async {
    final seq = ++_loadSeq;
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final res = await _repo.fetchNotifications(unreadOnly: _unreadOnly);
      if (!mounted || seq != _loadSeq) return;
      setState(() {
        _items = res.items;
        _unreadCount = res.unreadCount;
        _fromCache = res.fromCache;
        _loading = false;
        _error = null;
      });
      widget.onUnreadCountChanged?.call(res.unreadCount);
    } catch (e) {
      if (!mounted || seq != _loadSeq) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<bool> _markSingleAsRead(
    AppNotificationEntity item, {
    bool showFeedback = false,
  }) async {
    if (item.isRead || _markingIds.contains(item.id)) return true;

    final previousItems = _items;
    final previousUnread = _unreadCount;
    final nextUnread = (previousUnread - 1).clamp(0, 9999);

    setState(() {
      _markingIds.add(item.id);
      _items = _items
          .map((e) => e.id == item.id ? e.copyWith(isRead: true) : e)
          .toList();
      _unreadCount = nextUnread;
    });
    widget.onUnreadCountChanged?.call(nextUnread);

    try {
      final serverUnread = await _repo.markAsRead(item.id);
      if (!mounted) return true;
      final effectiveUnread = serverUnread ?? nextUnread;
      setState(() {
        _markingIds.remove(item.id);
        _unreadCount = effectiveUnread;
        if (_unreadOnly) {
          _items = _items.where((e) => e.id != item.id).toList();
        }
      });
      widget.onUnreadCountChanged?.call(effectiveUnread);
      if (showFeedback) {
        _showSnack('Notifikasi ditandai sudah dibaca.', isSuccess: true);
      }
      return true;
    } catch (e) {
      if (!mounted) return false;
      setState(() {
        _markingIds.remove(item.id);
        _items = previousItems;
        _unreadCount = previousUnread;
      });
      widget.onUnreadCountChanged?.call(previousUnread);
      _showSnack(e.toString(), isSuccess: false);
      return false;
    }
  }

  Future<void> _markAllRead() async {
    if (_markingAll) return;
    final hasAnyUnread = _unreadCount > 0 || _items.any((i) => !i.isRead);
    if (!hasAnyUnread) return;

    final previousItems = _items;
    final previousUnread = _unreadCount;

    setState(() {
      _markingAll = true;
      _items = _unreadOnly
          ? const []
          : _items.map((e) => e.copyWith(isRead: true)).toList();
      _unreadCount = 0;
    });
    widget.onUnreadCountChanged?.call(0);

    try {
      final serverUnread = await _repo.markAllAsRead();
      if (!mounted) return;
      setState(() {
        _markingAll = false;
        _unreadCount = serverUnread;
      });
      widget.onUnreadCountChanged?.call(serverUnread);
      _showSnack('Semua notifikasi telah ditandai dibaca.', isSuccess: true);
      await _load(silent: true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _markingAll = false;
        _items = previousItems;
        _unreadCount = previousUnread;
      });
      widget.onUnreadCountChanged?.call(previousUnread);
      _showSnack(e.toString(), isSuccess: false);
    }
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
      await _markSingleAsRead(item);
    }

    if (!mounted) return;
    switch (item.targetType) {
      case 'project':
        Navigator.pushNamed(context, ProjectsPage.routeName);
      case 'site_survey':
        final canApproveSurvey =
            AccessControl.canPermission(AppPermissions.siteSurveysApprove);
        final isSubmissionNotif = item.title.toLowerCase().contains('diajukan') ||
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
    final hasAnyUnread = _unreadCount > 0 || _items.any((i) => !i.isRead);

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
              unreadOnly: _unreadOnly,
              unreadCount: _unreadCount,
              hasAnyUnread: hasAnyUnread,
              markingAll: _markingAll,
              fromCache: _fromCache,
              onSelectFilter: (unreadOnly) {
                if (_unreadOnly == unreadOnly) return;
                setState(() => _unreadOnly = unreadOnly);
                _load();
              },
              onMarkAllRead: _markAllRead,
            ),
            const SizedBox(height: 14),
            if (_loading && _items.isEmpty)
              const AppLoadingSkeleton(itemCount: 4)
            else if (_error != null && _items.isEmpty)
              AppErrorCard(message: _error!, onRetry: _load)
            else if (_items.isEmpty)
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
                      _unreadOnly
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
                      _unreadOnly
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
              for (var i = 0; i < _items.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _ModernNotificationCard(
                    item: _items[i],
                    visual: _visualFor(_items[i].targetType),
                    isMarking: _markingIds.contains(_items[i].id),
                    onTap: () => _handleTap(_items[i]),
                    onMarkRead: () =>
                        _markSingleAsRead(_items[i], showFeedback: true),
                  ),
                ),
          ],
        ),
      ),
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
                      label: unreadCount > 0 ? 'Belum Dibaca ($unreadCount)' : 'Belum Dibaca',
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
                  onPressed: (hasAnyUnread && !markingAll) ? onMarkAllRead : null,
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
                          fontWeight: unread ? FontWeight.w700 : FontWeight.w600,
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
