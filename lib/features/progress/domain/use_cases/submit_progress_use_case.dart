import '../../../../core/network/api_client.dart';
import '../../../../core/sync/outbox_service.dart';
import '../repositories/progress_repository_contract.dart';

class SubmitProgressUseCase {
  final ProgressRepositoryContract _repository;

  const SubmitProgressUseCase(this._repository);

  Future<EnqueueOutcome> call({
    required int projectId,
    required String projectName,
    required int newProgress,
    required String notes,
    List<String> photoPaths = const [],
    List<ApiFile> photoFiles = const [],
  }) {
    return _repository.submitProgress(
      projectId: projectId,
      projectName: projectName,
      newProgress: newProgress,
      notes: notes,
      photoPaths: photoPaths,
      photoFiles: photoFiles,
    );
  }
}
