import 'package:flutter_test/flutter_test.dart';
import 'package:simpro/core/network/api_client.dart';
import 'package:simpro/core/sync/outbox_service.dart';
import 'package:simpro/features/progress/domain/entities/progress_fetch_result.dart';
import 'package:simpro/features/progress/domain/entities/progress_report_entity.dart';
import 'package:simpro/features/progress/domain/repositories/progress_repository_contract.dart';
import 'package:simpro/features/progress/domain/use_cases/get_progress_reports_use_case.dart';
import 'package:simpro/features/progress/domain/use_cases/submit_progress_use_case.dart';
import 'package:simpro/features/progress/presentation/blocs/progress_report_bloc.dart';
import 'package:simpro/features/projects/data/models/project_model.dart';
import 'package:simpro/features/projects/data/repositories/projects_repository.dart';

class _FakeProgressRepo implements ProgressRepositoryContract {
  int? submittedProgress;

  @override
  Future<ProgressFetchResult> fetchReports({
    int? projectId,
    String search = '',
  }) async {
    return ProgressFetchResult(
      reports: [
        ProgressReportEntity(
          id: 1,
          projectId: 10,
          projectName: 'Gedung A',
          currentProgress: 25,
          addedProgress: 15,
          description: 'Cor lantai 1',
          reporter: 'Pengawas',
          reportDate: '2026-12-01',
        ),
      ],
    );
  }

  @override
  Future<EnqueueOutcome> submitProgress({
    required int projectId,
    required String projectName,
    required int newProgress,
    required String notes,
    List<String> photoPaths = const [],
    List<ApiFile> photoFiles = const [],
  }) async {
    submittedProgress = newProgress;
    return const EnqueueOutcome(
      EnqueueStatus.syncedImmediately,
      'Laporan progres berhasil dikirim.',
    );
  }
}

class _FakeProjectsRepo extends ProjectsRepository {
  @override
  Future<ProjectsFetchResult> fetchProjects({
    String search = '',
    String status = '',
  }) async {
    return const ProjectsFetchResult(
      fromCache: false,
      projects: [
        ProjectModel(
          id: 10,
          code: 'P010',
          name: 'Gedung A',
          location: 'Jakarta',
          budget: 100000000,
          spent: 0,
          progress: 25,
          status: 'aktif',
          manager: 'Manajer',
          clientId: 1,
          clientName: 'Klien A',
        ),
      ],
    );
  }

  @override
  Future<ProjectsFetchResult?> readCached({
    String search = '',
    String status = '',
  }) async => null;
}

void main() {
  test('ProgressReportBloc loads projects/reports and submits progress', () async {
    final repo = _FakeProgressRepo();
    final bloc = ProgressReportBloc(
      getReportsUseCase: GetProgressReportsUseCase(repo),
      submitProgressUseCase: SubmitProgressUseCase(repo),
      projectsRepository: _FakeProjectsRepo(),
    );
    addTearDown(bloc.close);

    final state = await bloc.load();
    expect(state.loading, isFalse);
    expect(state.projects.length, 1);
    expect(state.reports.length, 1);

    final outcome = await bloc.submit(
      projectId: 10,
      projectName: 'Gedung A',
      newProgress: 40,
      notes: 'Pengecoran selesai',
    );
    expect(outcome.status, EnqueueStatus.syncedImmediately);
    expect(repo.submittedProgress, 40);
  });
}
