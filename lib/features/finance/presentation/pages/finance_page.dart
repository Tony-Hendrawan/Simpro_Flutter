import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/access_control.dart';
import '../../../../core/di/app_services.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/ui/core_ui.dart';
import '../../../projects/data/models/project_model.dart';
import '../../../projects/data/repositories/projects_repository.dart';
import '../../../reports/presentation/pages/reports_export_page.dart';
import '../../data/repositories/finance_repository.dart';
import '../../domain/entities/finance_dashboard_entity.dart';
import '../../domain/entities/finance_transaction_entity.dart';
import '../../domain/use_cases/get_finance_categories_use_case.dart';
import '../../domain/use_cases/get_finance_dashboard_use_case.dart';
import '../../domain/use_cases/store_finance_transaction_use_case.dart';
import '../../domain/use_cases/update_finance_extra_data_use_case.dart';
import '../../domain/use_cases/void_finance_transaction_use_case.dart';
import '../blocs/finance_bloc.dart';
import '../widgets/finance_donut_chart.dart';

class FinancePage extends StatefulWidget {
  const FinancePage({super.key});

  static const String routeName = '/finance';

  @override
  State<FinancePage> createState() => _FinancePageState();
}

class _FinancePageState extends State<FinancePage> {
  static const List<String> _shortMonths = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  final _repo = FinanceRepository();
  final _projectsRepo = ProjectsRepository();
  final _searchCtrl = TextEditingController();
  late final FinanceBloc _bloc;
  late final StoreFinanceTransactionsBatchUseCase
  _storeTransactionsBatchUseCase;
  late final GetFinanceCategoriesUseCase _getCategoriesUseCase;

  List<ProjectModel> _projects = const [];
  List<Map<String, dynamic>> _categories = const [];

  // 0: Budget, 1: Pemasukan, 2: Pengeluaran, 3: Riwayat
  int _tabIndex = 2;
  String _periodMode = 'monthly'; // 'monthly' | 'yearly' | 'all'
  int _selectedMonth = DateTime.now().month;
  int _selectedYear = DateTime.now().year;
  bool _hideAmounts = false;
  int? _selectedSliceIndex;

  String _typeFilter = '';
  int? _projectIdFilter;
  String _categoryFilter = '';
  bool _includeVoided = false;
  String _datePreset = 'all';
  DateTime? _dateFrom;
  DateTime? _dateTo;

  Timer? _debounce;

  FinanceDashboardEntity get _data => _bloc.state.data;
  bool get _loading => _bloc.state.loading;
  String? get _error => _bloc.state.error;

  @override
  void initState() {
    super.initState();
    _bloc = FinanceBloc(
      getDashboardUseCase: GetFinanceDashboardUseCase(_repo),
      voidTransactionUseCase: VoidFinanceTransactionUseCase(_repo),
      updateExtraDataUseCase: UpdateFinanceExtraDataUseCase(_repo),
    );
    _storeTransactionsBatchUseCase = StoreFinanceTransactionsBatchUseCase(
      _repo,
    );
    _getCategoriesUseCase = GetFinanceCategoriesUseCase(_repo);
    _load();
    _loadAuxiliaries();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    unawaited(_bloc.close());
    super.dispose();
  }

  String? _toApiDate(DateTime? d) {
    if (d == null) return null;
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  String _toDisplayDate(DateTime? d) {
    if (d == null) return 'Pilih Tanggal';
    final day = d.day.toString().padLeft(2, '0');
    final m = d.month.toString().padLeft(2, '0');
    final y = d.year.toString().padLeft(4, '0');
    return '$day/$m/$y';
  }

  Future<void> _loadAuxiliaries() async {
    try {
      final res = await _projectsRepo.fetchProjects();
      if (mounted) setState(() => _projects = res.projects);
    } catch (_) {}
    await _loadCategories();
  }

  Future<void> _loadCategories() async {
    if (!mounted) return;
    try {
      final cats = await _getCategoriesUseCase();
      if (mounted) setState(() => _categories = cats);
    } catch (_) {}
  }

  Future<void> _load() {
    setState(() => _selectedSliceIndex = null);
    final effectiveType = _tabIndex == 1
        ? 'income'
        : (_tabIndex == 2 ? 'expense' : _typeFilter);
    return _bloc.load(
      type: effectiveType,
      search: _tabIndex == 3 ? _searchCtrl.text : '',
      projectId: _projectIdFilter,
      periodMode: _periodMode,
      month: _selectedMonth,
      year: _selectedYear,
      dateFrom: _toApiDate(_dateFrom),
      dateTo: _toApiDate(_dateTo),
      category: _tabIndex == 3 && _categoryFilter.isNotEmpty
          ? _categoryFilter
          : null,
      includeVoided: _tabIndex == 3 ? _includeVoided : false,
    );
  }

  void _stepPeriod(int delta) {
    setState(() {
      _dateFrom = null;
      _dateTo = null;
      if (_periodMode == 'monthly') {
        final next = DateTime(_selectedYear, _selectedMonth + delta, 1);
        _selectedMonth = next.month;
        _selectedYear = next.year;
      } else if (_periodMode == 'yearly') {
        _selectedYear += delta;
      }
    });
    _load();
  }

  void _setPeriodMode(String mode) {
    if (_periodMode == mode) return;
    setState(() {
      _periodMode = mode;
      _dateFrom = null;
      _dateTo = null;
    });
    _load();
  }

  String _periodTitle() {
    if (_periodMode == 'monthly') {
      return '${_shortMonths[_selectedMonth - 1]} $_selectedYear';
    }
    if (_periodMode == 'yearly') {
      return '$_selectedYear';
    }
    return 'Semua Periode';
  }

  String _dateRangePillLabel() {
    if (_dateFrom != null && _dateTo != null) {
      return '${_dateFrom!.day} ${_shortMonths[_dateFrom!.month - 1]} - ${_dateTo!.day} ${_shortMonths[_dateTo!.month - 1]}';
    }
    if (_periodMode == 'monthly') {
      final lastDay = DateTime(_selectedYear, _selectedMonth + 1, 0).day;
      return '1 - $lastDay ${_shortMonths[_selectedMonth - 1]}';
    }
    if (_periodMode == 'yearly') {
      return 'Jan - Des $_selectedYear';
    }
    return 'Semua Tanggal';
  }

  Future<void> _pickCustomDateRange() async {
    final now = DateTime.now();
    final defaultStart = _periodMode == 'monthly'
        ? DateTime(_selectedYear, _selectedMonth, 1)
        : DateTime(_selectedYear, 1, 1);
    final defaultEnd = _periodMode == 'monthly'
        ? DateTime(_selectedYear, _selectedMonth + 1, 0)
        : DateTime(_selectedYear, 12, 31);
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      initialDateRange: DateTimeRange(
        start: _dateFrom ?? defaultStart,
        end: _dateTo ?? (defaultEnd.isAfter(now) ? now : defaultEnd),
      ),
      helpText: 'Pilih Rentang Tanggal',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _dateFrom = picked.start;
      _dateTo = picked.end;
    });
    _load();
  }

  void _applyDatePreset(String preset) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    setState(() {
      _datePreset = preset;
      switch (preset) {
        case 'today':
          _dateFrom = today;
          _dateTo = today;
          break;
        case '7d':
          _dateFrom = today.subtract(const Duration(days: 6));
          _dateTo = today;
          break;
        case 'month':
          _dateFrom = DateTime(now.year, now.month, 1);
          _dateTo = today;
          break;
        case 'year':
          _dateFrom = DateTime(now.year, 1, 1);
          _dateTo = today;
          break;
        default:
          _dateFrom = null;
          _dateTo = null;
      }
    });
    _load();
  }

  Future<void> _pickFilterDate({required bool isStart}) async {
    final initial = isStart
        ? (_dateFrom ?? DateTime.now())
        : (_dateTo ?? _dateFrom ?? DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      helpText: isStart ? 'Pilih Tanggal Mulai' : 'Pilih Tanggal Selesai',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _datePreset = 'custom';
      if (isStart) {
        _dateFrom = picked;
        if (_dateTo != null && _dateTo!.isBefore(picked)) _dateTo = picked;
      } else {
        _dateTo = picked;
        if (_dateFrom != null && picked.isBefore(_dateFrom!)) {
          _dateFrom = picked;
        }
      }
    });
    _load();
  }

  void _resetFilters() {
    setState(() {
      _typeFilter = '';
      _projectIdFilter = null;
      _categoryFilter = '';
      _includeVoided = true;
      _datePreset = 'all';
      _dateFrom = null;
      _dateTo = null;
      _searchCtrl.clear();
    });
    _load();
  }

  Future<void> _openProjectPickerSheet() async {
    final searchCtrl = TextEditingController();
    final picked = await showModalBottomSheet<int?>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final q = searchCtrl.text.trim().toLowerCase();
          final filtered = _projects.where((p) {
            if (q.isEmpty) return true;
            return p.name.toLowerCase().contains(q) ||
                p.code.toLowerCase().contains(q);
          }).toList();

          return Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 14,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 18,
            ),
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
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const Text(
                  'Pilih Proyek Keuangan',
                  style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: searchCtrl,
                  onChanged: (_) => setSheetState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Cari kode atau nama proyek...',
                    prefixIcon: const Icon(Icons.search, size: 18),
                    isDense: true,
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(ctx).size.height * 0.45,
                  ),
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      ListTile(
                        dense: true,
                        leading: const Icon(
                          Icons.all_inclusive_rounded,
                          color: Color(0xFF1D4ED8),
                        ),
                        title: const Text(
                          'Semua Proyek',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        trailing: _projectIdFilter == null
                            ? const Icon(
                                Icons.check_circle,
                                color: Color(0xFF1D4ED8),
                                size: 18,
                              )
                            : null,
                        onTap: () => Navigator.pop(ctx, -1),
                      ),
                      const Divider(height: 1),
                      ...filtered.map(
                        (p) => ListTile(
                          dense: true,
                          title: Text(
                            '${p.code} — ${p.name}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          trailing: _projectIdFilter == p.id
                              ? const Icon(
                                  Icons.check_circle,
                                  color: Color(0xFF1D4ED8),
                                  size: 18,
                                )
                              : null,
                          onTap: () => Navigator.pop(ctx, p.id),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
    searchCtrl.dispose();
    if (picked == null || !mounted) return;
    setState(() => _projectIdFilter = picked == -1 ? null : picked);
    _load();
  }

  void _showSnack(String message, {bool isError = false, Color? bg}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: bg ?? (isError ? AppColors.danger : AppColors.success),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _openCreateTransaction() async {
    List<ProjectModel> projects = _projects;
    if (projects.isEmpty) {
      try {
        final res = await _projectsRepo.fetchProjects();
        projects = res.projects;
        if (mounted) setState(() => _projects = projects);
      } catch (e) {
        _showSnack('Gagal memuat daftar proyek: $e', isError: true);
        return;
      }
    }
    if (projects.isEmpty) {
      _showSnack('Belum ada proyek tersedia.', isError: true);
      return;
    }

    if (_categories.isEmpty) {
      await _loadCategories();
    }
    if (!mounted) return;

    final saved = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760, maxHeight: 720),
          child: _BatchCreateTransactionSheet(
            projects: projects,
            categories: _categories,
            storeTransactionsBatchUseCase: _storeTransactionsBatchUseCase,
            initialType: _tabIndex == 1 ? 'income' : 'expense',
          ),
        ),
      ),
    );

    if (saved != null && mounted) {
      unawaited(_load());
      _showSnack(
        saved == 'queued'
            ? 'Transaksi disimpan di perangkat dan masuk antrean sinkronisasi.'
            : 'Transaksi berhasil disimpan.',
        bg: saved == 'queued' ? AppColors.warning : AppColors.success,
      );
    }
  }

  void _openTransactionDetail(FinanceTransactionEntity tx) {
    final canVoid = AccessControl.canPermission(AppPermissions.financeCreate);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 26),
        child: SingleChildScrollView(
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
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      tx.category,
                      style: const TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  _typeBadge(tx.type),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                '${tx.type == 'expense' ? '-' : '+'} ${AppFormatters.rupiah(tx.amount)}',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: tx.type == 'expense'
                      ? const Color(0xFFDC2626)
                      : const Color(0xFF047857),
                  decoration: tx.isVoided ? TextDecoration.lineThrough : null,
                ),
              ),
              const SizedBox(height: 12),
              _detailRow('Proyek', tx.projectName),
              _detailRow('Tanggal', tx.date),
              _detailRow(
                'Sumber',
                tx.isSystem ? 'Otomatis Sistem' : 'Input Manual',
              ),
              if (tx.description.isNotEmpty)
                _detailRow('Deskripsi', tx.description),
              if (tx.isVoided)
                _detailRow(
                  'Status Void',
                  'Dibatalkan (${tx.voidReason ?? '-'})',
                ),
              if (tx.extraData.isNotEmpty) ...[
                const Divider(height: 20),
                const Text(
                  'Rincian Tambahan',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 6),
                ...tx.extraData.entries.map(
                  (e) => _detailRow(e.key, '${e.value ?? '-'}'),
                ),
              ],
              const SizedBox(height: 16),
              if (canVoid && !tx.isPendingSync && !tx.isVoided) ...[
                if (!tx.isSystem) ...[
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          key: Key('finance_detail_edit_${tx.id}'),
                          onPressed: () {
                            Navigator.pop(ctx);
                            _openEditTransactionDialog(tx);
                          },
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          label: const Text(
                            'Edit',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          key: Key('finance_detail_delete_${tx.id}'),
                          onPressed: () {
                            Navigator.pop(ctx);
                            _confirmDeleteTransaction(tx);
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFDC2626),
                            side: const BorderSide(color: Color(0xFFFECACA)),
                          ),
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 18,
                          ),
                          label: const Text(
                            'Hapus',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('finance_detail_edit_extra_button'),
                        onPressed: () {
                          Navigator.pop(ctx);
                          _openEditExtraDataDialog(tx);
                        },
                        icon: const Icon(Icons.edit_note_rounded, size: 18),
                        label: const Text(
                          'Edit Rincian',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    if (!tx.isSystem) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton.icon(
                          key: Key('finance_detail_void_${tx.id}'),
                          onPressed: () {
                            Navigator.pop(ctx);
                            _openVoidDialog(tx);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFDC2626),
                            foregroundColor: Colors.white,
                            elevation: 0,
                          ),
                          icon: const Icon(Icons.block_rounded, size: 17),
                          label: const Text(
                            'Void / Batal',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (tx.type != 'expense') ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          key: Key('finance_detail_receipt_${tx.id}'),
                          onPressed: () {
                            Navigator.pop(ctx);
                            _generateAndOpenDocument(tx, 'receipt');
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            elevation: 0,
                          ),
                          icon: const Icon(Icons.receipt_rounded, size: 17),
                          label: const Text(
                            'Buat Kwitansi',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          key: Key('finance_detail_invoice_${tx.id}'),
                          onPressed: () {
                            Navigator.pop(ctx);
                            _generateAndOpenDocument(tx, 'invoice');
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primary,
                            side: const BorderSide(color: AppColors.primary),
                          ),
                          icon: const Icon(
                            Icons.description_outlined,
                            size: 17,
                          ),
                          label: const Text(
                            'Buat Invoice',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
              if (tx.isSystem && !tx.isVoided)
                Container(
                  margin: const EdgeInsets.only(top: 8),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFBFDBFE)),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        size: 16,
                        color: Color(0xFF1D4ED8),
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Transaksi otomatis sistem hanya dapat dibatalkan melalui modul asalnya.',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF1E3A8A),
                          ),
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

  Future<void> _openEditTransactionDialog(FinanceTransactionEntity tx) async {
    final amountCtrl = TextEditingController(
      text: tx.amount == tx.amount.roundToDouble()
          ? '${tx.amount.toInt()}'
          : '${tx.amount}',
    );
    final categoryCtrl = TextEditingController(text: tx.category);
    final descCtrl = TextEditingController(text: tx.description);
    var selectedDate = DateTime.tryParse(tx.date) ?? DateTime.now();
    var saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: Text(
            tx.type == 'expense' ? 'Edit Pengeluaran' : 'Edit Pembayaran',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: categoryCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Kategori',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: amountCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Nominal (Rp)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Deskripsi',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: saving
                      ? null
                      : () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: selectedDate,
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (picked != null) {
                            setModalState(() => selectedDate = picked);
                          }
                        },
                  icon: const Icon(Icons.calendar_today_rounded, size: 16),
                  label: Text(
                    'Tanggal: ${selectedDate.toIso8601String().split('T').first}',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: saving
                  ? null
                  : () async {
                      final amount = double.tryParse(
                        amountCtrl.text.replaceAll(RegExp(r'[^0-9.]'), ''),
                      );
                      if (amount == null || amount <= 0) {
                        _showSnack('Nominal harus lebih dari 0', isError: true);
                        return;
                      }
                      setModalState(() => saving = true);
                      try {
                        final msg = await _repo.updateTransaction(
                          tx.id,
                          projectId: tx.projectId ?? 0,
                          type: tx.type,
                          category: categoryCtrl.text.trim(),
                          amount: amount,
                          date: selectedDate.toIso8601String().split('T').first,
                          description: descCtrl.text.trim(),
                        );
                        if (!mounted || !ctx.mounted) return;
                        Navigator.pop(ctx);
                        _showSnack(msg, bg: AppColors.success);
                        await _load();
                      } on ApiException catch (e) {
                        setModalState(() => saving = false);
                        _showSnack(e.message, isError: true);
                      } catch (e) {
                        setModalState(() => saving = false);
                        _showSnack('Gagal memperbarui: $e', isError: true);
                      }
                    },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    amountCtrl.dispose();
    categoryCtrl.dispose();
    descCtrl.dispose();
  }

  Future<void> _confirmDeleteTransaction(FinanceTransactionEntity tx) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Transaksi'),
        content: Text(
          'Hapus transaksi "${tx.description.isNotEmpty ? tx.description : tx.category}" senilai ${AppFormatters.rupiah(tx.amount)}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final msg = await _repo.deleteTransaction(tx.id);
      if (!mounted) return;
      _showSnack(msg, bg: AppColors.success);
      await _load();
    } on ApiException catch (e) {
      _showSnack(e.message, isError: true);
    } catch (e) {
      _showSnack('Gagal menghapus transaksi: $e', isError: true);
    }
  }

  Future<void> _generateAndOpenDocument(
    FinanceTransactionEntity tx,
    String documentType,
  ) async {
    if (!AppServices.isInitialized) return;
    _showSnack(
      documentType == 'receipt'
          ? 'Membuat Kwitansi...'
          : 'Membuat Invoice...',
      bg: AppColors.primary,
    );
    try {
      final doc = await _repo.generateDocumentFromTransaction(
        tx.id,
        documentType: documentType,
      );
      final pdfRes = await AppServices.instance.apiClient.getBytes(doc.pdfPath);
      if (!mounted) return;
      final label = doc.documentType == 'receipt' ? 'Kwitansi' : 'Invoice';
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PdfPreviewPage(
            title: '$label ${doc.documentNumber}',
            bytes: pdfRes.bodyBytes,
          ),
        ),
      );
    } on ApiException catch (e) {
      _showSnack(e.message, isError: true);
    } catch (e) {
      _showSnack('Gagal membuat dokumen: $e', isError: true);
    }
  }

  Future<void> _openEditExtraDataDialog(FinanceTransactionEntity tx) async {
    final keyCtrl = TextEditingController();
    final valCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Edit Rincian Tambahan',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: keyCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nama Kolom *',
                  hintText: 'Cth: Metode Transfer / No. Kwitansi',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Nama kolom wajib diisi'
                    : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: valCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nilai / Isi *',
                  hintText: 'Cth: Transfer BCA / Lunas',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Nilai wajib diisi'
                    : null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    if (ok == true && mounted) {
      try {
        final msg = await _bloc.updateExtraData(
          tx.id,
          fieldKey: keyCtrl.text,
          fieldValue: valCtrl.text,
        );
        _showSnack(msg);
        _load();
      } catch (e) {
        _showSnack(e.toString(), isError: true);
      }
    }
    keyCtrl.dispose();
    valCtrl.dispose();
  }

  Future<void> _openVoidDialog(FinanceTransactionEntity tx) async {
    final reasonCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    const quickReasons = [
      'Salah input nominal',
      'Transaksi ganda',
      'Dibatalkan proyek',
    ];

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Batalkan (Void) Transaksi?',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${tx.category} — ${AppFormatters.rupiah(tx.amount)}',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: List.generate(quickReasons.length, (i) {
                  return ActionChip(
                    key: Key('finance_void_reason_$i'),
                    label: Text(
                      quickReasons[i],
                      style: const TextStyle(fontSize: 11),
                    ),
                    onPressed: () => reasonCtrl.text = quickReasons[i],
                  );
                }),
              ),
              const SizedBox(height: 10),
              TextFormField(
                key: const Key('finance_void_reason_field'),
                controller: reasonCtrl,
                decoration: const InputDecoration(
                  labelText: 'Alasan Pembatalan *',
                  hintText: 'Minimal 3 karakter...',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => (v == null || v.trim().length < 3)
                    ? 'Alasan minimal 3 karakter'
                    : null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Tutup'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: const Text('Konfirmasi Void'),
          ),
        ],
      ),
    );

    if (ok == true && mounted) {
      try {
        final msg = await _bloc.voidTransaction(tx.id, reasonCtrl.text);
        _showSnack(msg);
        _load();
      } catch (e) {
        _showSnack(e.toString(), isError: true);
      }
    }
    reasonCtrl.dispose();
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.ink,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _typeBadge(String type) {
    final isExpense = type == 'expense';
    final color = isExpense ? const Color(0xFFDC2626) : const Color(0xFF047857);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        isExpense ? 'Pengeluaran' : 'Pemasukan',
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canCreate = AccessControl.canPermission(AppPermissions.financeCreate);
    final selectedProjectLabel = _projectIdFilter == null
        ? 'Semua Proyek'
        : _projects
                  .where((p) => p.id == _projectIdFilter)
                  .map((p) => p.name)
                  .firstOrNull ??
              'Proyek Dipilih';

    return BlocProvider.value(
      value: _bloc,
      child: BlocBuilder<FinanceBloc, FinanceState>(
        builder: (context, state) {
          return Scaffold(
            backgroundColor: AppColors.background,
            floatingActionButton: canCreate
                ? FloatingActionButton.extended(
                    key: const Key('finance_create_button'),
                    onPressed: _openCreateTransaction,
                    backgroundColor: const Color(0xFF1E40AF),
                    foregroundColor: Colors.white,
                    elevation: 2,
                    icon: const Icon(Icons.add_rounded, size: 20),
                    label: const Text(
                      'Catat',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                  )
                : null,
            body: Column(
              children: [
                _buildVisualHeader(),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 92),
                      children: [
                        if (_data.fromCache)
                          Container(
                            padding: const EdgeInsets.all(11),
                            margin: const EdgeInsets.only(bottom: 12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFFBEB),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: const Color(0xFFFDE68A),
                              ),
                            ),
                            child: const Row(
                              children: [
                                Icon(
                                  Icons.wifi_off_rounded,
                                  size: 18,
                                  color: Color(0xFFD97706),
                                ),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Mode Offline — menampilkan cache lokal. Transaksi baru disimpan ke antrean offline.',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF92400E),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (_tabIndex == 3) ...[
                          _buildHistoryTopBar(canCreate),
                          const SizedBox(height: 12),
                          _buildFilterCard(selectedProjectLabel),
                          const SizedBox(height: 12),
                          _buildTransactionsList(),
                        ] else ...[
                          _buildSummaryCard(selectedProjectLabel),
                          const SizedBox(height: 14),
                          _buildStatistikCard(canCreate),
                          const SizedBox(height: 16),
                          if (_tabIndex == 0)
                            _buildBudgetBreakdownCard()
                          else
                            _buildCategoryBreakdownCard(),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildVisualHeader() {
    final topPad = MediaQuery.of(context).padding.top;
    const tabs = ['Budget', 'Pemasukan', 'Pengeluaran', 'Riwayat'];

    return Container(
      padding: EdgeInsets.fromLTRB(12, topPad + 8, 12, 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                key: const Key('finance_back_button'),
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: AppColors.ink,
                  size: 19,
                ),
                tooltip: 'Kembali',
              ),
              const Expanded(
                child: Text(
                  'Keuangan Proyek',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final m in const [
                      ('monthly', 'Bulanan'),
                      ('yearly', 'Tahunan'),
                      ('all', 'Semua'),
                    ])
                      GestureDetector(
                        onTap: () => _setPeriodMode(m.$1),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: _periodMode == m.$1
                                ? Colors.white
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(999),
                            boxShadow: _periodMode == m.$1
                                ? [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.05,
                                      ),
                                      blurRadius: 4,
                                      offset: const Offset(0, 1),
                                    ),
                                  ]
                                : null,
                          ),
                          child: Text(
                            m.$2,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: _periodMode == m.$1
                                  ? const Color(0xFF1E40AF)
                                  : AppColors.muted,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (_periodMode != 'all') ...[
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  onPressed: () => _stepPeriod(-1),
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(
                    Icons.chevron_left_rounded,
                    color: AppColors.muted,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  _periodTitle(),
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  onPressed: () => _stepPeriod(1),
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.muted,
                    size: 22,
                  ),
                ),
              ],
            ),
          ] else
            const SizedBox(height: 6),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              children: [
                for (int i = 0; i < tabs.length; i++)
                  Expanded(
                    child: GestureDetector(
                      key: Key('finance_tab_$i'),
                      onTap: () {
                        if (_tabIndex == i) return;
                        setState(() {
                          _tabIndex = i;
                          _selectedSliceIndex = null;
                        });
                        _load();
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: _tabIndex == i
                              ? Colors.white
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(999),
                          boxShadow: _tabIndex == i
                              ? [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.05),
                                    blurRadius: 4,
                                    offset: const Offset(0, 1),
                                  ),
                                ]
                              : null,
                        ),
                        child: Text(
                          tabs[i],
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: _tabIndex == i
                                ? FontWeight.w800
                                : FontWeight.w600,
                            color: _tabIndex == i
                                ? const Color(0xFF1E40AF)
                                : AppColors.muted,
                          ),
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

  String _maskedRupiah(double amount) =>
      _hideAmounts ? 'Rp ••••••' : AppFormatters.rupiah(amount);

  Widget _buildSummaryCard(String selectedProjectLabel) {
    final String label;
    final double value;
    final Color accent;
    if (_tabIndex == 0) {
      label = 'Sisa Budget Proyek';
      value = _data.remainingBudget;
      accent = value < 0 ? const Color(0xFFDC2626) : const Color(0xFF1D4ED8);
    } else if (_tabIndex == 1) {
      label = 'Total Pemasukan';
      value = _data.totalIncome;
      accent = const Color(0xFF047857);
    } else {
      label = 'Total Pengeluaran';
      value = _data.totalExpense;
      accent = const Color(0xFF0F172A);
    }

    return Container(
      key: const Key('finance_monitor_strip'),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.muted,
                  ),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _maskedRupiah(value),
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w900,
                      color: accent,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          InkWell(
            onTap: _openProjectPickerSheet,
            borderRadius: BorderRadius.circular(999),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 145),
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      selectedProjectLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 3),
                  const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 17,
                    color: AppColors.ink,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            key: const Key('finance_privacy_toggle'),
            onPressed: () => setState(() => _hideAmounts = !_hideAmounts),
            visualDensity: VisualDensity.compact,
            tooltip: _hideAmounts ? 'Tampilkan nominal' : 'Sembunyikan nominal',
            icon: Icon(
              _hideAmounts
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
              size: 20,
              color: AppColors.muted,
            ),
          ),
        ],
      ),
    );
  }

  List<FinanceDonutSegment> _activeDonutSegments() {
    if (_tabIndex == 0) {
      if (_data.totalBudget <= 0 && _data.totalSpent <= 0) return const [];
      final spent = _data.totalSpent.clamp(0.0, double.infinity);
      final remaining = _data.remainingBudget > 0 ? _data.remainingBudget : 0.0;
      final base = spent + remaining;
      if (base <= 0) return const [];
      final spentPct = (spent / base) * 100.0;
      final remPct = (remaining / base) * 100.0;
      return [
        FinanceDonutSegment(
          label: 'Terpakai',
          amount: spent,
          count: 1,
          percentage: double.parse(spentPct.toStringAsFixed(1)),
          color: spent > _data.totalBudget
              ? const Color(0xFFDC2626)
              : const Color(0xFFD97706),
        ),
        FinanceDonutSegment(
          label: 'Sisa Budget',
          amount: remaining,
          count: 1,
          percentage: double.parse(remPct.toStringAsFixed(1)),
          color: const Color(0xFF047857),
        ),
      ];
    }

    final list = _tabIndex == 1
        ? _data.incomeCategoryBreakdown
        : _data.expenseCategoryBreakdown;
    return [
      for (int i = 0; i < list.length; i++)
        FinanceDonutSegment(
          label: list[i].category,
          amount: list[i].total,
          count: list[i].count,
          percentage: list[i].percentage,
          color: kFinanceChartPalette[i % kFinanceChartPalette.length],
        ),
    ];
  }

  Future<void> _openDownloadSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const Text(
              'Unduh Laporan Keuangan',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              'Periode: ${_dateRangePillLabel()}',
              style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
            ),
            const SizedBox(height: 14),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFF1D4ED8).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.picture_as_pdf_outlined,
                  color: Color(0xFF1D4ED8),
                ),
              ),
              title: const Text(
                'Buka Generator Laporan (PDF / Excel)',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              subtitle: const Text(
                'Ekspor laporan resmi proyek lengkap dengan tanda tangan.',
                style: TextStyle(fontSize: 12),
              ),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.pushNamed(context, ReportsExportPage.routeName);
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFF047857).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.copy_rounded, color: Color(0xFF047857)),
              ),
              title: const Text(
                'Salin Ringkasan Periode Ini',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              subtitle: const Text(
                'Salin rincian kategori & total ke clipboard.',
                style: TextStyle(fontSize: 12),
              ),
              onTap: () {
                final segs = _activeDonutSegments();
                final buf = StringBuffer()
                  ..writeln('Ringkasan Keuangan (${_dateRangePillLabel()})')
                  ..writeln(
                    'Pemasukan: ${AppFormatters.rupiah(_data.totalIncome)}',
                  )
                  ..writeln(
                    'Pengeluaran: ${AppFormatters.rupiah(_data.totalExpense)}',
                  );
                for (final s in segs) {
                  buf.writeln(
                    '- ${s.label}: ${AppFormatters.rupiah(s.amount)} (${s.percentage.toStringAsFixed(1)}%)',
                  );
                }
                Clipboard.setData(ClipboardData(text: buf.toString()));
                Navigator.pop(ctx);
                _showSnack('Ringkasan keuangan disalin ke clipboard.');
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatistikCard(bool canCreate) {
    final segments = _activeDonutSegments();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Text(
              'Statistik',
              style: TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(width: 10),
            InkWell(
              onTap: _openDownloadSheet,
              borderRadius: BorderRadius.circular(999),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AppColors.border),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.download_rounded,
                      size: 14,
                      color: AppColors.ink,
                    ),
                    SizedBox(width: 4),
                    Text(
                      'Download',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const Spacer(),
            InkWell(
              onTap: _pickCustomDateRange,
              borderRadius: BorderRadius.circular(999),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _dateRangePillLabel(),
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(width: 3),
                    const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 15,
                      color: AppColors.ink,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.border),
          ),
          child: _loading && segments.isEmpty
              ? const SizedBox(
                  height: 156,
                  child: Center(child: CircularProgressIndicator()),
                )
              : segments.isEmpty
              ? Column(
                  children: [
                    Row(
                      children: [
                        SizedBox(
                          width: 110,
                          height: 110,
                          child: CustomPaint(
                            painter: _EmptyRingPainter(),
                            child: const Center(
                              child: Text(
                                '0%',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.muted,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _tabIndex == 0
                                    ? 'Belum ada data anggaran proyek.'
                                    : 'Belum ada data ${_tabIndex == 1 ? 'pemasukan' : 'pengeluaran'} pada periode ini.',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.ink,
                                ),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Catat transaksi baru atau ubah periode waktu di atas.',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.muted,
                                ),
                              ),
                              if (canCreate && _tabIndex != 0) ...[
                                const SizedBox(height: 10),
                                OutlinedButton.icon(
                                  onPressed: _openCreateTransaction,
                                  icon: const Icon(Icons.add_rounded, size: 16),
                                  label: const Text('Catat Transaksi'),
                                  style: OutlinedButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                )
              : FinanceDonutChart(
                  segments: segments,
                  hideAmounts: _hideAmounts,
                  selectedIndex: _selectedSliceIndex,
                  onSelectSegment: (idx) =>
                      setState(() => _selectedSliceIndex = idx),
                ),
        ),
      ],
    );
  }

  Widget _buildBudgetBreakdownCard() {
    Widget metricRow(
      IconData icon,
      Color color,
      String title,
      String value,
      String subtitle,
    ) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              value,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Rincian Anggaran Proyek',
          style: TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              metricRow(
                Icons.account_balance_wallet_outlined,
                const Color(0xFF1D4ED8),
                'Total RAB Proyek',
                _maskedRupiah(_data.totalBudget),
                'Serapan anggaran ${_data.utilizationPercent.toStringAsFixed(1)}%',
              ),
              const Divider(height: 1),
              metricRow(
                Icons.trending_down_rounded,
                const Color(0xFFD97706),
                'Total Terpakai',
                _maskedRupiah(_data.totalSpent),
                'Akumulasi pengeluaran & realisasi',
              ),
              const Divider(height: 1),
              metricRow(
                Icons.local_shipping_outlined,
                const Color(0xFF047857),
                'Material Diterima',
                _maskedRupiah(_data.materialDeliveredValue),
                'Pending/Disetujui: ${_maskedRupiah(_data.materialPendingValue)}',
              ),
              const Divider(height: 1),
              metricRow(
                Icons.construction_outlined,
                const Color(0xFF7C3AED),
                'Sewa Alat Aktif',
                '${_maskedRupiah(_data.equipmentActiveDailyCost)}/hr',
                '${_data.equipmentBorrowedCount} unit sedang dipinjam',
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCategoryBreakdownCard() {
    final list = _tabIndex == 1
        ? _data.incomeCategoryBreakdown
        : _data.expenseCategoryBreakdown;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Rincian per Kategori',
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
            ),
            TextButton(
              onPressed: () => setState(() => _tabIndex = 3),
              child: const Text(
                'Lihat Semua',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.border),
          ),
          child: list.isEmpty
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: Text(
                      'Belum ada rincian kategori pada periode ini.',
                      style: TextStyle(color: AppColors.muted, fontSize: 13),
                    ),
                  ),
                )
              : Column(
                  children: [
                    for (int i = 0; i < list.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      FinanceCategoryBreakdownRow(
                        category: list[i].category,
                        amount: list[i].total,
                        count: list[i].count,
                        percentage: list[i].percentage,
                        color:
                            kFinanceChartPalette[i %
                                kFinanceChartPalette.length],
                        hideAmounts: _hideAmounts,
                        onTap: () => _openCategoryTransactionsSheet(list[i]),
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }

  Future<void> _openCategoryTransactionsSheet(FinanceCategoryStat stat) async {
    final targetType = _tabIndex == 1 ? 'income' : 'expense';
    final matching = _data.transactions.where((tx) {
      final txCat = tx.category.trim().isEmpty ? 'Lainnya' : tx.category;
      return tx.type == targetType && txCat == stat.category && !tx.isVoided;
    }).toList();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.62,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        builder: (ctx, scrollCtrl) => Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          stat.category,
                          style: const TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '${stat.count} transaksi · ${_maskedRupiah(stat.total)} (${stat.percentage.toStringAsFixed(1)}%)',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.muted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      setState(() {
                        _tabIndex = 3;
                        _categoryFilter = stat.category;
                      });
                      _load();
                    },
                    child: const Text('Lihat Semua'),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: matching.isEmpty
                  ? const Center(
                      child: Text(
                        'Tidak ada daftar transaksi lokal untuk kategori ini.',
                        style: TextStyle(color: AppColors.muted),
                      ),
                    )
                  : ListView.separated(
                      controller: scrollCtrl,
                      padding: const EdgeInsets.all(16),
                      itemCount: matching.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (ctx, i) {
                        final tx = matching[i];
                        return InkWell(
                          onTap: () {
                            Navigator.pop(ctx);
                            _openTransactionDetail(tx);
                          },
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        tx.description.isNotEmpty
                                            ? tx.description
                                            : tx.category,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${tx.projectName} · ${tx.date}',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: AppColors.muted,
                                        ),
                                      ),
                                      if (tx.isPendingSync) ...[
                                        const SizedBox(height: 4),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 7,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFFEF3C7),
                                            borderRadius: BorderRadius.circular(
                                              99,
                                            ),
                                          ),
                                          child: const Text(
                                            'Menunggu Sinkron',
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                              color: Color(0xFF92400E),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  _maskedRupiah(tx.amount),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13.5,
                                    color: tx.type == 'income'
                                        ? const Color(0xFF047857)
                                        : const Color(0xFFDC2626),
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
        ),
      ),
    );
  }

  Widget _buildHistoryTopBar(bool canCreate) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Riwayat Buku Kas',
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              SizedBox(height: 3),
              Text(
                'Catatan manual, sistem, dan buku kas terintegrasi dalam satu daftar.',
                style: TextStyle(fontSize: 11.5, color: AppColors.muted),
              ),
            ],
          ),
        ),
        if (canCreate)
          IconButton(
            tooltip: 'Catat transaksi',
            onPressed: _openCreateTransaction,
            icon: const Icon(
              Icons.add_circle_outline_rounded,
              color: Color(0xFF1D4ED8),
            ),
          ),
      ],
    );
  }

  Widget _buildFilterCard(String selectedProjectLabel) {
    final presets = const [
      ('today', 'Hari Ini'),
      ('7d', '7 Hari Terakhir'),
      ('month', 'Bulan Ini'),
      ('year', 'Tahun Ini'),
      ('all', 'Semua Periode'),
    ];
    final activeCategoryNames = _categories
        .map((c) => c['name']?.toString() ?? '')
        .where((n) => n.isNotEmpty)
        .toSet()
        .toList();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Filter Transaksi',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              TextButton.icon(
                key: const Key('finance_reset_filter_button'),
                onPressed: _resetFilters,
                icon: const Icon(Icons.restart_alt_rounded, size: 15),
                label: const Text(
                  'Reset',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          InkWell(
            key: const Key('finance_project_filter_button'),
            borderRadius: BorderRadius.circular(12),
            onTap: _openProjectPickerSheet,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.folder_outlined,
                    size: 18,
                    color: Color(0xFF1D4ED8),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      selectedProjectLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: AppColors.muted,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: presets.map((p) {
                final active = _datePreset == p.$1;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ActionChip(
                    key: Key('finance_date_preset_${p.$1}'),
                    label: Text(
                      p.$2,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: active ? const Color(0xFF1D4ED8) : AppColors.ink,
                      ),
                    ),
                    backgroundColor: active
                        ? const Color(0xFFEFF6FF)
                        : const Color(0xFFF8FAFC),
                    side: BorderSide(
                      color: active
                          ? const Color(0xFF93C5FD)
                          : AppColors.border,
                    ),
                    onPressed: () => _applyDatePreset(p.$1),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => _pickFilterDate(isStart: true),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Text(
                      _dateFrom == null
                          ? 'Dari (DD/MM/YYYY)'
                          : _toDisplayDate(_dateFrom),
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => _pickFilterDate(isStart: false),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Text(
                      _dateTo == null
                          ? 'Sampai (DD/MM/YYYY)'
                          : _toDisplayDate(_dateTo),
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final opt in const [
                ('', 'Semua'),
                ('income', 'Pemasukan'),
                ('expense', 'Pengeluaran'),
              ])
                ChoiceChip(
                  label: Text(opt.$2),
                  selected: _typeFilter == opt.$1,
                  selectedColor: const Color(0xFF1D4ED8),
                  labelStyle: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: _typeFilter == opt.$1 ? Colors.white : AppColors.ink,
                  ),
                  onSelected: (_) {
                    setState(() => _typeFilter = opt.$1);
                    _load();
                  },
                ),
            ],
          ),
          if (activeCategoryNames.isNotEmpty) ...[
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: activeCategoryNames.contains(_categoryFilter)
                  ? _categoryFilter
                  : '',
              isExpanded: true,
              decoration: InputDecoration(
                isDense: true,
                filled: true,
                fillColor: const Color(0xFFF8FAFC),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
              ),
              items: [
                const DropdownMenuItem(
                  value: '',
                  child: Text('Semua Kategori'),
                ),
                ...activeCategoryNames.map(
                  (c) => DropdownMenuItem(value: c, child: Text(c)),
                ),
              ],
              onChanged: (v) {
                setState(() => _categoryFilter = v ?? '');
                _load();
              },
            ),
          ],
          const SizedBox(height: 8),
          TextField(
            controller: _searchCtrl,
            onChanged: (_) {
              _debounce?.cancel();
              _debounce = Timer(const Duration(milliseconds: 300), _load);
            },
            decoration: InputDecoration(
              hintText: 'Cari kategori, proyek, atau deskripsi...',
              prefixIcon: const Icon(Icons.search_rounded, size: 18),
              isDense: true,
              filled: true,
              fillColor: const Color(0xFFF8FAFC),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: AppColors.border),
              ),
            ),
          ),
          const SizedBox(height: 6),
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () {
              setState(() => _includeVoided = !_includeVoided);
              _load();
            },
            child: Row(
              children: [
                Checkbox(
                  value: _includeVoided,
                  onChanged: (v) {
                    setState(() => _includeVoided = v ?? true);
                    _load();
                  },
                ),
                const Expanded(
                  child: Text(
                    'Tampilkan Transaksi Void (Dibatalkan)',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTransactionsList() {
    if (_loading && _data.transactions.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 32),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null && _data.transactions.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Text(_error!, style: const TextStyle(color: AppColors.danger)),
      );
    }
    if (_data.transactions.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: const Center(
          child: Text(
            'Belum ada transaksi keuangan sesuai filter.',
            style: TextStyle(fontSize: 12.5, color: AppColors.muted),
          ),
        ),
      );
    }

    return Column(
      children: List.generate(_data.transactions.length, (index) {
        final tx = _data.transactions[index];
        final isExpense = tx.type == 'expense';
        final amountColor = isExpense
            ? const Color(0xFFDC2626)
            : const Color(0xFF047857);

        return StaggeredEntrance(
          key: ValueKey('finance_stagger_${tx.id}'),
          index: index,
          child: SpringPressButton(
            borderRadius: BorderRadius.circular(14),
            child: Card(
              key: Key('finance_tx_${tx.id}'),
              margin: const EdgeInsets.only(bottom: 10),
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: AppColors.border),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => _openTransactionDetail(tx),
            child: Padding(
              padding: const EdgeInsets.all(13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _typeBadge(tx.type),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: tx.isSystem
                              ? const Color(0xFFEFF6FF)
                              : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          tx.isSystem ? 'Otomatis Sistem' : 'Input Manual',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: tx.isSystem
                                ? const Color(0xFF1D4ED8)
                                : AppColors.muted,
                          ),
                        ),
                      ),
                      if (tx.isVoided) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Text(
                            'Void',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFDC2626),
                            ),
                          ),
                        ),
                      ],
                      if (tx.isPendingSync) ...[
                        const SizedBox(width: 6),
                        Icon(
                          Icons.wifi_off_rounded,
                          key: Key('finance_pending_wifi_${tx.id}'),
                          size: 15,
                          color: const Color(0xFFD97706),
                        ),
                      ],
                      const Spacer(),
                      Text(
                        tx.date,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tx.category,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.ink,
                                decoration: tx.isVoided
                                    ? TextDecoration.lineThrough
                                    : null,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              tx.projectName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${isExpense ? '-' : '+'} ${AppFormatters.rupiah(tx.amount)}',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: amountColor,
                          decoration: tx.isVoided
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                    ],
                  ),
                  if (tx.description.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      tx.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                  if (AccessControl.canPermission(
                        AppPermissions.financeCreate,
                      ) &&
                      !tx.isPendingSync &&
                      !tx.isVoided) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (!tx.isSystem) ...[
                          _txQuickActionChip(
                            key: Key('finance_row_edit_${tx.id}'),
                            icon: Icons.edit_outlined,
                            label: 'Edit',
                            color: AppColors.primary,
                            onTap: () => _openEditTransactionDialog(tx),
                          ),
                          _txQuickActionChip(
                            key: Key('finance_row_delete_${tx.id}'),
                            icon: Icons.delete_outline_rounded,
                            label: 'Hapus',
                            color: AppColors.danger,
                            onTap: () => _confirmDeleteTransaction(tx),
                          ),
                        ],
                        if (!isExpense) ...[
                          _txQuickActionChip(
                            key: Key('finance_row_receipt_${tx.id}'),
                            icon: Icons.receipt_rounded,
                            label: 'Kwitansi',
                            color: AppColors.success,
                            onTap: () =>
                                _generateAndOpenDocument(tx, 'receipt'),
                          ),
                          _txQuickActionChip(
                            key: Key('finance_row_invoice_${tx.id}'),
                            icon: Icons.description_outlined,
                            label: 'Invoice',
                            color: AppColors.primary,
                            onTap: () =>
                                _generateAndOpenDocument(tx, 'invoice'),
                          ),
                        ],
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
            ),
          ),
        );
      }),
    );
  }

  Widget _txQuickActionChip({
    Key? key,
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return SpringPressButton(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        key: key,
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13.5, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FinanceDraft {
  _FinanceDraft({required this.type}) : date = DateTime.now();

  String type;
  String categoryKey = '__manual__';
  DateTime date;
  final amount = TextEditingController();
  final description = TextEditingController();
  final customCategory = TextEditingController();
  final customExtras = <String, TextEditingController>{};

  void dispose() {
    amount.dispose();
    description.dispose();
    customCategory.dispose();
    for (final controller in customExtras.values) {
      controller.dispose();
    }
  }
}

class _BatchCreateTransactionSheet extends StatefulWidget {
  final List<ProjectModel> projects;
  final List<Map<String, dynamic>> categories;
  final StoreFinanceTransactionsBatchUseCase storeTransactionsBatchUseCase;
  final String initialType;

  const _BatchCreateTransactionSheet({
    required this.projects,
    required this.categories,
    required this.storeTransactionsBatchUseCase,
    required this.initialType,
  });

  @override
  State<_BatchCreateTransactionSheet> createState() =>
      _BatchCreateTransactionSheetState();
}

class _BatchCreateTransactionSheetState
    extends State<_BatchCreateTransactionSheet> {
  final _formKey = GlobalKey<FormState>();
  final _scrollController = ScrollController();
  late int _projectId;
  late final List<_FinanceDraft> _drafts;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _projectId = widget.projects.first.id;
    _drafts = [_newDraft()];
  }

  _FinanceDraft _newDraft() {
    final draft = _FinanceDraft(type: widget.initialType);
    final categories = _categoriesFor(draft.type);
    if (categories.isNotEmpty) draft.categoryKey = '${categories.first['id']}';
    _syncDynamicFields(draft);
    return draft;
  }

  List<Map<String, dynamic>> _categoriesFor(String type) => widget.categories
      .where(
        (category) =>
            category['type']?.toString() == type &&
            category['is_active'] != false,
      )
      .toList();

  Map<String, dynamic>? _categoryFor(_FinanceDraft draft) {
    for (final category in widget.categories) {
      if ('${category['id']}' == draft.categoryKey) return category;
    }
    return null;
  }

  List<Map<String, dynamic>> _fieldsFor(_FinanceDraft draft) {
    final raw = _categoryFor(draft)?['custom_fields'];
    return raw is List
        ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
        : const [];
  }

  void _syncDynamicFields(_FinanceDraft draft) {
    final fields = _fieldsFor(draft);
    final keys = fields
        .map((field) => field['key']?.toString() ?? '')
        .where((key) => key.isNotEmpty)
        .toSet();
    for (final key in draft.customExtras.keys.toList()) {
      if (!keys.contains(key)) draft.customExtras.remove(key)?.dispose();
    }
    for (final key in keys) {
      draft.customExtras.putIfAbsent(key, TextEditingController.new);
    }
  }

  String _date(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

  String _displayDate(DateTime value) =>
      '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}';

  String _amountText(TextEditingController controller) =>
      controller.text.replaceAll(RegExp(r'[^0-9]'), '');

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Periksa nominal, kategori, tanggal, dan keterangan transaksi.'),
            backgroundColor: AppColors.danger,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }
    final items = <Map<String, dynamic>>[];
    for (final draft in _drafts) {
      final category = _categoryFor(draft);
      final amount = double.tryParse(_amountText(draft.amount)) ?? 0;
      final extraData = <String, dynamic>{};
      for (final field in _fieldsFor(draft)) {
        final key = field['key']?.toString() ?? '';
        final value = draft.customExtras[key]?.text.trim() ?? '';
        if (key.isNotEmpty && value.isNotEmpty) extraData[key] = value;
      }
      items.add({
        if (category != null) 'finance_category_id': category['id'],
        if (category == null)
          'custom_category_name': draft.customCategory.text.trim(),
        'custom_category_type': draft.type,
        'type': draft.type,
        'amount': amount,
        'date': _date(draft.date),
        'description': draft.description.text.trim(),
        if (extraData.isNotEmpty) 'extra_data': extraData,
      });
    }
    setState(() => _saving = true);
    try {
      await widget.storeTransactionsBatchUseCase(
        projectId: _projectId,
        items: items,
      );
      if (mounted) Navigator.pop(context, 'success');
    } on FinanceOfflineQueuedException {
      if (!mounted) return;
      Navigator.pop(context, 'queued');
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString()),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

  InputDecoration _input({String? hint}) => InputDecoration(
    hintText: hint,
    filled: true,
    fillColor: const Color(0xFFF8FAFC),
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(11),
      borderSide: const BorderSide(color: AppColors.border),
    ),
  );

  Widget _label(String text, {bool required = false}) => Text(
    required ? '$text *' : text,
    style: const TextStyle(
      fontSize: 11.5,
      fontWeight: FontWeight.w700,
      color: AppColors.ink,
    ),
  );

  Widget _dynamicField(_FinanceDraft draft, Map<String, dynamic> field) {
    final key = field['key']?.toString() ?? '';
    final type = field['field_type']?.toString() ?? 'text';
    final label = field['label']?.toString() ?? key;
    final options = (field['options'] as List? ?? const [])
        .map((e) => '$e')
        .toList();
    final controller = draft.customExtras[key]!;
    if (type == 'select' && options.isNotEmpty) {
      return DropdownButtonFormField<String>(
        initialValue: options.contains(controller.text)
            ? controller.text
            : null,
        decoration: _input(),
        items: options
            .map(
              (option) => DropdownMenuItem(value: option, child: Text(option)),
            )
            .toList(),
        onChanged: (value) => setState(() => controller.text = value ?? ''),
      );
    }
    return TextFormField(
      controller: controller,
      keyboardType: type == 'number'
          ? TextInputType.number
          : TextInputType.text,
      readOnly: type == 'date',
      onTap: type == 'date'
          ? () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: draft.date,
                firstDate: DateTime(2020),
                lastDate: DateTime(2035),
              );
              if (picked != null) controller.text = _date(picked);
            }
          : null,
      decoration: _input(
        hint: type == 'date' ? 'Pilih tanggal' : null,
      ).copyWith(labelText: label),
    );
  }

  Widget _draftCard(int index, _FinanceDraft draft) {
    final categories = _categoriesFor(draft.type);
    final isManual = draft.categoryKey == '__manual__';
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Transaksi ${index + 1}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (_drafts.length > 1)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: AppColors.danger,
                      size: 19,
                    ),
                    onPressed: () => setState(() {
                      final removed = _drafts.removeAt(index);
                      removed.dispose();
                    }),
                  ),
              ],
            ),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'income', label: Text('Pemasukan')),
                ButtonSegment(value: 'expense', label: Text('Pengeluaran')),
              ],
              selected: {draft.type},
              onSelectionChanged: (value) => setState(() {
                draft.type = value.first;
                draft.categoryKey = '__manual__';
                _syncDynamicFields(draft);
                final next = _categoriesFor(draft.type);
                if (next.isNotEmpty) draft.categoryKey = '${next.first['id']}';
                _syncDynamicFields(draft);
              }),
            ),
            const SizedBox(height: 10),
            _label('Nominal (Rp)', required: true),
            const SizedBox(height: 4),
            TextFormField(
              controller: draft.amount,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: _input(hint: '0').copyWith(
                prefixText: 'Rp ',
                prefixStyle: const TextStyle(
                  color: AppColors.muted,
                  fontWeight: FontWeight.w700,
                ),
              ),
              validator: (value) =>
                  (double.tryParse(_amountText(draft.amount)) ?? 0) <= 0
                  ? 'Nominal wajib lebih dari 0'
                  : null,
            ),
            const SizedBox(height: 10),
            _label('Kategori', required: true),
            const SizedBox(height: 4),
            DropdownButtonFormField<String>(
              initialValue:
                  categories.any(
                    (category) => '${category['id']}' == draft.categoryKey,
                  )
                  ? draft.categoryKey
                  : '__manual__',
              isExpanded: true,
              decoration: _input(),
              items: [
                ...categories.map(
                  (category) => DropdownMenuItem(
                    value: '${category['id']}',
                    child: Text(category['name']?.toString() ?? '-'),
                  ),
                ),
                const DropdownMenuItem(
                  value: '__manual__',
                  child: Text('Lainnya (Ketik)'),
                ),
              ],
              onChanged: (value) => setState(() {
                draft.categoryKey = value ?? '__manual__';
                _syncDynamicFields(draft);
              }),
            ),
            if (isManual) ...[
              const SizedBox(height: 8),
              TextFormField(
                controller: draft.customCategory,
                decoration: _input(hint: 'Nama kategori baru'),
                validator: (value) =>
                    isManual && (value == null || value.trim().isEmpty)
                    ? 'Nama kategori wajib diisi'
                    : null,
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _label('Tanggal', required: true),
                      const SizedBox(height: 4),
                      InkWell(
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: draft.date,
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (picked != null) {
                            setState(() => draft.date = picked);
                          }
                        },
                        child: InputDecorator(
                          decoration: _input(),
                          child: Text(_displayDate(draft.date)),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _label('Keterangan', required: true),
                      const SizedBox(height: 4),
                      TextFormField(
                        controller: draft.description,
                        decoration: _input(hint: 'Keterangan transaksi'),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? 'Keterangan wajib diisi'
                            : null,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (_fieldsFor(draft).isNotEmpty) ...[
              const SizedBox(height: 10),
              const Text(
                'Rincian Kategori',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF1D4ED8),
                ),
              ),
              const SizedBox(height: 6),
              ..._fieldsFor(draft).map(
                (field) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _dynamicField(draft, field),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    for (final draft in _drafts) {
      draft.dispose();
    }
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Catat Transaksi',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '${_drafts.length}/20 formulir transaksi',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.muted,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: const Color(0xFFBFDBFE)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.cloud_sync_outlined, size: 16, color: AppColors.primary),
                    SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        'Data tersimpan lokal lebih dahulu dan akan otomatis disinkronkan saat internet tersedia.',
                        style: TextStyle(fontSize: 11, color: AppColors.primary),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: ListView(
                  controller: _scrollController,
                  children: [
                    DropdownButtonFormField<int>(
                      initialValue: _projectId,
                      isExpanded: true,
                      decoration: _input().copyWith(
                        labelText: 'Proyek Tujuan *',
                      ),
                      items: widget.projects
                          .map(
                            (project) => DropdownMenuItem(
                              value: project.id,
                              child: Text(
                                '${project.code} — ${project.name}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) setState(() => _projectId = value);
                      },
                    ),
                    const SizedBox(height: 10),
                    ..._drafts.asMap().entries.map(
                      (entry) => _draftCard(entry.key, entry.value),
                    ),
                    OutlinedButton.icon(
                      onPressed: _drafts.length >= 20
                          ? null
                          : () => setState(() => _drafts.add(_newDraft())),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: Text(
                        _drafts.length >= 20
                            ? 'Maksimal 20 transaksi'
                            : 'Tambah formulir transaksi',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  key: const Key('finance_transaction_save_button'),
                  onPressed: _saving ? null : _submit,
                  icon: _saving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.save_rounded),
                  label: Text(
                    _saving
                        ? 'Menyimpan transaksi...'
                        : 'Simpan ${_drafts.length} Transaksi',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyRingPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 20
      ..color = const Color(0xFFE2E8F0);
    canvas.drawCircle(center, (size.width / 2) - 14, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
