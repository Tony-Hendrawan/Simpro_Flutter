import 'package:equatable/equatable.dart';

class ReportProjectEntity extends Equatable {
  final String id;
  final String? projectCode;
  final String name;

  const ReportProjectEntity({
    required this.id,
    this.projectCode,
    required this.name,
  });

  @override
  List<Object?> get props => [id, projectCode, name];
}
