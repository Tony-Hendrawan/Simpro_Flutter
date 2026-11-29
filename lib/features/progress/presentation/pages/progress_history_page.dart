import 'package:flutter/material.dart';

import '../../../../core/ui/app_components.dart';
import '../../data/models/progress_report_model.dart';
import '../../data/repositories/progress_repository.dart';
import '../widgets/progress_modern_chrome.dart';

class ProgressHistoryPage extends StatefulWidget {
  const ProgressHistoryPage({super.key});

  static const String routeName = '/progress-history';

  @override
  State<ProgressHistoryPage> createState() => _ProgressHistoryPageState();
}

class _ProgressHistoryPageState extends State<ProgressHistoryPage> {
  final _repo = ProgressRepository();
  final _searchCtrl = TextEditingController();
  List<ProgressReportModel> _reports = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await _repo.fetchReports(search: _searchCtrl.text);
      if (!mounted) return;
      setState(() {
        _reports = res.reports;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFEAF2FC),
      body: Stack(
        fit: StackFit.expand,
        children: [
          const ProgressRichBackdrop(),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                ProgressModernHeader(
                  eyebrow: 'ARSIP LAPORAN',
                  title: 'Riwayat Progres Proyek',
                  backButtonKey: const Key('progress_history_back_button'),
                  onBack: () => Navigator.maybePop(context),
                ),
                const OfflineSyncBanner(),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.88),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.96),
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x0B1E3A8A),
                                blurRadius: 14,
                                offset: Offset(0, 4),
                              ),
                            ],
                          ),
                          child: TextField(
                            controller: _searchCtrl,
                            onChanged: (_) => setState(() {}),
                            onSubmitted: (_) => _load(),
                            decoration: InputDecoration(
                              hintText: 'Cari proyek atau pelapor...',
                              hintStyle: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.muted,
                              ),
                              prefixIcon: const Icon(
                                Icons.search_rounded,
                                size: 19,
                                color: Color(0xFF1E3A8A),
                              ),
                              suffixIcon: _searchCtrl.text.isEmpty
                                  ? null
                                  : IconButton(
                                      icon: const Icon(
                                        Icons.close_rounded,
                                        size: 17,
                                      ),
                                      onPressed: () {
                                        _searchCtrl.clear();
                                        setState(() {});
                                        _load();
                                      },
                                    ),
                              filled: true,
                              fillColor: const Color(0xFFF4F8FF),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 11,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(13),
                                borderSide:
                                    const BorderSide(color: Color(0xFFD6E3F4)),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(13),
                                borderSide:
                                    const BorderSide(color: Color(0xFFD6E3F4)),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(13),
                                borderSide: const BorderSide(
                                  color: Color(0xFF1E3A8A),
                                  width: 1.3,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 240),
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeInCubic,
                          child: _loading && _reports.isEmpty
                              ? const AppLoadingSkeleton(
                                  key: ValueKey('hist_skeleton'),
                                  itemCount: 4,
                                )
                              : (_error != null && _reports.isEmpty)
                                  ? AppErrorCard(
                                      key: const ValueKey('hist_error'),
                                      message: _error!,
                                      onRetry: _load,
                                    )
                                  : _reports.isEmpty
                                      ? Container(
                                          key: const ValueKey('hist_empty'),
                                          padding: const EdgeInsets.all(24),
                                          decoration: BoxDecoration(
                                            color: Colors.white
                                                .withValues(alpha: 0.85),
                                            borderRadius:
                                                BorderRadius.circular(18),
                                            border: Border.all(
                                              color: const Color(0xFFD6E3F4),
                                            ),
                                          ),
                                          child: const Center(
                                            child: Text(
                                              'Belum ada riwayat progres.',
                                              style: TextStyle(
                                                color: AppColors.muted,
                                              ),
                                            ),
                                          ),
                                        )
                                      : Column(
                                          key: ValueKey(
                                            'hist_list_${_reports.length}',
                                          ),
                                          children: List.generate(
                                            _reports.length,
                                            (i) => ProgressReportCardTile(
                                              report: _reports[i],
                                              index: i,
                                              showProgressDelta: false,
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
        ],
      ),
    );
  }
}
