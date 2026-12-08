class ProjectAutofillEntry {
  final int projectId;
  final String projectCode;
  final String projectName;
  final String recipientName;
  final String recipientAddress;

  const ProjectAutofillEntry({
    required this.projectId,
    required this.projectCode,
    required this.projectName,
    required this.recipientName,
    required this.recipientAddress,
  });
}

class InvoiceProjectAutofill {
  final Map<int, ProjectAutofillEntry> byProject;
  final Map<String, String> nextNumbers;

  const InvoiceProjectAutofill({
    required this.byProject,
    required this.nextNumbers,
  });
}
