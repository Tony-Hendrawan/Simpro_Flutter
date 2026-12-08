import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/access_control.dart';
import '../../../../core/di/app_services.dart';
import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/app_formatters.dart';
import '../../../projects/data/models/project_model.dart';
import '../../../projects/data/repositories/projects_repository.dart';
import '../../../invoices/presentation/pages/invoices_page.dart';
import '../../data/repositories/finance_repository.dart';
import '../../domain/entities/finance_dashboard_entity.dart';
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

class _FinancePageState extends State<FinancePage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;
  final _repo = FinanceRepository();
  final _projectsRepo = ProjectsRepository();
  final _searchCtrl = TextEditingController();
  late final FinanceBloc _bloc;
  late final StoreFinanceTransactionUseCase _storeTransactionUseCase;
  late final VoidFinanceTransactionUseCase _voidTransactionUseCase;
  late final GetFinanceCategoriesUseCase _getCategoriesUseCase;

  FinanceDashboardEntity _data = const FinanceDashboardEntity();
  List<Map<String, dynamic>> _invoices = const [];
  String _typeFilter = '';
  bool _loading = true;
  String? _error;
  String? _invoicesError;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
    _bloc = FinanceBloc(getDashboardUseCase: GetFinanceDashboardUseCase(_repo));
    _storeTransactionUseCase = StoreFinanceTransactionUseCase(_repo);
    _voidTransactionUseCase = VoidFinanceTransactionUseCase(_repo);
    _getCategoriesUseCase = GetFinanceCategoriesUseCase(_repo);
    _load();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _searchCtrl.dispose();
    unawaited(_bloc.close());
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _invoicesError = null;
    });
    final state = await _bloc.load(type: _typeFilter, search: _searchCtrl.text);
    if (!mounted) return;
    setState(() {
      final result = state.result;
      if (result?.finance != null) _data = result!.finance!;
      _error = result?.financeError;
      if (result?.invoices != null) _invoices = result!.invoices!;
      _invoicesError = result?.invoicesError;
      _loading = state.loading;
    });
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppColors.danger : AppColors.success,
      ),
    );
  }

  Future<void> _openCreateTransaction() async {
    List<ProjectModel> projects = const [];
    List<Map<String, dynamic>> categories = const [];
    String? categoriesError;

    try {
      projects = (await _projectsRepo.fetchProjects()).projects;
    } catch (e) {
      _showSnack('Gagal memuat daftar proyek: $e', isError: true);
      return;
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
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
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

  Future<void> _downloadInvoicePdf(Map<String, dynamic> inv) async {
    final id = (inv['id'] as num?)?.toInt();
    if (id == null || !AppServices.isInitialized) return;
    try {
      final filename = sanitizeDownloadFilename(
        '${inv['document_number'] ?? 'invoice_$id'}',
        defaultBase: 'invoice_$id',
        fallbackExtension: 'pdf',
      );
      final savedLocation = await AppServices.instance.media.downloadToFile(
        '/invoices/$id/pdf',
        filename: filename,
      );
      if (!mounted) return;
      _showSnack('PDF tersimpan: $savedLocation');
    } catch (e) {
      if (!mounted) return;
      _showSnack(e.toString(), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canCreate = AccessControl.canPermission(AppPermissions.financeCreate);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Keuangan & Invoice',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: AppColors.ink,
          ),
        ),
        actions: [
          if (canCreate)
            IconButton(
              icon: const Icon(Icons.add_rounded, color: AppColors.primary),
              tooltip: 'Catat Transaksi',
              onPressed: _openCreateTransaction,
            ),
        ],
        bottom: TabBar(
          controller: _tabCtrl,
          labelColor: AppColors.primary,
          unselectedLabelColor: AppColors.muted,
          indicatorColor: AppColors.primary,
          labelStyle: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
          tabs: const [
            Tab(text: 'Ringkasan & Mutasi'),
            Tab(text: 'Invoice & Dokumen'),
          ],
        ),
      ),
      body: Column(
        children: [
          const OfflineSyncBanner(),
          Expanded(
            child: TabBarView(
              controller: _tabCtrl,
              children: [_buildLedgerTab(canCreate), _buildInvoicesTab()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLedgerTab(bool canCreate) {
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 1.75,
            children: [
              _summaryBox(
                'Total RAB',
                AppFormatters.rupiahCompact(_data.totalBudget),
                AppColors.ink,
              ),
              _summaryBox(
                'Realisasi',
                AppFormatters.rupiahCompact(_data.totalSpent),
                AppColors.warning,
              ),
              _summaryBox(
                'Pemasukan',
                AppFormatters.rupiahCompact(_data.totalIncome),
                AppColors.success,
              ),
              _summaryBox(
                'Pengeluaran',
                AppFormatters.rupiahCompact(_data.totalExpense),
                AppColors.danger,
              ),
            ],
          ),
          if (_data.fromCache)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Menampilkan ringkasan tersimpan (offline)',
                style: TextStyle(fontSize: 11, color: AppColors.warning),
              ),
            ),
          const SizedBox(height: 12),
          TextField(
            controller: _searchCtrl,
            textInputAction: TextInputAction.search,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _load(),
            decoration: _deco('Cari transaksi atau proyek...').copyWith(
              prefixIcon: const Icon(Icons.search_rounded, size: 18),
              suffixIcon: _searchCtrl.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() {});
                        _load();
                      },
                    ),
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children:
                  [
                    ('', 'Semua'),
                    ('income', 'Pemasukan'),
                    ('expense', 'Pengeluaran'),
                  ].map((f) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(
                          f.$2,
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        selected: _typeFilter == f.$1,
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
          if (_loading && _data.transactions.isEmpty)
            const AppLoadingSkeleton(itemCount: 4)
          else if (_error != null && _data.transactions.isEmpty)
            AppErrorCard(message: _error!, onRetry: _load)
          else if (_data.transactions.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Belum ada riwayat transaksi kas.',
                  style: TextStyle(color: AppColors.muted),
                ),
              ),
            )
          else
            ..._data.transactions.map((t) {
              final isIncome = t.type == 'income';
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            t.category,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${isIncome ? '+' : '-'}${AppFormatters.rupiah(t.amount)}',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: isIncome
                                ? AppColors.success
                                : AppColors.danger,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      t.description,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            '${t.projectName} · ${t.date}',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.subtle,
                            ),
                          ),
                        ),
                        if (canCreate && t.source != 'system')
                          InkWell(
                            borderRadius: BorderRadius.circular(6),
                            onTap: () => _voidTx(t.id),
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 3,
                              ),
                              child: Text(
                                'Void',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.danger,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildInvoicesTab() {
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFBFDBFE)),
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () =>
                    Navigator.pushNamed(context, InvoicesPage.routeName),
                child: const Padding(
                  padding: EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Icon(
                        Icons.receipt_long_rounded,
                        color: AppColors.primary,
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Buka Halaman Invoice Lengkap',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink,
                              ),
                            ),
                            Text(
                              'Buat invoice baru, tandai lunas, cabut, atau arsipkan PDF',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.primary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (_invoicesError != null && _invoices.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.dangerSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'Gagal menyegarkan invoice: $_invoicesError',
                style: const TextStyle(fontSize: 11.5, color: AppColors.danger),
              ),
            ),
          if (_loading && _invoices.isEmpty)
            const AppLoadingSkeleton(itemCount: 3)
          else if (_invoicesError != null && _invoices.isEmpty)
            AppErrorCard(message: _invoicesError!, onRetry: _load)
          else if (_invoices.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Belum ada invoice atau dokumen perusahaan.',
                  style: TextStyle(color: AppColors.muted),
                ),
              ),
            )
          else
            ..._invoices.map((inv) {
              final docType = '${inv['document_type'] ?? 'invoice'}';
              final isBilling = docType == 'invoice' || docType == 'receipt';
              final isRevoked = inv['is_revoked'] == true;
              final status = '${inv['status'] ?? 'unpaid'}';
              final isPaid = status == 'paid';
              final badgeBg = isRevoked
                  ? AppColors.dangerSoft
                  : (!isBilling
                        ? AppColors.primarySoft
                        : (isPaid
                              ? AppColors.successSoft
                              : AppColors.warningSoft));
              final badgeFg = isRevoked
                  ? AppColors.danger
                  : (!isBilling
                        ? AppColors.primary
                        : (isPaid ? AppColors.success : AppColors.warning));
              final badgeText = isRevoked
                  ? 'DICABUT'
                  : (!isBilling
                        ? '${inv['status_label'] ?? inv['type_label'] ?? 'TERBIT'}'
                              .toUpperCase()
                        : (isPaid ? 'LUNAS' : 'BELUM LUNAS'));
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${inv['document_number'] ?? '-'}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: badgeBg,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              badgeText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: badgeFg,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isBilling
                          ? '${inv['recipient_name'] ?? '-'} · ${AppFormatters.rupiah((inv['total_amount'] as num?)?.toDouble())}'
                          : '${inv['recipient_name'] ?? '-'}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: OutlinedButton.icon(
                        onPressed: () => _downloadInvoicePdf(inv),
                        icon: const Icon(
                          Icons.picture_as_pdf_outlined,
                          size: 16,
                        ),
                        label: const Text(
                          'Unduh PDF',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _summaryBox(String title, String val, Color accent) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 11, color: AppColors.muted),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              val,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: accent,
              ),
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _deco(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(fontSize: 12.5),
      filled: true,
      fillColor: AppColors.background,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.border),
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
    );
    if (picked == null || !mounted) return;
    setState(() {
      _dateCtrl.text = toIsoDateOnly(picked.toIso8601String());
    });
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
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final filteredCats = _categoriesFor(_type);
    final validProjectIds = widget.projects.map((p) => p.id).toList();
    final selectedProject =
        safeDropdownValue<int>(_projectId, validProjectIds) ??
        widget.projects.first.id;
    final validCategoryIds = [
      ...filteredCats.map((c) => (c['id'] as num?)?.toInt()).whereType<int>(),
      null,
    ];
    final selectedCategory = safeDropdownValue<int?>(
      _categoryId,
      validCategoryIds,
    );

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Catat Transaksi Keuangan',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              if (widget.categoriesError != null) ...[
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.warningSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'Kategori server gagal dimuat (${widget.categoriesError}). Anda tetap dapat memakai kategori kustom.',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.warning,
                    ),
                  ),
                ),
              ],
              DropdownButtonFormField<int>(
                initialValue: selectedProject,
                isExpanded: true,
                decoration: widget.decorationBuilder('Proyek'),
                items: widget.projects
                    .map(
                      (p) => DropdownMenuItem<int>(
                        value: p.id,
                        child: Text(
                          '${p.code} — ${p.name}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _projectId = v);
                },
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _type,
                isExpanded: true,
                decoration: widget.decorationBuilder('Jenis Kas'),
                items: const [
                  DropdownMenuItem(
                    value: 'expense',
                    child: Text('Pengeluaran'),
                  ),
                  DropdownMenuItem(value: 'income', child: Text('Pemasukan')),
                ],
                onChanged: (v) {
                  if (v == null) return;
                  final nextCats = _categoriesFor(v);
                  setState(() {
                    _type = v;
                    _categoryId = nextCats.isNotEmpty
                        ? (nextCats.first['id'] as num?)?.toInt()
                        : null;
                  });
                },
              ),
              const SizedBox(height: 10),
              if (filteredCats.isNotEmpty) ...[
                DropdownButtonFormField<int?>(
                  key: ValueKey('cat_$_type'),
                  initialValue: selectedCategory,
                  isExpanded: true,
                  decoration: widget.decorationBuilder('Kategori Keuangan'),
                  items: [
                    ...filteredCats.map(
                      (c) => DropdownMenuItem<int?>(
                        value: (c['id'] as num?)?.toInt(),
                        child: Text(
                          '${c['name'] ?? '-'}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text('+ Kategori Kustom'),
                    ),
                  ],
                  onChanged: (v) => setState(() => _categoryId = v),
                ),
                const SizedBox(height: 10),
              ],
              if (selectedCategory == null) ...[
                TextFormField(
                  controller: _customCatCtrl,
                  decoration: widget.decorationBuilder('Nama Kategori Kustom'),
                  validator: (v) {
                    if (selectedCategory == null && (v ?? '').trim().isEmpty) {
                      return 'Nama kategori kustom wajib diisi';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 10),
              ],
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _amountCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: widget.decorationBuilder('Nominal (Rp)'),
                      validator: (v) {
                        if (parseFlexibleAmount(v ?? '') <= 0) {
                          return 'Nominal harus > 0';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextFormField(
                      controller: _dateCtrl,
                      decoration: widget
                          .decorationBuilder('Tanggal (YYYY-MM-DD)')
                          .copyWith(
                            suffixIcon: IconButton(
                              icon: const Icon(
                                Icons.calendar_today_outlined,
                                size: 18,
                              ),
                              onPressed: _pickDate,
                            ),
                          ),
                      validator: (v) {
                        final iso = toIsoDateOnly(v);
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
                decoration: widget.decorationBuilder('Uraian / Keterangan'),
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Uraian wajib diisi' : null,
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _saving ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                  ),
                  child: Text(_saving ? 'Menyimpan...' : 'Simpan Transaksi'),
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
      title: const Text('Batalkan (Void) Transaksi?'),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _reasonCtrl,
          decoration: const InputDecoration(hintText: 'Alasan pembatalan...'),
          validator: (v) => (v ?? '').trim().length < 3
              ? 'Alasan pembatalan minimal 3 karakter'
              : null,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Tutup'),
        ),
        ElevatedButton(
          onPressed: () {
            if (_formKey.currentState?.validate() ?? false) {
              Navigator.pop(context, _reasonCtrl.text.trim());
            }
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.danger,
            foregroundColor: Colors.white,
          ),
          child: const Text('Void Transaksi'),
        ),
      ],
    );
  }
}
