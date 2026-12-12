import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/access_control.dart';
import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/app_formatters.dart';
import '../../../projects/data/models/project_model.dart';
import '../../../projects/data/repositories/projects_repository.dart';
import '../../../reports/presentation/pages/reports_export_page.dart';
import '../../data/repositories/finance_repository.dart';
import '../../domain/entities/finance_dashboard_entity.dart';
import '../../domain/entities/finance_transaction_entity.dart';
import '../../domain/use_cases/get_finance_categories_use_case.dart';
import '../../domain/use_cases/get_finance_dashboard_use_case.dart';
import '../../domain/use_cases/store_finance_transaction_use_case.dart';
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
  late final StoreFinanceTransactionUseCase _storeTransactionUseCase;
  late final VoidFinanceTransactionUseCase _voidTransactionUseCase;
  late final GetFinanceCategoriesUseCase _getCategoriesUseCase;

  FinanceDashboardEntity _data = const FinanceDashboardEntity();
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
  bool _loading = true;
  bool _loadingCategories = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _bloc = FinanceBloc(getDashboardUseCase: GetFinanceDashboardUseCase(_repo));
    _storeTransactionUseCase = StoreFinanceTransactionUseCase(_repo);
    _voidTransactionUseCase = VoidFinanceTransactionUseCase(_repo);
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
    setState(() => _loadingCategories = true);
    try {
      final cats = await _getCategoriesUseCase();
      if (mounted) setState(() => _categories = cats);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingCategories = false);
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _selectedSliceIndex = null;
    });
    final effectiveType = _tabIndex == 1
        ? 'income'
        : (_tabIndex == 2 ? 'expense' : _typeFilter);
    final state = await _bloc.load(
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
    if (!mounted) return;
    setState(() {
      final result = state.result;
      if (result?.finance != null) _data = result!.finance!;
      _error = result?.financeError;
      _loading = state.loading;
    });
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
        if (_dateFrom != null && picked.isBefore(_dateFrom!)) _dateFrom = picked;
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

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => _CreateTransactionSheet(
        projects: projects,
        categories: _categories,
        storeTransactionUseCase: _storeTransactionUseCase,
        initialType: _tabIndex == 1 ? 'income' : 'expense',
      ),
    );

    if (saved == true && mounted) {
      _load();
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
        final msg = await _repo.updateExtraData(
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
        final msg = await _voidTransactionUseCase(tx.id, reasonCtrl.text);
        _showSnack(msg);
        _load();
      } catch (e) {
        _showSnack(e.toString(), isError: true);
      }
    }
    reasonCtrl.dispose();
  }

  Future<void> _openCategoryForm({Map<String, dynamic>? existing}) async {
    final nameCtrl = TextEditingController(
      text: existing?['name']?.toString() ?? '',
    );
    String type = existing?['type']?.toString() == 'income'
        ? 'income'
        : 'expense';
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(
            existing == null ? 'Tambah Kategori Keuangan' : 'Ubah Kategori',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nama Kategori *',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Nama kategori wajib diisi'
                      : null,
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: type,
                  decoration: const InputDecoration(
                    labelText: 'Tipe *',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'income', child: Text('Pemasukan')),
                    DropdownMenuItem(
                      value: 'expense',
                      child: Text('Pengeluaran'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => type = v);
                  },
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
      ),
    );

    if (saved == true && mounted) {
      try {
        final msg = existing == null
            ? await _repo.createCategory(name: nameCtrl.text, type: type)
            : await _repo.updateCategory(
                (existing['id'] as num).toInt(),
                name: nameCtrl.text,
                type: type,
              );
        _showSnack(msg);
        await _loadCategories();
      } catch (e) {
        _showSnack(e.toString(), isError: true);
      }
    }
    nameCtrl.dispose();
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
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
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
                        border: Border.all(color: const Color(0xFFFDE68A)),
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
                child: const Icon(
                  Icons.copy_rounded,
                  color: Color(0xFF047857),
                ),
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
      return tx.type == targetType &&
          txCat == stat.category &&
          !tx.isVoided;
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

  Widget _buildHistoryTopBar(bool canManageCategories) {
    return Row(
      children: [
        const Expanded(
          child: Text(
            'Riwayat Transaksi',
            style: TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
        ),
        if (canManageCategories)
          OutlinedButton.icon(
            onPressed: () {
              showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.white,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
                ),
                builder: (_) => Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  child: SingleChildScrollView(
                    child: _buildCategoriesTab(canManageCategories),
                  ),
                ),
              );
            },
            icon: const Icon(Icons.category_outlined, size: 16),
            label: const Text('Kelola Kategori'),
            style: OutlinedButton.styleFrom(
              visualDensity: VisualDensity.compact,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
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
      children: _data.transactions.map((tx) {
        final isExpense = tx.type == 'expense';
        final amountColor = isExpense
            ? const Color(0xFFDC2626)
            : const Color(0xFF047857);

        return Card(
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
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildCategoriesTab(bool canManage) {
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
                'Kategori Keuangan',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              if (canManage)
                ElevatedButton.icon(
                  key: const Key('finance_add_category_button'),
                  onPressed: () => _openCategoryForm(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1D4ED8),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  ),
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text(
                    'Tambah',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (_loadingCategories)
            const Center(child: CircularProgressIndicator())
          else if (_categories.isEmpty)
            const Text(
              'Belum ada kategori keuangan.',
              style: TextStyle(fontSize: 12.5, color: AppColors.muted),
            )
          else
            ..._categories.map((cat) {
              final id = (cat['id'] as num?)?.toInt() ?? 0;
              final name = cat['name']?.toString() ?? '-';
              final type = cat['type']?.toString() ?? 'expense';
              final isActive = cat['is_active'] != false;
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              _typeBadge(type),
                              const SizedBox(width: 6),
                              Text(
                                isActive ? 'Aktif' : 'Nonaktif',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: isActive
                                      ? const Color(0xFF047857)
                                      : AppColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (canManage) ...[
                      IconButton(
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        onPressed: () => _openCategoryForm(existing: cat),
                      ),
                      Switch(
                        value: isActive,
                        onChanged: (_) async {
                          try {
                            final msg = await _repo.toggleCategory(id);
                            _showSnack(msg);
                            await _loadCategories();
                          } catch (e) {
                            _showSnack(e.toString(), isError: true);
                          }
                        },
                      ),
                    ],
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}





class _CreateTransactionSheet extends StatefulWidget {
  final List<ProjectModel> projects;
  final List<Map<String, dynamic>> categories;
  final StoreFinanceTransactionUseCase storeTransactionUseCase;
  final String initialType;

  const _CreateTransactionSheet({
    required this.projects,
    required this.categories,
    required this.storeTransactionUseCase,
    this.initialType = 'expense',
  });

  @override
  State<_CreateTransactionSheet> createState() =>
      _CreateTransactionSheetState();
}

class _CreateTransactionSheetState extends State<_CreateTransactionSheet> {
  final _formKey = GlobalKey<FormState>();
  final _amountCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _customCatCtrl = TextEditingController();

  late int _projectId;
  String _type = 'expense';
  String _selectedCatKey = '__manual__';
  DateTime _date = DateTime.now();
  bool _saving = false;

  final List<(TextEditingController k, TextEditingController v)> _customRows =
      [];

  @override
  void initState() {
    super.initState();
    _projectId = widget.projects.first.id;
    _type = widget.initialType;
    _syncDefaultCategoryForType();
  }

  void _syncDefaultCategoryForType() {
    final filtered = _categoriesForType();
    if (filtered.isNotEmpty) {
      _selectedCatKey = '${filtered.first['id']}';
    } else {
      _selectedCatKey = '__manual__';
    }
  }

  List<Map<String, dynamic>> _categoriesForType() {
    return widget.categories
        .where((c) => c['type']?.toString() == _type && c['is_active'] != false)
        .toList();
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _descCtrl.dispose();
    _customCatCtrl.dispose();
    for (final (k, v) in _customRows) {
      k.dispose();
      v.dispose();
    }
    super.dispose();
  }

  Widget _requiredLabel(String text) {
    return Text.rich(
      TextSpan(
        text: '$text ',
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: AppColors.ink,
        ),
        children: const [
          TextSpan(
            text: '*',
            style: TextStyle(
              color: Color(0xFFDC2626),
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  String _formatDots(int val) {
    final s = val.toString();
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
      buf.write(s[i]);
    }
    return buf.toString();
  }

  String _toDisplayDate(DateTime d) {
    final day = d.day.toString().padLeft(2, '0');
    final m = d.month.toString().padLeft(2, '0');
    final y = d.year.toString().padLeft(4, '0');
    return '$day/$m/$y';
  }

  String _toApiDate(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  String _terbilang(int n) {
    if (n <= 0) return 'Nol rupiah';
    const satuan = [
      '',
      'satu',
      'dua',
      'tiga',
      'empat',
      'lima',
      'enam',
      'tujuh',
      'delapan',
      'sembilan',
      'sepuluh',
      'sebelas',
    ];
    String conv(int x) {
      if (x < 12) return satuan[x];
      if (x < 20) return '${satuan[x - 10]} belas';
      if (x < 100) {
        return '${satuan[x ~/ 10]} puluh${x % 10 > 0 ? ' ${conv(x % 10)}' : ''}';
      }
      if (x < 200) {
        return 'seratus${x - 100 > 0 ? ' ${conv(x - 100)}' : ''}';
      }
      if (x < 1000) {
        return '${satuan[x ~/ 100]} ratus${x % 100 > 0 ? ' ${conv(x % 100)}' : ''}';
      }
      if (x < 2000) {
        return 'seribu${x - 1000 > 0 ? ' ${conv(x - 1000)}' : ''}';
      }
      if (x < 1000000) {
        return '${conv(x ~/ 1000)} ribu${x % 1000 > 0 ? ' ${conv(x % 1000)}' : ''}';
      }
      if (x < 1000000000) {
        return '${conv(x ~/ 1000000)} juta${x % 1000000 > 0 ? ' ${conv(x % 1000000)}' : ''}';
      }
      return '${conv(x ~/ 1000000000)} miliar${x % 1000000000 > 0 ? ' ${conv(x % 1000000000)}' : ''}';
    }

    final words = conv(n).trim();
    return '${words[0].toUpperCase()}${words.substring(1)} rupiah';
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Periksa kembali data yang wajib diisi.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    final cleanDigits = _amountCtrl.text.replaceAll(RegExp(r'[^0-9]'), '');
    final amount = double.tryParse(cleanDigits) ?? 0;
    if (amount <= 0) return;

    final isManualCat = _selectedCatKey == '__manual__';
    final int? categoryId = isManualCat ? null : int.tryParse(_selectedCatKey);
    final String? customName = isManualCat ? _customCatCtrl.text.trim() : null;

    final extraData = <String, dynamic>{};
    for (final (k, v) in _customRows) {
      final ks = k.text.trim();
      final vs = v.text.trim();
      if (ks.isNotEmpty && vs.isNotEmpty) extraData[ks] = vs;
    }

    setState(() => _saving = true);
    try {
      await widget.storeTransactionUseCase(
        projectId: _projectId,
        financeCategoryId: categoryId,
        customCategoryName: customName,
        type: _type,
        amount: amount,
        date: _toApiDate(_date),
        description: _descCtrl.text.trim().isEmpty
            ? (customName ?? 'Transaksi Proyek')
            : _descCtrl.text.trim(),
        extraData: extraData,
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } on FinanceOfflineQueuedException catch (e) {
      if (!mounted) return;
      Navigator.pop(context, true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.wifi_off_rounded, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Expanded(child: Text(e.message)),
            ],
          ),
          backgroundColor: const Color(0xFFD97706),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cats = _categoriesForType();
    final safeCat =
        (cats.any((c) => '${c['id']}' == _selectedCatKey) ||
            _selectedCatKey == '__manual__')
        ? _selectedCatKey
        : '__manual__';
    final parsedDigits = int.tryParse(
      _amountCtrl.text.replaceAll(RegExp(r'[^0-9]'), ''),
    ) ??
        0;

    InputDecoration softInput({String? hint, String? prefixText}) =>
        InputDecoration(
          hintText: hint,
          prefixText: prefixText,
          filled: true,
          fillColor: const Color(0xFFF8FAFC),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 12,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(13),
            borderSide: const BorderSide(color: AppColors.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(13),
            borderSide: const BorderSide(color: AppColors.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(13),
            borderSide: const BorderSide(color: Color(0xFF1E40AF), width: 1.4),
          ),
        );

    final isIncome = _type == 'income';

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 12,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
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
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Catat Transaksi',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(
                      Icons.close_rounded,
                      size: 20,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Row(
                  children: [
                    for (final item in const [
                      ('income', 'Pemasukan', Color(0xFF047857)),
                      ('expense', 'Pengeluaran', Color(0xFFDC2626)),
                    ])
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() {
                            _type = item.$1;
                            _syncDefaultCategoryForType();
                          }),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            decoration: BoxDecoration(
                              color: _type == item.$1
                                  ? Colors.white
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                              boxShadow: _type == item.$1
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
                              item.$2,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: _type == item.$1
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                color: _type == item.$1
                                    ? item.$3
                                    : AppColors.muted,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              _requiredLabel('Nominal (Rp)'),
              const SizedBox(height: 6),
              TextFormField(
                controller: _amountCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
                onChanged: (val) {
                  final d = int.tryParse(val.replaceAll('.', '')) ?? 0;
                  final formatted = d > 0 ? _formatDots(d) : '';
                  if (formatted != val) {
                    _amountCtrl.value = TextEditingValue(
                      text: formatted,
                      selection: TextSelection.collapsed(
                        offset: formatted.length,
                      ),
                    );
                  }
                  setState(() {});
                },
                decoration: softInput(hint: '0', prefixText: 'Rp '),
                validator: (v) {
                  final n =
                      int.tryParse((v ?? '').replaceAll(RegExp(r'[^0-9]'), '')) ??
                      0;
                  return n <= 0 ? 'Nominal wajib lebih dari 0' : null;
                },
              ),
              if (parsedDigits > 0) ...[
                const SizedBox(height: 4),
                Text(
                  _terbilang(parsedDigits),
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.muted,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: const [
                  (500000, '500rb'),
                  (1000000, '1jt'),
                  (5000000, '5jt'),
                  (10000000, '10jt'),
                ].map((q) {
                  return InkWell(
                    onTap: () {
                      final formatted = _formatDots(q.$1);
                      setState(() => _amountCtrl.text = formatted);
                    },
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Text(
                        q.$2,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              _requiredLabel('Proyek Tujuan'),
              const SizedBox(height: 6),
              DropdownButtonFormField<int>(
                initialValue: _projectId,
                isExpanded: true,
                decoration: softInput(),
                items: widget.projects
                    .map(
                      (p) => DropdownMenuItem<int>(
                        value: p.id,
                        child: Text(
                          '${p.code} — ${p.name}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13.5),
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _projectId = v);
                },
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 5,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _requiredLabel('Tanggal'),
                        const SizedBox(height: 6),
                        InkWell(
                          borderRadius: BorderRadius.circular(13),
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: _date,
                              firstDate: DateTime(2020),
                              lastDate: DateTime(2035),
                            );
                            if (picked != null && mounted) {
                              setState(() => _date = picked);
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 13,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.calendar_today_rounded,
                                  size: 15,
                                  color: AppColors.muted,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    _toDisplayDate(_date),
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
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
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 6,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _requiredLabel('Kategori'),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<String>(
                          key: Key('finance_create_cat_$_type'),
                          initialValue: safeCat,
                          isExpanded: true,
                          decoration: softInput(),
                          items: [
                            ...cats.map(
                              (c) => DropdownMenuItem<String>(
                                value: '${c['id']}',
                                child: Text(
                                  c['name']?.toString() ?? '-',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 13.5),
                                ),
                              ),
                            ),
                            const DropdownMenuItem<String>(
                              value: '__manual__',
                              child: Text(
                                'Lainnya (Ketik)',
                                style: TextStyle(fontSize: 13.5),
                              ),
                            ),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _selectedCatKey = v);
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (safeCat == '__manual__') ...[
                const SizedBox(height: 10),
                TextFormField(
                  controller: _customCatCtrl,
                  decoration: softInput(hint: 'Tulis nama kategori baru...'),
                  validator: (v) => (safeCat == '__manual__' &&
                          (v == null || v.trim().isEmpty))
                      ? 'Nama kategori wajib diisi'
                      : null,
                ),
              ],
              const SizedBox(height: 12),
              const Text(
                'Keterangan Singkat',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: _descCtrl,
                decoration: softInput(
                  hint: 'Contoh: Pembelian semen 20 sak',
                ),
              ),
              const SizedBox(height: 6),
              Theme(
                data: Theme.of(context).copyWith(
                  dividerColor: Colors.transparent,
                ),
                child: ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  childrenPadding: const EdgeInsets.only(bottom: 8),
                  title: const Text(
                    '+ Rincian Tambahan (Opsional)',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.muted,
                    ),
                  ),
                  children: [
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () => setState(() {
                          _customRows.add((
                            TextEditingController(),
                            TextEditingController(),
                          ));
                        }),
                        icon: const Icon(Icons.add_circle_outline, size: 16),
                        label: const Text(
                          'Tambah Kolom',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    ...List.generate(_customRows.length, (i) {
                      final (kCtrl, vCtrl) = _customRows[i];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 2,
                              child: TextFormField(
                                controller: kCtrl,
                                decoration: softInput(hint: 'Label'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              flex: 3,
                              child: TextFormField(
                                controller: vCtrl,
                                decoration: softInput(hint: 'Isi / Nilai'),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.delete_outline,
                                color: Color(0xFFDC2626),
                                size: 20,
                              ),
                              onPressed: () {
                                setState(() {
                                  final r = _customRows.removeAt(i);
                                  r.$1.dispose();
                                  r.$2.dispose();
                                });
                              },
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  key: const Key('finance_create_submit_button'),
                  onPressed: _saving ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isIncome
                        ? const Color(0xFF047857)
                        : const Color(0xFF1E40AF),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                  child: Text(
                    _saving
                        ? 'Menyimpan...'
                        : (isIncome
                              ? 'Simpan Pemasukan'
                              : 'Simpan Pengeluaran'),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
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
