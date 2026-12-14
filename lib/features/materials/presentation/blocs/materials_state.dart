part of 'materials_bloc.dart';

class MaterialsState {
  static const List<String> defaultUnits = ['Sak', 'Kg', 'Batang', 'Pcs', 'M3'];

  final MaterialsDashboardData? data;
  final bool loading;
  final String? error;

  const MaterialsState({this.data, this.loading = true, this.error});

  List<MaterialEntity> get materials => data?.catalog?.materials ?? const [];

  List<MaterialRequestEntity> get projectItems => data?.projectItems ?? const [];

  List<MaterialTransactionEntity> get transactions =>
      data?.transactions ?? const [];

  List<String> get knownUnits =>
      (data?.catalog?.knownUnits.isNotEmpty ?? false)
          ? data!.catalog!.knownUnits
          : defaultUnits;

  Map<String, dynamic> get stats => data?.catalog?.stats ?? const {};

  bool get fromCache => data?.catalog?.fromCache ?? false;
}
