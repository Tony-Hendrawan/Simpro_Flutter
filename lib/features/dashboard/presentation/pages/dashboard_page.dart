import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/di/app_services.dart';
import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/app_formatters.dart';
import '../../../../core/ui/app_motion.dart';
import '../../../authentication/domain/entities/authentication.dart';
import '../../../notifications/data/repositories/notification_repository.dart';
import '../../../notifications/domain/repositories/notification_repository_contract.dart';
import '../../../notifications/presentation/pages/notifications_body.dart';
import '../../../profile/presentation/pages/profile_page.dart';
import '../../data/repositories/dashboard_repository_impl.dart';
import '../../domain/use_cases/get_dashboard_use_case.dart';
import '../blocs/dashboard_bloc.dart';
import '../blocs/dashboard_event.dart';
import '../blocs/dashboard_state.dart';
import '../widgets/dashboard_bottom_nav.dart';
import '../widgets/dashboard_role_sections.dart';
import '../widgets/dashboard_widgets.dart';

class DashboardPage extends StatefulWidget {
  final DashboardBloc? dashboardBloc;
  final Authentication? userOverride;
  final DateTime? currentDateOverride;
  final NotificationRepositoryContract? notificationRepositoryOverride;

  const DashboardPage({
    super.key,
    this.dashboardBloc,
    this.userOverride,
    this.currentDateOverride,
    this.notificationRepositoryOverride,
  });

  static const String routeName = '/dashboard';

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage>
    with WidgetsBindingObserver {
  int _selectedIndex = 0;
  int _previousIndex = 0;
  int? _notificationsUnreadCount;
  late final DashboardBloc _dashboardBloc;
  late final NotificationRepositoryContract _notificationRepository;
  late final bool _ownsBloc;
  ValueNotifier<Authentication?>? _fallbackUserNotifier;
  final ValueNotifier<int> _notificationsRefreshSignal = ValueNotifier<int>(0);
  final ScrollController _homeScrollController = ScrollController();
  final Map<int, int> _tabEpochs = <int, int>{0: 0, 1: 0, 2: 0, 3: 0};
  Timer? _backgroundSyncTimer;

  static const List<String> _tabTitles = [
    'Beranda',
    'Modul Layanan',
    'Notifikasi',
    'Profil & Akun',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _notificationRepository =
        widget.notificationRepositoryOverride ?? NotificationRepository();
    _ownsBloc = widget.dashboardBloc == null;
    if (widget.dashboardBloc != null) {
      _dashboardBloc = widget.dashboardBloc!;
    } else {
      final repo = DashboardRepositoryImpl();
      _dashboardBloc = DashboardBloc(
        getDashboardUseCase: GetDashboardUseCase(repo),
      )..add(const DashboardLoadRequested());
      _backgroundSyncTimer = Timer.periodic(
        const Duration(seconds: 30),
        (_) => _silentBackgroundSync(),
      );
    }

    if (AppServices.isInitialized) {
      unawaited(AppServices.instance.authRepository.refreshProfile());
      AppServices.instance.syncTickNotifier.addListener(_onOutboxSynced);
    } else {
      _fallbackUserNotifier = ValueNotifier<Authentication?>(
        widget.userOverride,
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _silentBackgroundSync();
    }
  }

  void _silentBackgroundSync() {
    if (!mounted) return;
    if (AppServices.isInitialized) {
      unawaited(AppServices.instance.authRepository.refreshProfile());
      unawaited(AppServices.instance.outbox.flushPending());
    }
    _dashboardBloc.add(const DashboardSilentRefreshRequested());
  }

  void _onOutboxSynced() {
    if (!mounted) return;
    _dashboardBloc.add(const DashboardSilentRefreshRequested());
  }

  void _switchTab(int index) {
    if (_selectedIndex == index) {
      if (index == 0 && _homeScrollController.hasClients) {
        unawaited(
          _homeScrollController.animateTo(
            0,
            duration: AppMotion.resolveDuration(
              context,
              const Duration(milliseconds: 280),
            ),
            curve: AppMotion.easeOut,
          ),
        );
      } else if (index == 2) {
        _notificationsRefreshSignal.value++;
      }
      return;
    }
    setState(() {
      _previousIndex = _selectedIndex;
      _selectedIndex = index;
      _tabEpochs[index] = (_tabEpochs[index] ?? 0) + 1;
    });
    if (index == 2) {
      _notificationsRefreshSignal.value++;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _backgroundSyncTimer?.cancel();
    if (AppServices.isInitialized) {
      AppServices.instance.syncTickNotifier.removeListener(_onOutboxSynced);
    }
    _notificationsRefreshSignal.dispose();
    _homeScrollController.dispose();
    _fallbackUserNotifier?.dispose();
    if (_ownsBloc) {
      _dashboardBloc.close();
    }
    super.dispose();
  }

  Future<void> _refreshAll() async {
    if (AppServices.isInitialized) {
      await AppServices.instance.authRepository.refreshProfile();
      unawaited(AppServices.instance.outbox.flushPending());
    }
    if (!mounted || _dashboardBloc.isClosed) return;
    final nextDone = _dashboardBloc.stream
        .firstWhere((s) => s is DashboardSuccess || s is DashboardFailure)
        .timeout(const Duration(seconds: 12));
    _dashboardBloc.add(const DashboardLoadRequested());
    try {
      await nextDone;
    } catch (_) {
      // Hentikan indikator refresh secara aman bila timeout atau stream ditutup.
    }
    if (mounted) {
      setState(() {
        _tabEpochs[0] = (_tabEpochs[0] ?? 0) + 1;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final userNotifier = widget.userOverride != null
        ? (_fallbackUserNotifier ??= ValueNotifier<Authentication?>(
            widget.userOverride,
          ))
        : (AppServices.isInitialized
              ? AppServices.instance.currentUserNotifier
              : (_fallbackUserNotifier ??= ValueNotifier<Authentication?>(
                  null,
                )));

    return BlocProvider.value(
      value: _dashboardBloc,
      child: ValueListenableBuilder<Authentication?>(
        valueListenable: userNotifier,
        builder: (context, user, _) {
          final activeUser = widget.userOverride ?? user;
          final state = context.watch<DashboardBloc>().state;
          final summaryUnread = state is DashboardSuccess
              ? state.summary.unreadNotificationsCount
              : 0;
          final effectiveUnread = _notificationsUnreadCount ?? summaryUnread;
          return PopScope(
            canPop: _selectedIndex == 0,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop && _selectedIndex != 0) {
                _switchTab(0);
              }
            },
            child: Scaffold(
              extendBody: false,
              backgroundColor: AppColors.background,
              appBar: _selectedIndex == 0
                  ? null
                  : AppBar(
                      backgroundColor: AppColors.surface,
                      elevation: 0,
                      surfaceTintColor: Colors.transparent,
                      automaticallyImplyLeading: false,
                      titleSpacing: 4,
                      leading: IconButton(
                        key: const Key('dashboard_tab_back_button'),
                        tooltip: 'Kembali ke Beranda',
                        onPressed: () => _switchTab(0),
                        icon: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: AppColors.tileNeutral,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.arrow_back_ios_new_rounded,
                            color: AppColors.ink,
                            size: 16,
                          ),
                        ),
                      ),
                      title: Text(
                        _tabTitles[_selectedIndex],
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                      actions: _selectedIndex == 1
                          ? [
                              Padding(
                                padding: const EdgeInsets.only(right: 12),
                                child: Builder(
                                  builder: (searchCtx) => SpringPressButton(
                                    borderRadius: BorderRadius.circular(10),
                                    onTap: () => showModulesSearchPopup(
                                      searchCtx,
                                      user: activeUser,
                                    ),
                                    child: Tooltip(
                                      message: 'Cari modul layanan',
                                      child: Container(
                                        key: const Key(
                                          'modules_appbar_search_button',
                                        ),
                                        width: 36,
                                        height: 36,
                                        decoration: BoxDecoration(
                                          color: AppColors.tileNeutral,
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                          border: Border.all(
                                            color: AppColors.border,
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.search_rounded,
                                          size: 19,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ]
                          : null,
                      bottom: PreferredSize(
                        preferredSize: const Size.fromHeight(1),
                        child: Container(
                          color: AppColors.border,
                          height: 1,
                        ),
                      ),
                    ),
              body: Column(
                children: [

                  Expanded(
                    child: _AnimatedTabStack(
                      currentIndex: _selectedIndex,
                      previousIndex: _previousIndex,
                      children: [
                        _buildDashboardTab(activeUser, effectiveUnread),
                        ModulesDirectoryBody(
                          user: activeUser,
                          staggerEpoch: _tabEpochs[1] ?? 0,
                        ),
                        NotificationsBody(
                          repository: _notificationRepository,
                          refreshSignal: _notificationsRefreshSignal,
                          staggerEpoch: _tabEpochs[2] ?? 0,
                          onUnreadCountChanged: (c) {
                            if (_notificationsUnreadCount != c && mounted) {
                              setState(() => _notificationsUnreadCount = c);
                              _dashboardBloc.add(
                                const DashboardSilentRefreshRequested(),
                              );
                            }
                          },
                        ),
                        const ProfileBody(),
                      ],
                    ),
                  ),
                ],
              ),
              bottomNavigationBar: AppServices.isInitialized
                  ? StreamBuilder<({int active, int failed})>(
                      stream: AppServices.instance.outbox.watchCounts(),
                      initialData: (active: 0, failed: 0),
                      builder: (context, snapshot) {
                        final counts = snapshot.data ?? (active: 0, failed: 0);
                        return DashboardBottomNavBar(
                          currentIndex: _selectedIndex,
                          unreadNotifications: effectiveUnread,
                          offlineQueueCount: counts.active + counts.failed,
                          onTap: _switchTab,
                        );
                      },
                    )
                  : DashboardBottomNavBar(
                      currentIndex: _selectedIndex,
                      unreadNotifications: effectiveUnread,
                      onTap: _switchTab,
                    ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildDashboardTab(Authentication? user, int effectiveUnread) {
    final topPadding = MediaQuery.paddingOf(context).top;
    final homeEpoch = _tabEpochs[0] ?? 0;

    return ColoredBox(
      color: AppColors.background,
      child: Column(
        children: [
          Expanded(
            child: RefreshIndicator(
              color: AppColors.primary,
              edgeOffset: topPadding + 62,
              onRefresh: _refreshAll,
              child: BlocBuilder<DashboardBloc, DashboardState>(
                builder: (context, state) {
                  final summary = state is DashboardSuccess
                      ? state.summary
                      : null;
                  final isInitialLoading =
                      state is DashboardLoading && summary == null;
                  final todayText = AppFormatters.dateFullWithDay(
                    widget.currentDateOverride ?? DateTime.now(),
                  );

                  return CustomScrollView(
                    controller: _homeScrollController,
                    physics: const AlwaysScrollableScrollPhysics(
                      parent: TopStretchBottomClampPhysics(),
                    ),
                    slivers: [
                      _buildStretchyHeaderSliver(
                        user: user,
                        todayText: todayText,
                        unreadCount: effectiveUnread,
                        onSearchTap: (anchorCtx) =>
                            showDashboardHomeSearchSheet(
                              anchorCtx,
                              user: user,
                              summary: summary,
                            ),
                        onNotificationTap: () => _switchTab(2),
                      ),
                      SliverToBoxAdapter(
                        child: AnimatedSwitcher(
                          duration: AppMotion.resolveDuration(
                            context,
                            AppMotion.popupDuration,
                          ),
                          switchInCurve: AppMotion.easeOut,
                          switchOutCurve: AppMotion.easeOut,
                          child: isInitialLoading
                              ? Padding(
                                  key: const ValueKey('dashboard_skeleton'),
                                  padding: EdgeInsets.fromLTRB(
                                    16,
                                    14,
                                    16,
                                    DashboardBottomNavBar
                                        .reservedScrollBottomPadding(context),
                                  ),
                                  child: const DashboardSkeletonView(),
                                )
                              : Column(
                                  key: ValueKey('dashboard_content_$homeEpoch'),
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    const SizedBox(height: 14),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                      ),
                                      child: StaggeredEntrance(
                                        index: 0,
                                        triggerKey: homeEpoch,
                                        child: DashboardFloatingSummaryBar(
                                          user: user,
                                          summary: summary,
                                          loading: state is DashboardLoading,
                                          errorMessage: state is DashboardFailure
                                              ? state.message
                                              : null,
                                          onRetry: _refreshAll,
                                        ),
                                      ),
                                    ),
                                    if (summary != null &&
                                        summary.isFromCache &&
                                        !(state is DashboardSuccess &&
                                            state.isRefreshing))
                                      Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                          16,
                                          10,
                                          16,
                                          0,
                                        ),
                                        child: StaggeredEntrance(
                                          index: 1,
                                          triggerKey: homeEpoch,
                                          child: DashboardApiCacheBanner(
                                            summary: summary,
                                            onRetry: _refreshAll,
                                          ),
                                        ),
                                      ),
                                    const SizedBox(height: 10),
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        16,
                                        0,
                                        16,
                                        0,
                                      ),
                                      child: StaggeredEntrance(
                                        index: 2,
                                        triggerKey: homeEpoch,
                                        child: DashboardAccessiblePagesScaffold(
                                          user: user,
                                          summary: summary,
                                        ),
                                      ),
                                    ),
                                    if (summary != null) ...[
                                      const SizedBox(height: 10),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                        ),
                                        child: StaggeredEntrance(
                                          index: 3,
                                          triggerKey: homeEpoch,
                                          child: DashboardDynamicPromoStrip(
                                            summary: summary,
                                          ),
                                        ),
                                      ),
                                      if (summary.cap('can_view_projects') &&
                                          summary.projectProgress.isNotEmpty) ...[
                                        const SizedBox(height: 14),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 16,
                                          ),
                                          child: StaggeredEntrance(
                                            index: 4,
                                            triggerKey: homeEpoch,
                                            child:
                                                DashboardHorizontalProjectsStrip(
                                                  projects:
                                                      summary.projectProgress,
                                                ),
                                          ),
                                        ),
                                      ],
                                      const SizedBox(height: 18),
                                      Padding(
                                        padding: EdgeInsets.fromLTRB(
                                          16,
                                          0,
                                          16,
                                          DashboardBottomNavBar
                                              .reservedScrollBottomPadding(
                                                context,
                                              ),
                                        ),
                                        child: DashboardSimpleInsightsSection(
                                          summary: summary,
                                          staggerEpoch: homeEpoch,
                                        ),
                                      ),
                                    ] else
                                      SizedBox(
                                        height:
                                            DashboardBottomNavBar
                                                .reservedScrollBottomPadding(
                                                  context,
                                                ),
                                      ),
                                  ],
                                ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
  Widget _buildStretchyHeaderSliver({
    required Authentication? user,
    required String todayText,
    required int unreadCount,
    required ValueChanged<BuildContext> onSearchTap,
    required VoidCallback onNotificationTap,
  }) {
    final displayName = (user?.name.trim().isNotEmpty ?? false)
        ? user!.name
        : ((user?.username.trim().isNotEmpty ?? false)
              ? user!.username
              : 'Pengguna');
    final roleDisplay = formatRoleSentenceCase(
      user?.displayRole ?? 'CV. Arthamas Graha',
    );

    final borderColor = AppColors.primary.withValues(alpha: 0.22);

    return SliverAppBar(
      pinned: true,
      stretch: true,
      automaticallyImplyLeading: false,
      elevation: 0,
      scrolledUnderElevation: 0,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      toolbarHeight: 64,
      expandedHeight: 164,
      titleSpacing: 16,
      title: Row(
        children: [
          Expanded(
            child: Builder(
              builder: (searchCtx) => SpringPressButton(
                borderRadius: BorderRadius.circular(999),
                onTap: () => onSearchTap(searchCtx),
                child: Container(
                  key: const Key('dashboard_home_search'),
                  height: 42,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: borderColor, width: 1),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.search_rounded,
                        size: 20,
                        color: AppColors.primary,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Cari layanan, proyek...',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.muted,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Tooltip(
            message: 'Notifikasi',
            child: SpringPressButton(
              borderRadius: BorderRadius.circular(999),
              onTap: onNotificationTap,
              child: Container(
                key: const Key('dashboard_notif_button'),
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: borderColor, width: 1),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  clipBehavior: Clip.none,
                  children: [
                    SvgPicture.asset(
                      'assets/icons/notifications.svg',
                      width: 20,
                      height: 20,
                      colorFilter: const ColorFilter.mode(
                        AppColors.ink,
                        BlendMode.srcIn,
                      ),
                      placeholderBuilder: (_) => const Icon(
                        Icons.notifications_none_rounded,
                        size: 20,
                        color: AppColors.ink,
                      ),
                    ),
                    if (unreadCount > 0)
                      Positioned(
                        right: 4,
                        top: 4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4.5,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.danger,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: Colors.white,
                              width: 1.2,
                            ),
                          ),
                          constraints: const BoxConstraints(minWidth: 16),
                          child: Text(
                            unreadCount > 99 ? '99+' : '$unreadCount',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 8.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      flexibleSpace: LayoutBuilder(
        builder: (context, constraints) {
          final topInset = MediaQuery.paddingOf(context).top;
          final minH = topInset + 64;
          final maxH = topInset + 164;
          final t = ((constraints.biggest.height - minH) / (maxH - minH))
              .clamp(0.0, 1.0);
          final collapseT = 1.0 - t;
          final textOpacity = ((t - 0.35) / 0.65).clamp(0.0, 1.0);
          final headerRadius = const BorderRadius.vertical(
            bottom: Radius.circular(24),
          );

          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: collapseT > 0.55
                ? SystemUiOverlayStyle.dark
                : SystemUiOverlayStyle.light,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: headerRadius,
                boxShadow: collapseT > 0.05
                    ? [
                        BoxShadow(
                          color: const Color(0xFF0F172A).withValues(
                            alpha: 0.06 * collapseT,
                          ),
                          blurRadius: 12,
                          offset: const Offset(0, 3),
                        ),
                      ]
                    : null,
              ),
              child: ClipRRect(
                borderRadius: headerRadius,
                child: FlexibleSpaceBar(
                  collapseMode: CollapseMode.parallax,
                  stretchModes: const [StretchMode.zoomBackground],
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      Opacity(
                        opacity: t.clamp(0.0, 1.0),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.asset(
                              'assets/images/dashboard_backdrop.jpg',
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) =>
                                  const ColoredBox(color: Color(0xFF1E3A8A)),
                            ),
                            DecoratedBox(
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.20),
                              ),
                            ),
                            const DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  stops: [0.0, 0.48, 1.0],
                                  colors: [
                                    Colors.transparent,
                                    Color(0x26000000),
                                    Color(0x94000000),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      ColoredBox(
                        color: Colors.white.withValues(alpha: collapseT),
                      ),
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 18,
                        child: Opacity(
                          opacity: textOpacity,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                  letterSpacing: -0.3,
                                  shadows: [
                                    Shadow(
                                      color: Color(0x88000000),
                                      blurRadius: 8,
                                      offset: Offset(0, 1),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '$roleDisplay · $todayText',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white.withValues(alpha: 0.96),
                                  shadows: const [
                                    Shadow(
                                      color: Color(0x88000000),
                                      blurRadius: 6,
                                      offset: Offset(0, 1),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (collapseT > 0.02)
                        IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: headerRadius,
                              border: Border.all(
                                color: AppColors.border.withValues(
                                  alpha: 0.9 * collapseT,
                                ),
                                width: 1,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Pergantian tab halus (Fade + Slide terarah) sambil mempertahankan state tiap tab.
class _AnimatedTabStack extends StatefulWidget {
  final int currentIndex;
  final int previousIndex;
  final List<Widget> children;

  const _AnimatedTabStack({
    required this.currentIndex,
    required this.previousIndex,
    required this.children,
  });

  @override
  State<_AnimatedTabStack> createState() => _AnimatedTabStackState();
}

class _AnimatedTabStackState extends State<_AnimatedTabStack>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _curved;
  late final Animation<double> _exitOpacity;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 120),
      value: 1.0,
    );
    _curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _exitOpacity = Tween<double>(begin: 1.0, end: 0.0).animate(_curved);
  }

  @override
  void didUpdateWidget(covariant _AnimatedTabStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.currentIndex != oldWidget.currentIndex) {
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _curved.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isTransitioning =
        _controller.isAnimating &&
        widget.previousIndex != widget.currentIndex;

    return Stack(
      fit: StackFit.expand,
      children: List.generate(widget.children.length, (i) {
        final isActive = i == widget.currentIndex;
        final isExiting = isTransitioning && i == widget.previousIndex;
        if (!isActive && !isExiting) {
          return Offstage(
            offstage: true,
            child: TickerMode(
              enabled: false,
              child: widget.children[i],
            ),
          );
        }

        final boundedChild = RepaintBoundary(child: widget.children[i]);
        if (isExiting) {
          return IgnorePointer(
            child: FadeTransition(
              opacity: _exitOpacity,
              child: boundedChild,
            ),
          );
        }

        if (!isTransitioning) return boundedChild;

        return FadeTransition(
          opacity: _curved,
          child: boundedChild,
        );
      }),
    );
  }
}
