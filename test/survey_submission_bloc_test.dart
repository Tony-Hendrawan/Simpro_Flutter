import 'package:flutter_test/flutter_test.dart';
import 'package:simpro/features/projects/data/models/project_model.dart';
import 'package:simpro/features/projects/data/repositories/projects_repository.dart';
import 'package:simpro/features/surveys/domain/entities/survey_entity.dart';
import 'package:simpro/features/surveys/domain/entities/survey_mutation_result.dart';
import 'package:simpro/features/surveys/domain/entities/survey_submission.dart';
import 'package:simpro/features/surveys/domain/entities/surveys_fetch_result.dart';
import 'package:simpro/features/surveys/domain/repositories/surveys_repository_contract.dart';
import 'package:simpro/features/surveys/domain/use_cases/get_surveys_use_case.dart';
import 'package:simpro/features/surveys/presentation/blocs/survey_submission_bloc.dart';

class _FakeSurveysRepo implements SurveysRepositoryContract {
  @override
  Future<SurveysFetchResult> fetchSurveys({
    String status = '',
    String search = '',
    bool approvalsMode = false,
  }) async {
    return const SurveysFetchResult(surveys: [], photoRequired: true);
  }

  @override
  Future<SurveyEntity> fetchSurveyDetail(int id) => throw UnimplementedError();

  @override
  Future<SurveyMutationResult> createSurvey(SurveySubmission submission) =>
      throw UnimplementedError();

  @override
  Future<SurveyMutationResult> updateSurvey(
    int id,
    SurveySubmission submission,
  ) => throw UnimplementedError();

  @override
  Future<SurveyMutationResult> submitDraft(int id, {required String label}) =>
      throw UnimplementedError();

  @override
  Future<String> deleteSurvey(int id) => throw UnimplementedError();

  @override
  Future<String> reviewSurvey({
    required int id,
    required String action,
    String? reviewerNotes,
  }) => throw UnimplementedError();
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
          id: 1,
          code: 'P001',
          name: 'Proyek Aktif',
          location: 'Jakarta',
          progress: 20,
          status: 'aktif',
          manager: 'Budi',
          clientName: 'Klien A',
        ),
        ProjectModel(
          id: 2,
          code: 'P002',
          name: 'Proyek Selesai',
          location: 'Bandung',
          progress: 100,
          status: 'selesai',
          manager: 'Budi',
          clientName: 'Klien B',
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
  test('SurveySubmissionBloc filters active projects and loads photoRequired', () async {
    final bloc = SurveySubmissionBloc(
      getSurveysUseCase: GetSurveysUseCase(_FakeSurveysRepo()),
      projectsRepository: _FakeProjectsRepo(),
    );
    addTearDown(bloc.close);

    final state = await bloc.load();
    expect(state.loading, isFalse);
    expect(state.photoRequired, isTrue);
    expect(state.projects.length, 1);
    expect(state.projects.first.id, 1);
  });
}
