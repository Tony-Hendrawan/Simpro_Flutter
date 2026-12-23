import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/sync/outbox_service.dart';
import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/app_formatters.dart';
import '../../data/repositories/material_requests_repository.dart';

int? _safeInt(dynamic value) {
  if (value is num) return value.toInt();
  return int.tryParse('${value ?? ''}');
}

class _RequestDraftItem {
  static const String customUnitSentinel = '__custom__';

  String mode = 'material'; // 'material' | 'equipment'
  String procurementType = 'beli'; // 'beli' | 'sewa' | 'warehouse'
  int? matchedMaterialId;
  int? equipmentId;
  String destinationType = 'warehouse'; // 'warehouse' | 'project' | 'equipment'
  String selectedUnit = 'Unit';
  final TextEditingController nameCtrl = TextEditingController();
  final TextEditingController customUnitCtrl = TextEditingController();
  final FocusNode customUnitFocusNode = FocusNode();
  final TextEditingController qtyCtrl = TextEditingController(text: '1');
  final TextEditingController priceCtrl = TextEditingController();
  final TextEditingController notesCtrl = TextEditingController();

  _RequestDraftItem({this.equipmentId, this.selectedUnit = 'Unit'});

  String effectiveUnit() {
    if (selectedUnit == customUnitSentinel) {
      return customUnitCtrl.text.trim();
    }
    return selectedUnit.trim();
  }

  void dispose() {
    nameCtrl.dispose();
    customUnitCtrl.dispose();
    customUnitFocusNode.dispose();
    qtyCtrl.dispose();
    priceCtrl.dispose();
    notesCtrl.dispose();
  }

  double get subtotal {
    final q = num.tryParse(qtyCtrl.text.trim()) ?? 0;
    final p = parseFlexibleAmount(priceCtrl.text);
    return (q < 0 ? 0 : q) * (p < 0 ? 0 : p);
  }
}

class _RequiredLabel extends StatelessWidget {
  final String text;

  const _RequiredLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: AppColors.ink,
        ),
        children: const [
          TextSpan(
            text: ' *',
            style: TextStyle(color: AppColors.danger),
          ),
        ],
      ),
    );
  }
}

class MaterialRequestCreateSheet extends StatefulWidget {
  final MaterialRequestsRepository repo;
  final CatalogOptionsData options;
  final InputDecoration Function(String, {Widget? labelWidget}) decoBuilder;
  final Future<void> Function()? onSubmittedReload;

  const MaterialRequestCreateSheet({
    super.key,
    required this.repo,
    required this.options,
    required this.decoBuilder,
    this.onSubmittedReload,
  });

  @override
  State<MaterialRequestCreateSheet> createState() =>
      _MaterialRequestCreateSheetState();
}

class _MaterialRequestCreateSheetState
    extends State<MaterialRequestCreateSheet> {
  final _formKey = GlobalKey<FormState>();
  late CatalogOptionsData _options;
  late int _projectId;
  final List<_RequestDraftItem> _items = [];
  int _expandedIndex = 0;
  bool _saving = false;
  bool _refreshingOptions = false;
  String? _errorText;
  String? _successInline;

  static const List<String> _defaultUnits = [
    'Sak',
    'Kg',
    'Batang',
    'Pcs',
    'Roll',
    'Unit',
    'Meter',
    'Dus',
    'M3',
  ];

  @override
  void initState() {
    super.initState();
    _options = widget.options;
    _projectId = _options.projects.isNotEmpty
        ? (_safeInt(_options.projects.first['id']) ?? 0)
        : 0;
    _items.add(_newDraftItem());
  }

  _RequestDraftItem _newDraftItem() {
    final defaultEqId = _options.availableEquipments.isNotEmpty
        ? _safeInt(_options.availableEquipments.first['id'])
        : null;
    final units = _unitOptions;
    final defaultUnit = units.contains('Unit')
        ? 'Unit'
        : (units.isNotEmpty ? units.first : 'Unit');
    return _RequestDraftItem(
      equipmentId: defaultEqId,
      selectedUnit: defaultUnit,
    );
  }

  Future<void> _refreshOptions() async {
    if (_refreshingOptions) return;
    setState(() => _refreshingOptions = true);
    try {
      final fresh = await widget.repo.fetchCatalogOptions();
      if (!mounted) return;
      setState(() {
        _options = fresh;
        final eqIds = fresh.availableEquipments
            .map((e) => _safeInt(e['id']))
            .whereType<int>()
            .toList();
        for (final item in _items) {
          if (item.equipmentId == null || !eqIds.contains(item.equipmentId)) {
            item.equipmentId = eqIds.firstOrNull;
          }
        }
      });
    } catch (_) {
      // Abaikan diam-diam jika offline; opsi sebelumnya tetap dipertahankan.
    } finally {
      if (mounted) setState(() => _refreshingOptions = false);
    }
  }

  @override
  void dispose() {
    for (final item in _items) {
      item.dispose();
    }
    super.dispose();
  }

  List<String> get _unitOptions {
    final seen = <String>{};
    final out = <String>[];
    for (final u in [..._defaultUnits, ..._options.knownUnits]) {
      final clean = u.trim();
      if (clean.isEmpty) continue;
      if (seen.add(clean.toLowerCase())) out.add(clean);
    }
    return out;
  }

  double get _grandTotal {
    var sum = 0.0;
    for (final item in _items) {
      if (item.mode == 'equipment') {
        // Pinjam Alat internal tidak menambah estimasi biaya pengajuan.
        continue;
      } else {
        sum += item.subtotal;
      }
    }
    return sum;
  }

  void _addRow() {
    setState(() {
      _items.add(_newDraftItem());
      _expandedIndex = _items.length - 1;
      _errorText = null;
      _successInline = null;
    });
  }

  void _removeRow(int index) {
    if (_items.length <= 1) return;
    setState(() {
      final removed = _items.removeAt(index);
      removed.dispose();
      if (_expandedIndex >= _items.length) {
        _expandedIndex = _items.length - 1;
      } else if (_expandedIndex > index) {
        _expandedIndex--;
      }
    });
  }

  Future<void> _submit({required bool keepOpen}) async {
    setState(() {
      _errorText = null;
      _successInline = null;
    });

    final itemsPayload = <Map<String, dynamic>>[];
    final summaryNames = <String>[];

    for (var i = 0; i < _items.length; i++) {
      final item = _items[i];
      final qty = num.tryParse(item.qtyCtrl.text.trim()) ?? 0;
      if (qty < 1) {
        setState(() {
          _expandedIndex = i;
          _errorText = 'Jumlah pada Item #${i + 1} minimal 1.';
        });
        return;
      }

      if (item.mode == 'equipment') {
        if (item.equipmentId == null) {
          setState(() {
            _expandedIndex = i;
            _errorText = 'Pilih alat berat yang tersedia pada Item #${i + 1}.';
          });
          return;
        }
        final eq = _options.availableEquipments
            .where((e) => _safeInt(e['id']) == item.equipmentId)
            .firstOrNull;
        itemsPayload.add({
          'material_source': 'equipment',
          'equipment_id': item.equipmentId,
          'procurement_type': 'beli',
          'quantity': qty,
          'price_per_unit': 0,
          'destination_type': 'equipment',
          if (item.notesCtrl.text.trim().isNotEmpty)
            'notes': item.notesCtrl.text.trim(),
        });
        summaryNames.add(eq?['name']?.toString() ?? 'Alat Berat');
      } else {
        final name = item.nameCtrl.text.trim();
        final unit = item.effectiveUnit();
        if (name.isEmpty) {
          setState(() {
            _expandedIndex = i;
            _errorText =
                'Nama Material / Jasa pada Item #${i + 1} wajib diisi.';
          });
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _formKey.currentState?.validate();
          });
          return;
        }
        if (unit.isEmpty) {
          setState(() {
            _expandedIndex = i;
            _errorText = 'Satuan pada Item #${i + 1} wajib dipilih atau diisi.';
          });
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _formKey.currentState?.validate();
          });
          return;
        }
        if (item.procurementType == 'warehouse') {
          if (item.matchedMaterialId == null) {
            setState(() {
              _expandedIndex = i;
              _errorText = 'Pilih barang dari stok gudang pada Item #${i + 1}.';
            });
            return;
          }
        }
        final useWarehouse =
            item.procurementType == 'warehouse' &&
            item.matchedMaterialId != null;
        final price = item.procurementType == 'warehouse'
            ? 0.0
            : parseFlexibleAmount(item.priceCtrl.text);
        itemsPayload.add({
          'material_source': useWarehouse ? 'warehouse' : 'custom',
          if (useWarehouse) 'material_id': item.matchedMaterialId,
          'material_name': name,
          'unit': unit,
          'procurement_type': item.procurementType == 'sewa' ? 'sewa' : 'beli',
          'quantity': qty,
          'price_per_unit': price,
          'destination_type': item.procurementType == 'warehouse'
              ? 'project'
              : item.destinationType,
          if (item.notesCtrl.text.trim().isNotEmpty)
            'notes': item.notesCtrl.text.trim(),
        });
        summaryNames.add(name);
      }
    }

    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Periksa kembali data yang wajib diisi.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    if (_projectId <= 0) {
      setState(() => _errorText = 'Pilih proyek tujuan terlebih dahulu.');
      return;
    }

    setState(() => _saving = true);
    final proj = _options.projects
        .where((p) => _safeInt(p['id']) == _projectId)
        .firstOrNull;
    final labelSummary = summaryNames.length == 1
        ? summaryNames.first
        : '${summaryNames.first} (+${summaryNames.length - 1} item)';

    final outcome = await widget.repo.createRequest(
      label: 'Pengajuan Material $labelSummary — ${proj?['name'] ?? ''}',
      payload: {'project_id': _projectId, 'items': itemsPayload},
    );
    if (!mounted) return;

    if (outcome.status == EnqueueStatus.rejectedByServer) {
      setState(() {
        _saving = false;
        _errorText = outcome.message;
      });
      return;
    }

    if (keepOpen) {
      for (final old in _items) {
        old.dispose();
      }
      setState(() {
        _saving = false;
        _items
          ..clear()
          ..add(_newDraftItem());
        _expandedIndex = 0;
        _successInline = outcome.message;
      });
      if (widget.onSubmittedReload != null) {
        unawaited(widget.onSubmittedReload!());
      }
      return;
    }

    Navigator.pop(context, outcome);
  }

  @override
  Widget build(BuildContext context) {
    final projectIds = _options.projects
        .map((p) => _safeInt(p['id']))
        .whereType<int>()
        .toList();
    final safeProject = safeDropdownValue<int>(
      _projectId,
      projectIds,
      fallback: projectIds.isNotEmpty ? projectIds.first : null,
    );
    final equipmentIds = _options.availableEquipments
        .map((e) => _safeInt(e['id']))
        .whereType<int>()
        .toList();

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 12,
          bottom: MediaQuery.of(context).viewInsets.bottom + 18,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.9,
          ),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.inventory_2_outlined,
                        size: 18,
                        color: Color(0xFF1D4ED8),
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Buat Pengajuan Material',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink,
                            ),
                          ),
                          Text(
                            'Isi kebutuhan proyek lalu kirim dalam satu pengajuan.',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: _saving ? null : () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded, size: 20),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DropdownButtonFormField<int>(
                          initialValue: safeProject,
                          isExpanded: true,
                          validator: (v) => (v == null || v <= 0)
                              ? 'Proyek tujuan wajib dipilih'
                              : null,
                          icon: const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            color: Color(0xFF475569),
                          ),
                          dropdownColor: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          decoration: widget.decoBuilder(
                            'Proyek Tujuan',
                            labelWidget: const _RequiredLabel('Proyek Tujuan'),
                          ),
                          items: _options.projects
                              .where((p) => _safeInt(p['id']) != null)
                              .map(
                                (p) => DropdownMenuItem<int>(
                                  value: _safeInt(p['id'])!,
                                  child: Text(
                                    '${p['project_code']} — ${p['name']}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _projectId = v);
                          },
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Rincian Material (${_items.length} item)',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.ink,
                                ),
                              ),
                            ),
                            Material(
                              color: const Color(0xFFECFDF5),
                              borderRadius: BorderRadius.circular(10),
                              child: InkWell(
                                key: const Key('mr_add_row_button'),
                                onTap: _saving ? null : _addRow,
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: const Color(0xFFA7F3D0),
                                    ),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.add_rounded,
                                        size: 16,
                                        color: Color(0xFF059669),
                                      ),
                                      SizedBox(width: 4),
                                      Text(
                                        'Tambah',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF059669),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ...List.generate(_items.length, (idx) {
                          return _buildAccordionItem(idx, equipmentIds);
                        }),
                        if (_successInline != null) ...[
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFECFDF5),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: const Color(0xFFA7F3D0),
                              ),
                            ),
                            child: Text(
                              _successInline!,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF047857),
                              ),
                            ),
                          ),
                        ],
                        if (_errorText != null) ...[
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF2F2),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: const Color(0xFFFECACA),
                              ),
                            ),
                            child: Text(
                              _errorText!,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.danger,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),
                      ],
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.only(top: 10),
                  decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          const Text(
                            'Total Estimasi',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.muted,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            AppFormatters.rupiah(_grandTotal),
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF1D4ED8),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          key: const Key('mr_submit_close_button'),
                          onPressed: _saving
                              ? null
                              : () => _submit(keepOpen: false),
                          icon: const Icon(Icons.send_rounded, size: 16),
                          label: Text(
                            _saving
                                ? 'Mengirim...'
                                : 'Kirim Pengajuan Material',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1D4ED8),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      TextButton.icon(
                        key: const Key('mr_submit_keep_open_button'),
                        onPressed: _saving
                            ? null
                            : () => _submit(keepOpen: true),
                        icon: const Icon(Icons.add_rounded, size: 16),
                        label: const Text(
                          'Kirim & Buat Baru',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xFF1D4ED8),
                        ),
                      ),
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

  Widget _buildAccordionItem(int idx, List<int> equipmentIds) {
    final item = _items[idx];
    final isExpanded = idx == _expandedIndex;
    final isMaterial = item.mode == 'material';

    if (!isExpanded) {
      final summaryTitle = isMaterial
          ? (item.nameCtrl.text.trim().isNotEmpty
                ? item.nameCtrl.text.trim()
                : 'Item belum diisi')
          : (_options.availableEquipments
                    .where((e) => _safeInt(e['id']) == item.equipmentId)
                    .firstOrNull?['name']
                    ?.toString() ??
                'Pinjam Alat');
      final qtyText = item.qtyCtrl.text.trim().isEmpty
          ? '1'
          : item.qtyCtrl.text.trim();
      final unitText = isMaterial
          ? (item.effectiveUnit().isNotEmpty ? item.effectiveUnit() : 'Unit')
          : 'Unit';

      return Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            key: Key('mr_collapsed_item_$idx'),
            borderRadius: BorderRadius.circular(14),
            onTap: () => setState(() => _expandedIndex = idx),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '#${idx + 1}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF1D4ED8),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '$summaryTitle ($qtyText $unitText)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    AppFormatters.rupiah(item.subtotal),
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1D4ED8),
                    ),
                  ),
                  if (_items.length > 1)
                    IconButton(
                      onPressed: _saving ? null : () => _removeRow(idx),
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        size: 17,
                        color: AppColors.danger,
                      ),
                      visualDensity: VisualDensity.compact,
                    )
                  else
                    const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 18,
                      color: AppColors.muted,
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final safeEqId = safeDropdownValue<int?>(item.equipmentId, equipmentIds);
    final units = _unitOptions;
    final unitItems = <DropdownMenuItem<String>>[
      ...units.map(
        (u) => DropdownMenuItem<String>(
          value: u,
          child: Text(
            u,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
        ),
      ),
      const DropdownMenuItem<String>(
        value: _RequestDraftItem.customUnitSentinel,
        child: Text(
          'Lainnya (Ketik)',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1D4ED8),
          ),
        ),
      ),
    ];
    final validUnitValues = [...units, _RequestDraftItem.customUnitSentinel];
    final safeUnit = safeDropdownValue<String>(
      item.selectedUnit,
      validUnitValues,
      fallback: units.isNotEmpty
          ? units.first
          : _RequestDraftItem.customUnitSentinel,
    )!;

    final destHelp = switch (item.destinationType) {
      'warehouse' =>
        'Setelah disetujui & dibayar, barang masuk ke Stok Khusus Gudang.',
      'equipment' =>
        'Setelah disetujui & dibayar, barang dicatat sebagai aset alat baru.',
      _ => 'Barang langsung dikirim & dipakai habis di proyek tujuan.',
    };

    return AnimatedSize(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFBFDBFE), width: 1.2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'Item #${idx + 1}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF1D4ED8),
                    ),
                  ),
                ),
                const Spacer(),
                if (_items.length > 1)
                  IconButton(
                    onPressed: _saving ? null : () => _removeRow(idx),
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      size: 18,
                      color: AppColors.danger,
                    ),
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Hapus Item',
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _ModeToggleChip(
                      icon: Icons.inventory_2_outlined,
                      label: 'Bahan / Material',
                      selected: isMaterial,
                      onTap: () => setState(() => item.mode = 'material'),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: _ModeToggleChip(
                      icon: Icons.local_shipping_outlined,
                      label: 'Pinjam Alat',
                      selected: !isMaterial,
                      onTap: () => setState(() => item.mode = 'equipment'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            if (!isMaterial) ...[
              if (equipmentIds.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFFDE68A)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.info_outline_rounded,
                            size: 16,
                            color: Color(0xFFD97706),
                          ),
                          SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Belum ada alat berat berstatus Tersedia.',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF92400E),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Daftarkan alat baru atau ubah status alat menjadi "Tersedia" di menu Alat Berat & Aset terlebih dahulu.',
                        style: TextStyle(
                          fontSize: 11,
                          color: Color(0xFFB45309),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          OutlinedButton.icon(
                            key: const Key('mr_open_equipments_button'),
                            onPressed: () async {
                              await Navigator.pushNamed(context, '/equipments');
                              if (mounted) await _refreshOptions();
                            },
                            icon: const Icon(
                              Icons.construction_rounded,
                              size: 14,
                            ),
                            label: const Text(
                              'Buka Alat Berat',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF1D4ED8),
                              side: const BorderSide(color: Color(0xFFBFDBFE)),
                              backgroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                            ),
                          ),
                          TextButton.icon(
                            key: const Key('mr_refresh_options_button'),
                            onPressed: _refreshingOptions
                                ? null
                                : _refreshOptions,
                            icon: const Icon(Icons.refresh_rounded, size: 15),
                            label: Text(
                              _refreshingOptions ? 'Memuat...' : 'Muat Ulang',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                )
              else ...[
                DropdownButtonFormField<int?>(
                  initialValue: safeEqId,
                  isExpanded: true,
                  icon: const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: Color(0xFF475569),
                  ),
                  dropdownColor: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  decoration: widget.decoBuilder(
                    'Pilih Alat Berat Tersedia',
                    labelWidget: const _RequiredLabel(
                      'Pilih Alat Berat Tersedia',
                    ),
                  ),
                  items: _options.availableEquipments
                      .where((eq) => _safeInt(eq['id']) != null)
                      .map(
                        (eq) => DropdownMenuItem<int?>(
                          value: _safeInt(eq['id']),
                          child: Text(
                            '${eq['code']} — ${eq['name']}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => item.equipmentId = v),
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFBFDBFE)),
                  ),
                  child: const Text(
                    'Pinjam Alat internal tidak dikenakan biaya pembelian/tarif sewa (kecuali pengajuan kategori Sewa). Setelah disetujui Owner, status alat berubah menjadi Dipinjam ke proyek.',
                    style: TextStyle(fontSize: 11, color: Color(0xFF1E40AF)),
                  ),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: item.notesCtrl,
                  decoration: widget.decoBuilder(
                    'Catatan pemakaian (opsional)',
                  ),
                ),
              ],
            ] else ...[
              if (item.procurementType == 'warehouse') ...[
                Builder(
                  builder: (context) {
                    final stockedMaterials = _options.warehouseMaterials
                        .where((m) => ((m['stock'] as num?) ?? 0) > 0)
                        .toList();
                    if (stockedMaterials.isEmpty) {
                      return Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFFBEB),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFFDE68A)),
                        ),
                        child: const Text(
                          'Belum ada stok barang tersedia di gudang.',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF92400E),
                          ),
                        ),
                      );
                    }
                    final stockedIds = stockedMaterials
                        .map((m) => _safeInt(m['id']))
                        .whereType<int>()
                        .toList();
                    final safeMatId = safeDropdownValue<int?>(
                      item.matchedMaterialId,
                      stockedIds,
                    );
                    return DropdownButtonFormField<int>(
                      key: idx == 0
                          ? const Key('mr_item0_warehouse_dropdown')
                          : null,
                      initialValue: safeMatId,
                      isExpanded: true,
                      icon: const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: Color(0xFF475569),
                      ),
                      dropdownColor: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      decoration: widget.decoBuilder(
                        'Pilih Barang Stok Gudang',
                        labelWidget: const _RequiredLabel(
                          'Pilih Barang Stok Gudang',
                        ),
                      ),
                      items: stockedMaterials
                          .map(
                            (m) => DropdownMenuItem<int>(
                              value: _safeInt(m['id']) ?? 0,
                              child: Text(
                                '${m['name'] ?? '-'} (Stok: ${m['stock'] ?? 0} ${m['unit'] ?? ''})',
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12.5),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v == null) return;
                        final mat = stockedMaterials
                            .where((m) => _safeInt(m['id']) == v)
                            .firstOrNull;
                        if (mat == null) return;
                        setState(() {
                          item.matchedMaterialId = v;
                          item.nameCtrl.text = '${mat['name'] ?? ''}';
                          final u = (mat['unit'] ?? '').toString().trim();
                          if (u.isNotEmpty) {
                            final match = _unitOptions
                                .where(
                                  (opt) => opt.toLowerCase() == u.toLowerCase(),
                                )
                                .firstOrNull;
                            if (match != null) {
                              item.selectedUnit = match;
                            } else {
                              item.selectedUnit =
                                  _RequestDraftItem.customUnitSentinel;
                              item.customUnitCtrl.text = u;
                            }
                          }
                          item.priceCtrl.clear();
                        });
                      },
                      validator: (v) =>
                          (item.mode == 'material' &&
                              item.procurementType == 'warehouse' &&
                              v == null)
                          ? 'Wajib dipilih'
                          : null,
                    );
                  },
                ),
              ] else ...[
                Autocomplete<Map<String, dynamic>>(
                  optionsBuilder: (textEditingValue) {
                    final q = textEditingValue.text.trim().toLowerCase();
                    if (q.isEmpty) {
                      return _options.warehouseMaterials.take(6);
                    }
                    return _options.warehouseMaterials
                        .where((m) {
                          final name = (m['name'] ?? '')
                              .toString()
                              .toLowerCase();
                          return name.contains(q);
                        })
                        .take(6);
                  },
                  displayStringForOption: (m) => '${m['name'] ?? ''}',
                  onSelected: (m) {
                    setState(() {
                      item.nameCtrl.text = '${m['name'] ?? ''}';
                      item.matchedMaterialId = _safeInt(m['id']);
                      final u = (m['unit'] ?? '').toString().trim();
                      if (u.isNotEmpty) {
                        final match = _unitOptions
                            .where(
                              (opt) => opt.toLowerCase() == u.toLowerCase(),
                            )
                            .firstOrNull;
                        if (match != null) {
                          item.selectedUnit = match;
                        } else {
                          item.selectedUnit =
                              _RequestDraftItem.customUnitSentinel;
                          item.customUnitCtrl.text = u;
                        }
                      }
                      final price =
                          (m['effective_price'] as num?)?.toInt() ?? 0;
                      if (price > 0) {
                        item.priceCtrl.text = RupiahInputFormatter.formatDigits(
                          '$price',
                        );
                      }
                    });
                  },
                  fieldViewBuilder:
                      (ctx, textCtrl, focusNode, onFieldSubmitted) {
                        if (textCtrl.text != item.nameCtrl.text &&
                            !focusNode.hasFocus) {
                          textCtrl.text = item.nameCtrl.text;
                        }
                        return TextFormField(
                          key: idx == 0
                              ? const Key('mr_item0_name_field')
                              : null,
                          controller: textCtrl,
                          focusNode: focusNode,
                          onChanged: (v) {
                            item.nameCtrl.text = v;
                            if (item.matchedMaterialId != null) {
                              item.matchedMaterialId = null;
                            }
                          },
                          decoration: widget
                              .decoBuilder(
                                'Nama Material / Jasa',
                                labelWidget: const _RequiredLabel(
                                  'Nama Material / Jasa',
                                ),
                              )
                              .copyWith(
                                hintText: 'Cth: Semen, Paku, Besi 10mm...',
                              ),
                          validator: (v) =>
                              (item.mode == 'material' &&
                                  item.procurementType != 'warehouse' &&
                                  (v == null || v.trim().isEmpty))
                              ? 'Wajib diisi'
                              : null,
                        );
                      },
                ),
              ],
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 5,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Row(
                        children: [
                          IconButton(
                            onPressed: () {
                              final cur =
                                  int.tryParse(item.qtyCtrl.text.trim()) ?? 1;
                              if (cur > 1) {
                                setState(
                                  () => item.qtyCtrl.text = '${cur - 1}',
                                );
                              }
                            },
                            icon: const Icon(
                              Icons.remove_rounded,
                              size: 18,
                              color: Color(0xFF475569),
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                          Expanded(
                            child: TextFormField(
                              controller: item.qtyCtrl,
                              textAlign: TextAlign.center,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(
                                border: InputBorder.none,
                                isDense: true,
                                label: _RequiredLabel('Jumlah'),
                                contentPadding: EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                              ),
                              validator: (v) {
                                final q = num.tryParse((v ?? '').trim()) ?? 0;
                                return q < 1 ? 'Min. 1' : null;
                              },
                            ),
                          ),
                          IconButton(
                            onPressed: () {
                              final cur =
                                  int.tryParse(item.qtyCtrl.text.trim()) ?? 1;
                              setState(() => item.qtyCtrl.text = '${cur + 1}');
                            },
                            icon: const Icon(
                              Icons.add_rounded,
                              size: 18,
                              color: Color(0xFF1D4ED8),
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 4,
                    child: DropdownButtonFormField<String>(
                      key: idx == 0
                          ? const Key('mr_item0_unit_dropdown')
                          : null,
                      initialValue: safeUnit,
                      isExpanded: true,
                      icon: const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: Color(0xFF475569),
                      ),
                      dropdownColor: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      decoration: widget.decoBuilder(
                        'Satuan',
                        labelWidget: const _RequiredLabel('Satuan'),
                      ),
                      items: unitItems,
                      onChanged: (v) {
                        if (v != null) {
                          setState(() => item.selectedUnit = v);
                          if (v == _RequestDraftItem.customUnitSentinel) {
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              if (mounted) {
                                item.customUnitFocusNode.requestFocus();
                              }
                            });
                          }
                        }
                      },
                    ),
                  ),
                ],
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                child: safeUnit == _RequestDraftItem.customUnitSentinel
                    ? Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: TextFormField(
                          key: idx == 0
                              ? const Key('mr_item0_custom_unit_field')
                              : null,
                          controller: item.customUnitCtrl,
                          focusNode: item.customUnitFocusNode,
                          decoration: widget
                              .decoBuilder(
                                'Satuan Khusus',
                                labelWidget: const _RequiredLabel(
                                  'Satuan Khusus',
                                ),
                              )
                              .copyWith(hintText: 'Cth: Kubik, Kaleng, Lot'),
                          validator: (v) =>
                              (item.mode == 'material' &&
                                  item.selectedUnit ==
                                      _RequestDraftItem.customUnitSentinel &&
                                  (v == null || v.trim().isEmpty))
                              ? 'Wajib diisi'
                              : null,
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 4,
                    child: DropdownButtonFormField<String>(
                      initialValue: item.procurementType,
                      isExpanded: true,
                      icon: const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: Color(0xFF475569),
                      ),
                      dropdownColor: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      decoration: widget.decoBuilder('Jenis'),
                      items: const [
                        DropdownMenuItem(
                          value: 'beli',
                          child: Text(
                            'Beli Baru',
                            style: TextStyle(fontSize: 12.5),
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'sewa',
                          child: Text('Sewa', style: TextStyle(fontSize: 12.5)),
                        ),
                        DropdownMenuItem(
                          value: 'warehouse',
                          child: Text(
                            'Stok Gudang',
                            style: TextStyle(fontSize: 12.5),
                          ),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          setState(() {
                            final prev = item.procurementType;
                            item.procurementType = v;
                            if (v == 'warehouse' && prev != 'warehouse') {
                              item.matchedMaterialId = null;
                              item.nameCtrl.clear();
                              item.priceCtrl.clear();
                              item.destinationType = 'project';
                            } else if (v != 'warehouse' &&
                                prev == 'warehouse') {
                              item.matchedMaterialId = null;
                              item.nameCtrl.clear();
                              item.destinationType = 'warehouse';
                            }
                          });
                        }
                      },
                    ),
                  ),
                  if (item.procurementType != 'warehouse') ...[
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 5,
                      child: TextFormField(
                        key: idx == 0
                            ? const Key('mr_item0_price_field')
                            : null,
                        controller: item.priceCtrl,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          RupiahInputFormatter(),
                        ],
                        onChanged: (_) => setState(() {}),
                        decoration: widget
                            .decoBuilder('Harga Satuan (Rp)')
                            .copyWith(
                              prefixText: 'Rp ',
                              hintText: '0 (opsional)',
                            ),
                      ),
                    ),
                  ],
                ],
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                child: item.procurementType == 'warehouse'
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Tujuan Barang Setelah Dibeli',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.ink,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  _DestinationOptionChip(
                                    label: 'Masuk Stok Gudang',
                                    selected:
                                        item.destinationType == 'warehouse',
                                    activeColor: const Color(0xFF047857),
                                    onTap: () => setState(
                                      () => item.destinationType = 'warehouse',
                                    ),
                                  ),
                                  _DestinationOptionChip(
                                    label: 'Langsung di Proyek',
                                    selected: item.destinationType == 'project',
                                    activeColor: const Color(0xFF1D4ED8),
                                    onTap: () => setState(
                                      () => item.destinationType = 'project',
                                    ),
                                  ),
                                  _DestinationOptionChip(
                                    label: 'Inventaris Alat',
                                    selected:
                                        item.destinationType == 'equipment',
                                    activeColor: const Color(0xFFD97706),
                                    onTap: () => setState(
                                      () => item.destinationType = 'equipment',
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                destHelp,
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  color: AppColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: item.notesCtrl,
                decoration: widget
                    .decoBuilder('Catatan / Merk (opsional)')
                    .copyWith(hintText: 'Cth: Merk Tiga Roda, ukuran 10mm'),
              ),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  'Subtotal: ${AppFormatters.rupiah(item.subtotal)}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1D4ED8),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ModeToggleChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ModeToggleChip({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF1D4ED8) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 13.5,
              color: selected ? Colors.white : AppColors.muted,
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : AppColors.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DestinationOptionChip extends StatelessWidget {
  final String label;
  final bool selected;
  final Color activeColor;
  final VoidCallback onTap;

  const _DestinationOptionChip({
    required this.label,
    required this.selected,
    required this.activeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? activeColor : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? activeColor : const Color(0xFFE2E8F0),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : AppColors.ink,
          ),
        ),
      ),
    );
  }
}
