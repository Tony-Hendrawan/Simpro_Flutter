enum SurveyMutationStatus { syncedImmediately, queuedOffline, rejectedByServer }

class SurveyMutationResult {
  final SurveyMutationStatus status;
  final String message;
  final bool isPayloadTooLarge;

  const SurveyMutationResult({
    required this.status,
    required this.message,
    this.isPayloadTooLarge = false,
  });
}
