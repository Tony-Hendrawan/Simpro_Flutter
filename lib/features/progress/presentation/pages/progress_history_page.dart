import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/app_motion.dart';
import '../../data/repositories/progress_repository.dart';
import '../../domain/use_cases/get_progress_reports_use_case.dart';
import '../blocs/progress_history_bloc.dart';
import '../blocs/progress_history_state.dart';
import '../widgets/progress_modern_chrome.dart';

class ProgressHistoryPage extends StatefulWidget {
  const ProgressHistoryPage({super.key});

  static const String routeName = '/progress-history';

  @override
  State<ProgressHistoryPage> createState() => _ProgressHistoryPageState();
}

class _ProgressHistoryPageState extends State<ProgressHistoryPage> {
  late final ProgressHistoryBloc _bloc;
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _bloc = ProgressHistoryBloc(
      GetProgressReportsUseCase(ProgressRepository()),
    );
    _load();
  }

  @override
  void dispose() {
    _bloc.close();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() => _bloc.load(_searchCtrl.text);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            ProgressModernHeader(
              eyebrow: '',
              title: 'Riwayat Progres Proyek',
              backButtonKey: const Key('progress_history_back_button'),
              onBack: () => Navigator.maybePop(context),
            ),
            const OfflineSyncBanner(),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x0A0F172A),
                      blurRadius: 12,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => _load(),
                  style: const TextStyle(fontSize: 13.5, color: AppColors.ink),
                  decoration: InputDecoration(
                    hintText: 'Cari proyek atau pelapor...',
                    hintStyle: const TextStyle(
                      fontSize: 13,
                      color: AppColors.subtle,
                    ),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      size: 20,
                      color: AppColors.muted,
                    ),
                    suffixIcon: _searchCtrl.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Hapus pencarian',
                            icon: const Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: AppColors.muted,
                            ),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() {});
                              _load();
                            },
                          ),
                    filled: true,
                    fillColor: Colors.white,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(999),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(999),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(999),
                      borderSide: const BorderSide(
                        color: Color(0xFF1D4ED8),
                        width: 1.4,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const Divider(height: 1, thickness: 1, color: Color(0xFFE2E8F0)),
            Expanded(
              child: RefreshIndicator(
                color: const Color(0xFF1D4ED8),
                onRefresh: _load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: ClampingScrollPhysics(),
                  ),
                  padding: EdgeInsets.fromLTRB(
                    0,
                    4,
                    0,
                    MediaQuery.paddingOf(context).bottom + 28,
                  ),
                  children: [
                    BlocProvider.value(
                      value: _bloc,
                      child: BlocBuilder<
                        ProgressHistoryBloc,
                        ProgressHistoryState
                      >(
                        builder: (context, state) => AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeInCubic,
                          child: state.loading && state.reports.isEmpty
                              ? const Padding(
                                  key: ValueKey('hist_skeleton'),
                                  padding: EdgeInsets.fromLTRB(20, 14, 20, 0),
                                  child: AppShimmerSkeleton(itemCount: 4),
                                )
                              : (state.error != null && state.reports.isEmpty)
                              ? Padding(
                                  key: const ValueKey('hist_error'),
                                  padding: const EdgeInsets.fromLTRB(
                                    20,
                                    14,
                                    20,
                                    0,
                                  ),
                                  child: AppErrorCard(
                                    message: state.error!,
                                    onRetry: _load,
                                  ),
                                )
                              : state.reports.isEmpty
                              ? const Padding(
                                  key: ValueKey('hist_empty'),
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 24,
                                    vertical: 48,
                                  ),
                                  child: Center(
                                    child: Text(
                                      'Belum ada riwayat progres.',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        color: AppColors.muted,
                                      ),
                                    ),
                                  ),
                                )
                              : Column(
                                  key: ValueKey(
                                    'hist_list_${state.reports.length}',
                                  ),
                                  children: [
                                    for (var i = 0;
                                        i < state.reports.length;
                                        i++)
                                      ProgressReportCardTile(
                                        report: state.reports[i],
                                        index: i,
                                        showProgressDelta: false,
                                      ),
                                  ],
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
