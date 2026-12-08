import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/di/app_services.dart';
import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/app_formatters.dart';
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
      if (index == 2) {
        _notificationsRefreshSignal.value++;
      }
      return;
    }
    setState(() {
      _previousIndex = _selectedIndex;
      _selectedIndex = index;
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
              extendBody: true,
              backgroundColor: AppColors.background,
              appBar: _selectedIndex == 0
                  ? null
                  : AppBar(
                      backgroundColor: Colors.white,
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
                            color: const Color(0xFFF1F5F9),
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
                      bottom: PreferredSize(
                        preferredSize: const Size.fromHeight(1),
                        child: Container(
                          color: const Color(0xFFE2E8F0),
                          height: 1,
                        ),
                      ),
                    ),
              body: Column(
                children: [
                  if (_selectedIndex > 0) const OfflineSyncBanner(),
                  Expanded(
                    child: _AnimatedTabStack(
                      currentIndex: _selectedIndex,
                      previousIndex: _previousIndex,
                      children: [
                        _buildDashboardTab(activeUser, effectiveUnread),
                        ModulesDirectoryBody(user: activeUser),
                        NotificationsBody(
                          repository: _notificationRepository,
                          refreshSignal: _notificationsRefreshSignal,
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
              bottomNavigationBar: DashboardBottomNavBar(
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
    return SafeArea(
      bottom: false,
      child: Stack(
        children: [
          // Background visual arsitektur menyeluruh agar terlihat di sela antarkartu komponen
          Positioned.fill(
            child: IgnorePointer(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0xFFE7F0FD),
                          Color(0xFFEEF4FD),
                          Color(0xFFE4EEFA),
                        ],
                        stops: [0.0, 0.55, 1.0],
                      ),
                    ),
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: 410,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.asset(
                          'assets/images/dashboard_backdrop.jpg',
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const SizedBox.shrink(),
                        ),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Color(0x18EAF2FC),
                                Color(0x6EEEF4FD),
                                Color(0xFFEEF4FD),
                              ],
                              stops: [0.0, 0.72, 1.0],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    height: 260,
                    child: Opacity(
                      opacity: 0.14,
                      child: Image.asset(
                        'assets/images/dashboard_backdrop.jpg',
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 430,
                    right: -65,
                    child: Container(
                      width: 230,
                      height: 230,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFF93C5FD).withValues(alpha: 0.18),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 90,
                    left: -55,
                    child: Container(
                      width: 260,
                      height: 260,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFF60A5FA).withValues(alpha: 0.14),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Column(
            children: [
              const OfflineSyncBanner(),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _refreshAll,
                  child: BlocBuilder<DashboardBloc, DashboardState>(
                    builder: (context, state) {
                      final summary = state is DashboardSuccess
                          ? state.summary
                          : null;
                      final todayText = AppFormatters.dateFullWithDay(
                        widget.currentDateOverride ?? DateTime.now(),
                      );

                      return ListView(
                        physics: const AlwaysScrollableScrollPhysics(
                          parent: BouncingScrollPhysics(),
                        ),
                        padding: EdgeInsets.zero,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _DashboardUserHeader(
                                  user: user,
                                  unreadCount: effectiveUnread,
                                  onNotificationTap: () => _switchTab(2),
                                ),
                                const SizedBox(height: 12),
                                if (summary != null)
                                  DashboardApiCacheBanner(
                                    summary: summary,
                                    onRetry: _refreshAll,
                                  ),
                                Center(
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 520,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Align(
                                          alignment: Alignment.centerRight,
                                          child: Text(
                                            todayText,
                                            textAlign: TextAlign.right,
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w400,
                                              color: AppColors.muted,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        AnimatedSwitcher(
                                          duration: const Duration(
                                            milliseconds: 300,
                                          ),
                                          switchInCurve: Curves.easeOutCubic,
                                          switchOutCurve: Curves.easeInCubic,
                                          child: KeyedSubtree(
                                            key: ValueKey(
                                              summary != null
                                                  ? 'hero-data-${summary.isFromCache}-${summary.activeProjects}'
                                                  : (state is DashboardFailure
                                                        ? 'hero-err'
                                                        : 'hero-load'),
                                            ),
                                            child: summary != null
                                                ? DashboardHeroCard16x9(
                                                    summary: summary,
                                                  )
                                                : (state is DashboardFailure
                                                      ? _buildFailure16x9Card(
                                                          state.message,
                                                        )
                                                      : _buildLoading16x9Card()),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            child: DashboardAccessiblePagesScaffold(user: user),
                          ),
                          if (summary != null) ...[
                            const SizedBox(height: 16),
                            Padding(
                              padding: EdgeInsets.fromLTRB(
                                14,
                                0,
                                14,
                                DashboardBottomNavBar.reservedScrollBottomPadding(
                                  context,
                                ),
                              ),
                              child: DashboardSimpleInsightsSection(
                                summary: summary,
                              ),
                            ),
                          ] else
                            SizedBox(
                              height:
                                  DashboardBottomNavBar.reservedScrollBottomPadding(
                                    context,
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
        ],
      ),
    );
  }

  Widget _buildLoading16x9Card() {
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: const Color(0xFFEFF6FF),
          border: Border.all(color: const Color(0xFFBFDBFE)),
        ),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2.4),
            ),
            SizedBox(height: 10),
            Text(
              'Memuat data dashboard dari server API...',
              style: TextStyle(fontSize: 12, color: AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFailure16x9Card(String message) {
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: AppColors.dangerSoft,
          border: Border.all(color: const Color(0xFFFECDD3)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              size: 28,
              color: AppColors.danger,
            ),
            const SizedBox(height: 8),
            Text(
              message,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _refreshAll,
              icon: const Icon(Icons.refresh_rounded, size: 15),
              label: const Text('Coba Hubungkan Lagi'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                backgroundColor: Colors.white,
                side: const BorderSide(color: AppColors.border),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DashboardUserHeader extends StatelessWidget {
  final Authentication? user;
  final int unreadCount;
  final VoidCallback onNotificationTap;

  const _DashboardUserHeader({
    required this.user,
    required this.unreadCount,
    required this.onNotificationTap,
  });

  @override
  Widget build(BuildContext context) {
    final displayUsername = (user?.username.trim().isNotEmpty ?? false)
        ? user!.username
        : (user?.name ?? 'pengguna');

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                displayUsername,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                user?.displayRole ?? 'CV Arthamas Graha',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: AppColors.muted,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Tooltip(
          message: 'Notifikasi',
          child: Material(
            color: Colors.white.withValues(alpha: 0.94),
            shape: const CircleBorder(),
            child: InkWell(
              key: const Key('dashboard_notif_button'),
              customBorder: const CircleBorder(),
              onTap: onNotificationTap,
              child: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFDBEAFE)),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x0D0F172A),
                      blurRadius: 8,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    SvgPicture.asset(
                      'assets/icons/notifications.svg',
                      width: 22,
                      height: 22,
                      colorFilter: const ColorFilter.mode(
                        AppColors.ink,
                        BlendMode.srcIn,
                      ),
                      placeholderBuilder: (_) => const Icon(
                        Icons.notifications_none_rounded,
                        size: 22,
                        color: AppColors.ink,
                      ),
                    ),
                    Positioned(
                      right: -5,
                      top: -5,
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 240),
                        transitionBuilder: (child, anim) => ScaleTransition(
                          scale: CurvedAnimation(
                            parent: anim,
                            curve: Curves.easeOutBack,
                          ),
                          child: child,
                        ),
                        child: unreadCount > 0
                            ? Container(
                                key: ValueKey(unreadCount),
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
                                    fontSize: 9,
                                    fontWeight: FontWeight.w800,
                                    height: 1.1,
                                  ),
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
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
    _controller =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 260),
          value: 1.0,
        )..addStatusListener((status) {
          if (status == AnimationStatus.completed && mounted) {
            setState(() {});
          }
        });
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
    final goingForward = widget.currentIndex >= widget.previousIndex;
    final isTransitioning =
        _controller.isAnimating &&
        widget.previousIndex != widget.currentIndex;

    final enterSlide = Tween<Offset>(
      begin: Offset(goingForward ? 0.06 : -0.06, 0),
      end: Offset.zero,
    ).animate(_curved);
    final exitSlide = Tween<Offset>(
      begin: Offset.zero,
      end: Offset(goingForward ? -0.05 : 0.05, 0),
    ).animate(_curved);

    return Stack(
      fit: StackFit.expand,
      children: List.generate(widget.children.length, (i) {
        final isActive = i == widget.currentIndex;
        final isExiting = isTransitioning && i == widget.previousIndex;
        final boundedChild = RepaintBoundary(child: widget.children[i]);

        if (!isActive && !isExiting) {
          return Offstage(
            offstage: true,
            child: TickerMode(enabled: false, child: boundedChild),
          );
        }

        if (isExiting) {
          return IgnorePointer(
            child: FadeTransition(
              opacity: _exitOpacity,
              child: SlideTransition(
                position: exitSlide,
                child: boundedChild,
              ),
            ),
          );
        }

        if (!isTransitioning) {
          return boundedChild;
        }

        return FadeTransition(
          opacity: _curved,
          child: SlideTransition(
            position: enterSlide,
            child: boundedChild,
          ),
        );
      }),
    );
  }
}
