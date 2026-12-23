class ProjectEntity {
  final int id;
  final String code;
  final String name;
  final String location;
  final int? clientId;
  final String clientName;
  final double? contractValue;
  final double? budget;
  final double? spent;
  final double? remainingBudget;
  final double progress;
  final String status; // 'aktif', 'perencanaan', 'selesai', 'tertunda'
  final String statusLabel;
  final String manager;
  final String? startDate;
  final String? endDate;
  final bool isPendingSync;
  final DateTime? localCreatedAt;

  const ProjectEntity({
    required this.id,
    required this.code,
    required this.name,
    required this.location,
    this.clientId,
    required this.clientName,
    this.contractValue,
    this.budget,
    this.spent,
    this.remainingBudget,
    required this.progress,
    required this.status,
    this.statusLabel = '',
    required this.manager,
    this.startDate,
    this.endDate,
    this.isPendingSync = false,
    this.localCreatedAt,
  });

  bool get hasFinanceData => budget != null;
}
