class ProjectSubmission {
  final String? projectCode;
  final String name;
  final String location;
  final String manager;
  final int? clientId;
  final String? newClientName;
  final String? newClientPhone;
  final int contractValue;
  final int budget;
  final String startDate;
  final String endDate;
  final String status;

  const ProjectSubmission({
    this.projectCode,
    required this.name,
    required this.location,
    required this.manager,
    this.clientId,
    this.newClientName,
    this.newClientPhone,
    required this.contractValue,
    required this.budget,
    required this.startDate,
    required this.endDate,
    required this.status,
  });
}
