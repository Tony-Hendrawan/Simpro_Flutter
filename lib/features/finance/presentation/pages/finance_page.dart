import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/access_control.dart';
import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/app_formatters.dart';
import '../../../progress/presentation/widgets/progress_modern_chrome.dart';
import '../../../projects/data/models/project_model.dart';
import '../../../projects/data/repositories/projects_repository.dart';
import '../../data/repositories/finance_repository.dart';
import '../../domain/entities/finance_dashboard_entity.dart';
import '../../domain/entities/finance_transaction_entity.dart';
import '../../domain/use_cases/get_finance_categories_use_case.dart';
import '../../domain/use_cases/get_finance_dashboard_use_case.dart';
import '../../domain/use_cases/store_finance_transaction_use_case.dart';
import '../../domain/use_cases/void_finance_transaction_use_case.dart';
import '../blocs/finance_bloc.dart';

class FinancePage extends StatefulWidget {
  const FinancePage({super.key});

  static const String routeName = '/finance';

  @override
  State<FinancePage> createState() => _FinancePageState();
}

class _FinancePageState extends State<FinancePage> {
  final _repo = FinanceRepository();
  final _projectsRepo = ProjectsRepository();
  final _searchCtrl = TextEditingController();
  late final FinanceBloc _bloc;
  late final StoreFinanceTransactionUseCase _storeTransactionUseCase;
  late final VoidFinanceTransactionUseCase _voidTransactionUseCase;
  late final GetFinanceCategoriesUseCase _getCategoriesUseCase;

  FinanceDashboardEntity _data = const FinanceDashboardEntity();
  String _typeFilter = '';
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _bloc = FinanceBloc(getDashboardUseCase: GetFinanceDashboardUseCase(_repo));
    _storeTransactionUseCase = StoreFinanceTransactionUseCase(_repo);
    _voidTransactionUseCase = VoidFinanceTransactionUseCase(_repo);
    _getCategoriesUseCase = GetFinanceCategoriesUseCase(_repo);
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    unawaited(_bloc.close());
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final state = await _bloc.load(type: _typeFilter, search: _searchCtrl.text);
    if (!mounted) return;
    setState(() {
      final result = state.result;
      if (result?.finance != null) _data = result!.finance!;
      _error = result?.financeError;
      _loading = state.loading;
    });
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppColors.danger : AppColors.success,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _openCreateTransaction() async {
    List<ProjectModel> projects = const [];
    List<Map<String, dynamic>> categories = const [];
    String? categoriesError;

    try {
      projects = (await _projectsRepo.fetchProjects()).projects;
    } catch (_) {
      projects = (await _projectsRepo.readCached())?.projects ?? const [];
    }
    if (!mounted) return;
    if (projects.isEmpty) {
      _showSnack(
        'Belum ada proyek tersedia untuk mencatat transaksi.',
        isError: true,
      );
      return;
    }

    try {
      categories = await _getCategoriesUseCase();
    } catch (e) {
      categoriesError = e.toString();
    }
    if (!mounted) return;

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _FinanceTransactionSheet(
        storeTransactionUseCase: _storeTransactionUseCase,
        projects: projects,
        categories: categories,
        categoriesError: categoriesError,
        decorationBuilder: _deco,
      ),
    );
    if (ok == true && mounted) unawaited(_load());
  }

  Future<void> _voidTx(int id) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const _VoidTransactionDialog(),
    );
    if (reason == null || reason.length < 3 || !mounted) return;
    try {
      final msg = await _voidTransactionUseCase(id, reason);
      if (!mounted) return;
      _showSnack(msg);
      unawaited(_load());
    } catch (e) {
      if (!mounted) return;
      _showSnack(e.toString(), isError: true);
    }
  }

  void _openTransactionDetail(
    FinanceTransactionEntity t, {
    required bool canVoid,
  }) {
    final isIncome = t.type == 'income';
    final accent = isIncome ? AppColors.success : AppColors.danger;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE2E8F0),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      isIncome ? 'PEMASUKAN' : 'PENGELUARAN',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: accent,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${isIncome ? '+' : '-'}${AppFormatters.rupiah(t.amount)}',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: accent,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                t.category,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 10),
              _detailRow('Proyek', t.projectName),
              _detailRow('Tanggal', t.date),
              _detailRow('Keterangan', t.description),
              _detailRow(
                'Sumber',
                t.source == 'system' ? 'Otomatis Sistem' : 'Input Manual',
              ),
              if (canVoid && t.source != 'system') ...[
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    key: Key('finance_detail_void_${t.id}'),
                    onPressed: () {
                      Navigator.pop(sheetCtx);
                      _voidTx(t.id);
                    },
                    icon: const Icon(Icons.block_rounded, size: 17),
                    label: const Text(
                      'Void Transaksi',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFDC2626),
                      side: const BorderSide(color: Color(0xFFFECACA)),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _detailRow(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 92,
          child: Text(
            label,
            style: const TextStyle(fontSize: 12, color: AppColors.muted),
          ),
        ),
        const Text(
          ': ',
          style: TextStyle(fontSize: 12, color: AppColors.muted),
        ),
        Expanded(
          child: Text(
            value.isEmpty ? '-' : value,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppColors.ink,
            ),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final canCreate = AccessControl.canPermission(AppPermissions.financeCreate);

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            ProgressModernHeader(
              eyebrow: '',
              title: 'Keuangan',
              backButtonKey: const Key('finance_back_button'),
              onBack: () => Navigator.maybePop(context),
              solidCard: true,
              trailing: canCreate
                  ? Material(
                      color: const Color(0xFF1D4ED8),
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        key: const Key('finance_create_button'),
                        borderRadius: BorderRadius.circular(12),
                        onTap: _openCreateTransaction,
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.add_rounded,
                                color: Colors.white,
                                size: 17,
                              ),
                              SizedBox(width: 4),
                              Text(
                                'Transaksi',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  : null,
            ),
            const OfflineSyncBanner(),
            Expanded(
              child: RefreshIndicator(
                color: const Color(0xFF1D4ED8),
                onRefresh: _load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  padding: EdgeInsets.fromLTRB(
                    20,
                    12,
                    20,
                    MediaQuery.paddingOf(context).bottom + 28,
                  ),
                  children: [
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      childAspectRatio: 1.85,
                      children: [
                        _summaryBox(
                          'Total RAB',
                          _data.totalBudget,
                          AppColors.ink,
                        ),
                        _summaryBox(
                          'Realisasi',
                          _data.totalSpent,
                          AppColors.warning,
                        ),
                        _summaryBox(
                          'Pemasukan',
                          _data.totalIncome,
                          AppColors.success,
                        ),
                        _summaryBox(
                          'Pengeluaran',
                          _data.totalExpense,
                          AppColors.danger,
                        ),
                      ],
                    ),
                    if (_data.fromCache)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Text(
                          'Menampilkan ringkasan tersimpan (offline)',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.warning,
                          ),
                        ),
                      ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _searchCtrl,
                      textInputAction: TextInputAction.search,
                      onChanged: (_) => setState(() {}),
                      onSubmitted: (_) => _load(),
                      decoration:
                          _deco('Cari transaksi, kategori, atau proyek...')
                              .copyWith(
                                prefixIcon: const Icon(
                                  Icons.search_rounded,
                                  size: 18,
                                  color: AppColors.muted,
                                ),
                                suffixIcon: _searchCtrl.text.isEmpty
                                    ? null
                                    : IconButton(
                                        icon: const Icon(
                                          Icons.close_rounded,
                                          size: 18,
                                        ),
                                        onPressed: () {
                                          _searchCtrl.clear();
                                          setState(() {});
                                          _load();
                                        },
                                      ),
                              ),
                    ),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          ('', 'Semua'),
                          ('income', 'Pemasukan'),
                          ('expense', 'Pengeluaran'),
                        ].map((f) {
                          final selected = _typeFilter == f.$1;
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text(
                                f.$2,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: selected
                                      ? Colors.white
                                      : AppColors.ink,
                                ),
                              ),
                              selected: selected,
                              selectedColor: const Color(0xFF1D4ED8),
                              backgroundColor: Colors.white,
                              side: BorderSide(
                                color: selected
                                    ? const Color(0xFF1D4ED8)
                                    : const Color(0xFFE2E8F0),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              showCheckmark: false,
                              onSelected: (_) {
                                setState(() => _typeFilter = f.$1);
                                _load();
                              },
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      child: _buildTransactionList(canCreate),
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

  Widget _buildTransactionList(bool canCreate) {
    if (_loading && _data.transactions.isEmpty) {
      return const AppLoadingSkeleton(
        key: ValueKey('finance_skeleton'),
        itemCount: 4,
      );
    }
    if (_error != null && _data.transactions.isEmpty) {
      return AppErrorCard(
        key: const ValueKey('finance_error'),
        message: _error!,
        onRetry: _load,
      );
    }
    if (_data.transactions.isEmpty) {
      return const Padding(
        key: ValueKey('finance_empty'),
        padding: EdgeInsets.symmetric(vertical: 36),
        child: Center(
          child: Text(
            'Belum ada riwayat transaksi kas.',
            style: TextStyle(color: AppColors.muted),
          ),
        ),
      );
    }

    return Column(
      key: ValueKey('finance_list_${_data.transactions.length}_$_typeFilter'),
      children: _data.transactions.map((t) {
        final isIncome = t.type == 'income';
        final accent = isIncome ? AppColors.success : AppColors.danger;

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Material(
              color: Colors.white,
              child: InkWell(
                key: Key('finance_tx_${t.id}'),
                onTap: () => _openTransactionDetail(t, canVoid: canCreate),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: Text(
                              isIncome ? 'MASUK' : 'KELUAR',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: accent,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              t.category,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.ink,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${isIncome ? '+' : '-'}${AppFormatters.rupiah(t.amount)}',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: accent,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        t.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${t.projectName} · ${t.date}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.muted,
                              ),
                            ),
                          ),
                          if (canCreate && t.source != 'system')
                            InkWell(
                              key: Key('finance_void_${t.id}'),
                              borderRadius: BorderRadius.circular(8),
                              onTap: () => _voidTx(t.id),
                              child: const Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                child: Text(
                                  'Void',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.danger,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _summaryBox(String label, double rawAmount, Color color) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _showSnack('$label: ${AppFormatters.rupiah(rawAmount)}'),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.muted,
                ),
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  AppFormatters.rupiahCompact(rawAmount),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _deco(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(fontSize: 12.5, color: AppColors.muted),
      filled: true,
      fillColor: Colors.white,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF1D4ED8), width: 1.5),
      ),
    );
  }
}

class _FinanceTransactionSheet extends StatefulWidget {
  final StoreFinanceTransactionUseCase storeTransactionUseCase;
  final List<ProjectModel> projects;
  final List<Map<String, dynamic>> categories;
  final String? categoriesError;
  final InputDecoration Function(String label) decorationBuilder;

  const _FinanceTransactionSheet({
    required this.storeTransactionUseCase,
    required this.projects,
    required this.categories,
    this.categoriesError,
    required this.decorationBuilder,
  });

  @override
  State<_FinanceTransactionSheet> createState() =>
      _FinanceTransactionSheetState();
}

class _FinanceTransactionSheetState extends State<_FinanceTransactionSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _customCatCtrl;
  late final TextEditingController _amountCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _dateCtrl;

  late int _projectId;
  String _type = 'expense';
  int? _categoryId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _projectId = widget.projects.first.id;
    _customCatCtrl = TextEditingController();
    _amountCtrl = TextEditingController();
    _descCtrl = TextEditingController();
    _dateCtrl = TextEditingController(
      text: toIsoDateOnly(DateTime.now().toIso8601String()),
    );
    final initialCats = _categoriesFor(_type);
    _categoryId = initialCats.isNotEmpty
        ? (initialCats.first['id'] as num?)?.toInt()
        : null;
  }

  @override
  void dispose() {
    _customCatCtrl.dispose();
    _amountCtrl.dispose();
    _descCtrl.dispose();
    _dateCtrl.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> _categoriesFor(String type) {
    return widget.categories.where((c) {
      final ct = (c['type'] as String? ?? '').trim();
      return ct.isEmpty || ct == type;
    }).toList();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final initial = DateTime.tryParse(toIsoDateOnly(_dateCtrl.text)) ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 2),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.light(
            primary: Color(0xFF1D4ED8),
            onPrimary: Colors.white,
            surface: Colors.white,
            onSurface: AppColors.ink,
          ),
        ),
        child: child!,
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _dateCtrl.text = toIsoDateOnly(picked.toIso8601String());
    });
  }

  Future<void> _pickProject() async {
    final picked = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _FinanceSearchSheet<int>(
        title: 'Pilih Proyek',
        hint: 'Cari kode atau nama proyek...',
        items: widget.projects
            .map((p) => (id: p.id, title: p.name, subtitle: p.code))
            .toList(),
        selectedId: _projectId,
      ),
    );
    if (picked != null && mounted) {
      setState(() => _projectId = picked);
    }
  }

  Future<void> _pickCategory(List<Map<String, dynamic>> cats) async {
    final items = <({int? id, String title, String subtitle})>[
      for (final c in cats)
        (
          id: (c['id'] as num?)?.toInt(),
          title: '${c['name'] ?? '-'}',
          subtitle: '',
        ),
      (id: null, title: '+ Kategori Custom Baru', subtitle: 'Ketik manual'),
    ];
    final picked = await showModalBottomSheet<({bool selected, int? value})>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _FinanceNullableSearchSheet(
        title: 'Pilih Kategori',
        hint: 'Cari kategori transaksi...',
        items: items,
        selectedId: _categoryId,
      ),
    );
    if (picked != null && picked.selected && mounted) {
      setState(() => _categoryId = picked.value);
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final amt = parseFlexibleAmount(_amountCtrl.text);
    final normalizedDate = toIsoDateOnly(_dateCtrl.text);

    setState(() => _saving = true);
    try {
      await widget.storeTransactionUseCase(
        projectId: _projectId,
        financeCategoryId: _categoryId,
        customCategoryName: _categoryId == null
            ? _customCatCtrl.text.trim()
            : null,
        type: _type,
        amount: amt,
        date: normalizedDate,
        description: _descCtrl.text.trim(),
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: AppColors.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cats = _categoriesFor(_type);
    final selectedProject = widget.projects
        .where((p) => p.id == _projectId)
        .firstOrNull;
    final selectedCat = cats
        .where((c) => (c['id'] as num?)?.toInt() == _categoryId)
        .firstOrNull;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 12,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE2E8F0),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const Text(
                'Catat Transaksi Keuangan',
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  children: [
                    _typeTab(
                      'expense',
                      'Pengeluaran (-)',
                      AppColors.danger,
                    ),
                    const SizedBox(width: 4),
                    _typeTab(
                      'income',
                      'Pemasukan (+)',
                      AppColors.success,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: _saving ? null : _pickProject,
                child: InputDecorator(
                  decoration: widget.decorationBuilder('Proyek *'),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          selectedProject != null
                              ? '${selectedProject.code} — ${selectedProject.name}'
                              : 'Pilih proyek...',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 20,
                        color: AppColors.muted,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              if (widget.categoriesError != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Kategori gagal dimuat (${widget.categoriesError}); gunakan kategori custom.',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.warning,
                    ),
                  ),
                ),
              if (cats.isNotEmpty) ...[
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: _saving ? null : () => _pickCategory(cats),
                  child: InputDecorator(
                    decoration: widget.decorationBuilder('Kategori *'),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            selectedCat != null
                                ? '${selectedCat['name']}'
                                : '+ Kategori Custom Baru',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 20,
                          color: AppColors.muted,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              if (_categoryId == null) ...[
                TextFormField(
                  controller: _customCatCtrl,
                  decoration: widget.decorationBuilder(
                    'Nama Kategori Baru *',
                  ),
                  validator: (v) => (_categoryId == null && (v ?? '').trim().isEmpty)
                      ? 'Kategori wajib diisi'
                      : null,
                ),
                const SizedBox(height: 10),
              ],
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _amountCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        RupiahInputFormatter(),
                      ],
                      decoration: widget.decorationBuilder('Nominal (Rp) *'),
                      validator: (v) => parseFlexibleAmount(v ?? '') <= 0
                          ? 'Nominal harus > 0'
                          : null,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextFormField(
                      controller: _dateCtrl,
                      readOnly: true,
                      onTap: _pickDate,
                      decoration: widget.decorationBuilder('Tanggal *').copyWith(
                        suffixIcon: const Icon(
                          Icons.calendar_today_outlined,
                          size: 17,
                          color: AppColors.muted,
                        ),
                      ),
                      validator: (v) {
                        final iso = toIsoDateOnly(v ?? '');
                        if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(iso)) {
                          return 'Format YYYY-MM-DD';
                        }
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _descCtrl,
                maxLines: 2,
                decoration: widget.decorationBuilder('Uraian / Keterangan *'),
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Uraian wajib diisi' : null,
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _saving ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1D4ED8),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                  child: Text(
                    _saving ? 'Menyimpan...' : 'Simpan Transaksi',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _typeTab(String value, String label, Color activeColor) {
    final selected = _type == value;
    return Expanded(
      child: Material(
        color: selected ? activeColor : Colors.transparent,
        borderRadius: BorderRadius.circular(9),
        child: InkWell(
          borderRadius: BorderRadius.circular(9),
          onTap: _saving
              ? null
              : () {
                  setState(() {
                    _type = value;
                    final cats = _categoriesFor(_type);
                    _categoryId = cats.isNotEmpty
                        ? (cats.first['id'] as num?)?.toInt()
                        : null;
                  });
                },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 8),
            child: Center(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : AppColors.muted,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FinanceSearchSheet<T> extends StatefulWidget {
  final String title;
  final String hint;
  final List<({T id, String title, String subtitle})> items;
  final T? selectedId;

  const _FinanceSearchSheet({
    required this.title,
    required this.hint,
    required this.items,
    required this.selectedId,
  });

  @override
  State<_FinanceSearchSheet<T>> createState() => _FinanceSearchSheetState<T>();
}

class _FinanceSearchSheetState<T> extends State<_FinanceSearchSheet<T>> {
  final _searchCtrl = TextEditingController();
  String _q = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _q.trim().toLowerCase();
    final filtered = widget.items.where((item) {
      if (q.isEmpty) return true;
      return item.title.toLowerCase().contains(q) ||
          item.subtitle.toLowerCase().contains(q);
    }).toList();

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.70,
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            18,
            12,
            18,
            MediaQuery.viewInsetsOf(context).bottom + 14,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE2E8F0),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                widget.title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _q = v),
                decoration: InputDecoration(
                  hintText: widget.hint,
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    size: 19,
                    color: AppColors.muted,
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  isDense: true,
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(
                      color: Color(0xFF1D4ED8),
                      width: 1.4,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const BouncingScrollPhysics(),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) =>
                      const Divider(height: 1, color: Color(0xFFE2E8F0)),
                  itemBuilder: (context, index) {
                    final item = filtered[index];
                    final selected = item.id == widget.selectedId;
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                      title: Text(
                        item.title,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight:
                              selected ? FontWeight.w800 : FontWeight.w600,
                          color: selected
                              ? const Color(0xFF1D4ED8)
                              : AppColors.ink,
                        ),
                      ),
                      subtitle: item.subtitle.isNotEmpty
                          ? Text(
                              item.subtitle,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.muted,
                              ),
                            )
                          : null,
                      trailing: selected
                          ? const Icon(
                              Icons.check_circle_rounded,
                              size: 20,
                              color: Color(0xFF1D4ED8),
                            )
                          : null,
                      onTap: () => Navigator.pop(context, item.id),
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

class _FinanceNullableSearchSheet extends StatefulWidget {
  final String title;
  final String hint;
  final List<({int? id, String title, String subtitle})> items;
  final int? selectedId;

  const _FinanceNullableSearchSheet({
    required this.title,
    required this.hint,
    required this.items,
    required this.selectedId,
  });

  @override
  State<_FinanceNullableSearchSheet> createState() =>
      _FinanceNullableSearchSheetState();
}

class _FinanceNullableSearchSheetState
    extends State<_FinanceNullableSearchSheet> {
  final _searchCtrl = TextEditingController();
  String _q = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _q.trim().toLowerCase();
    final filtered = widget.items.where((item) {
      if (q.isEmpty) return true;
      return item.title.toLowerCase().contains(q) ||
          item.subtitle.toLowerCase().contains(q);
    }).toList();

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.70,
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            18,
            12,
            18,
            MediaQuery.viewInsetsOf(context).bottom + 14,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE2E8F0),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                widget.title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _q = v),
                decoration: InputDecoration(
                  hintText: widget.hint,
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    size: 19,
                    color: AppColors.muted,
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  isDense: true,
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(
                      color: Color(0xFF1D4ED8),
                      width: 1.4,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const BouncingScrollPhysics(),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) =>
                      const Divider(height: 1, color: Color(0xFFE2E8F0)),
                  itemBuilder: (context, index) {
                    final item = filtered[index];
                    final selected = item.id == widget.selectedId;
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                      title: Text(
                        item.title,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight:
                              selected ? FontWeight.w800 : FontWeight.w600,
                          color: selected
                              ? const Color(0xFF1D4ED8)
                              : AppColors.ink,
                        ),
                      ),
                      subtitle: item.subtitle.isNotEmpty
                          ? Text(
                              item.subtitle,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.muted,
                              ),
                            )
                          : null,
                      trailing: selected
                          ? const Icon(
                              Icons.check_circle_rounded,
                              size: 20,
                              color: Color(0xFF1D4ED8),
                            )
                          : null,
                      onTap: () => Navigator.pop(
                        context,
                        (selected: true, value: item.id),
                      ),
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

class _VoidTransactionDialog extends StatefulWidget {
  const _VoidTransactionDialog();

  @override
  State<_VoidTransactionDialog> createState() => _VoidTransactionDialogState();
}

class _VoidTransactionDialogState extends State<_VoidTransactionDialog> {
  static const List<String> _quickReasons = [
    'Salah input nominal',
    'Transaksi ganda',
    'Salah kategori / proyek',
  ];

  final _formKey = GlobalKey<FormState>();
  final _reasonCtrl = TextEditingController();

  @override
  void dispose() {
    _reasonCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        'Batalkan (Void) Transaksi?',
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w800,
          color: AppColors.ink,
        ),
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (var i = 0; i < _quickReasons.length; i++)
                  ActionChip(
                    key: Key('finance_void_reason_$i'),
                    label: Text(
                      _quickReasons[i],
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ink,
                      ),
                    ),
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: Color(0xFFE2E8F0)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9),
                    ),
                    onPressed: () {
                      _reasonCtrl.text = _quickReasons[i];
                      _reasonCtrl.selection = TextSelection.collapsed(
                        offset: _reasonCtrl.text.length,
                      );
                    },
                  ),
              ],
            ),
            const SizedBox(height: 10),
            TextFormField(
              key: const Key('finance_void_reason_field'),
              controller: _reasonCtrl,
              maxLines: 2,
              decoration: InputDecoration(
                hintText: 'Alasan pembatalan...',
                filled: true,
                fillColor: Colors.white,
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(
                    color: Color(0xFF1D4ED8),
                    width: 1.4,
                  ),
                ),
              ),
              validator: (v) => (v ?? '').trim().length < 3
                  ? 'Alasan pembatalan minimal 3 karakter'
                  : null,
            ),
          ],
        ),
      ),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.muted,
            side: const BorderSide(color: Color(0xFFE2E8F0)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(11),
            ),
          ),
          child: const Text('Tutup'),
        ),
        ElevatedButton(
          key: const Key('finance_void_confirm_button'),
          onPressed: () {
            if (_formKey.currentState?.validate() ?? false) {
              Navigator.pop(context, _reasonCtrl.text.trim());
            }
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.danger,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(11),
            ),
          ),
          child: const Text(
            'Void Transaksi',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}
