import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/access_control.dart';
import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/app_motion.dart';
import '../../../projects/data/repositories/projects_repository.dart';
import '../../../progress/presentation/widgets/progress_modern_chrome.dart';
import '../../data/repositories/surveys_repository.dart';
import '../../domain/entities/survey_mutation_result.dart';
import '../../domain/use_cases/create_survey_use_case.dart';
import '../../domain/use_cases/get_surveys_use_case.dart';
import '../../domain/use_cases/submit_survey_draft_use_case.dart';
import '../../domain/use_cases/update_survey_use_case.dart';
import '../blocs/survey_submission_bloc.dart';
import '../widgets/survey_form_widget.dart';
import 'surveys_page.dart';

/// Halaman khusus Pengajuan Survei Lokasi (`/survey-submission`) agar pengguna
/// lapangan, konsultan, admin, & owner dapat mengajukan survei proyek baru atau
/// proyek perencanaan baru secara langsung baik online maupun offline.
class SurveySubmissionPage extends StatefulWidget {
  const SurveySubmissionPage({super.key});

  static const String routeName = '/survey-submission';

  @override
  State<SurveySubmissionPage> createState() => _SurveySubmissionPageState();
}

class _SurveySubmissionPageState extends State<SurveySubmissionPage> {
  final _repo = SurveysRepository();
  final _projectsRepo = ProjectsRepository();
  late final _createSurvey = CreateSurveyUseCase(_repo);
  late final _getSurveys = GetSurveysUseCase(_repo);
  late final _submitSurveyDraft = SubmitSurveyDraftUseCase(_repo);
  late final _updateSurvey = UpdateSurveyUseCase(_repo);
  late final SurveySubmissionBloc _bloc;

  final _formKey = GlobalKey<SurveySubmissionFormState>();

  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _bloc = SurveySubmissionBloc(
      getSurveysUseCase: _getSurveys,
      projectsRepository: _projectsRepo,
    );
    _loadContext();
  }

  @override
  void dispose() {
    unawaited(_bloc.close());
    super.dispose();
  }

  Future<void> _loadContext() => _bloc.load();

  Future<void> _onSaved(SurveyMutationResult outcome) async {
    if (!mounted) return;
    final synced = outcome.status == SurveyMutationStatus.syncedImmediately;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: synced
                    ? AppColors.successSoft
                    : AppColors.warningSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                synced
                    ? Icons.check_circle_rounded
                    : Icons.cloud_upload_outlined,
                color: synced ? AppColors.success : AppColors.warning,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                synced
                    ? 'Pengajuan Survei Terkirim'
                    : 'Disimpan di Antrean Offline',
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          outcome.message,
          style: const TextStyle(
            fontSize: 13,
            height: 1.45,
            color: AppColors.muted,
          ),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1D4ED8),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              'Selesai',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (Navigator.canPop(context)) {
      Navigator.pop(context, true);
    } else {
      unawaited(Navigator.pushReplacementNamed(context, '/dashboard'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final canListSurveys = AccessControl.canPermission(
      AppPermissions.siteSurveysView,
    );

    return BlocProvider.value(
      value: _bloc,
      child: BlocBuilder<SurveySubmissionBloc, SurveySubmissionState>(
        builder: (context, state) {
          final loading = state.loading;
          final loadError = state.error;
          final projects = state.projects;
          final photoRequired = state.photoRequired;

          return Scaffold(
            backgroundColor: Colors.white,
            body: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  ProgressModernHeader(
                    eyebrow: '',
                    title: 'Pengajuan Survei',
                    backButtonKey: const Key('survey_submission_back_button'),
                    onBack: () => Navigator.maybePop(context),
                    solidCard: true,
                    trailing: canListSurveys
                        ? SpringPressButton(
                            key: const Key('survey_submission_list_button'),
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => Navigator.pushNamed(
                              context,
                              SurveysPage.routeName,
                            ),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.list_alt_rounded,
                                    color: Colors.white,
                                    size: 17,
                                  ),
                                  SizedBox(width: 6),
                                  Text(
                                    'Daftar',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : null,
                  ),
                  const OfflineSyncBanner(),
                  Expanded(
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: ClampingScrollPhysics(),
                      ),
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                      children: [
                        if (loading)
                          const Padding(
                            padding: EdgeInsets.only(bottom: 12),
                            child: LinearProgressIndicator(minHeight: 2),
                          ),
                        if (loadError != null) ...[
                          AppErrorCard(
                            message: loadError,
                            onRetry: _loadContext,
                          ),
                          const SizedBox(height: 12),
                        ],
                        if (loading)
                          const AppShimmerSkeleton(itemCount: 3)
                        else
                          SurveySubmissionForm(
                            key: _formKey,
                            createSurvey: _createSurvey,
                            submitDraft: _submitSurveyDraft,
                            updateSurvey: _updateSurvey,
                            projects: projects,
                            photoRequired: photoRequired,
                            showSheetChrome: false,
                            showDraftButton: false,
                            showInlineActions: false,
                            onSubmittingChanged: (val) =>
                                setState(() => _submitting = val),
                            onSaved: _onSaved,
                          ),
                      ],
                    ),
                  ),
                  Container(
                    color: Colors.white,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Divider(
                          height: 1,
                          thickness: 1,
                          color: Color(0xFFE2E8F0),
                        ),
                        SafeArea(
                          top: false,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
                            child: SizedBox(
                              width: double.infinity,
                              child: SpringPressButton(
                                key: const Key('survey_submit_button'),
                                enabled: !(loading || _submitting),
                                borderRadius: BorderRadius.circular(14),
                                onTap: (loading || _submitting)
                                    ? null
                                    : () =>
                                          _formKey.currentState?.submitDraft(),
                                child: Container(
                                  height: 50,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: (loading || _submitting)
                                        ? AppColors.primary.withValues(
                                            alpha: 0.72,
                                          )
                                        : AppColors.primary,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: _submitting
                                      ? const Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            SizedBox(
                                              width: 16,
                                              height: 16,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: Colors.white,
                                              ),
                                            ),
                                            SizedBox(width: 8),
                                            Text(
                                              'Menyimpan...',
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w700,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ],
                                        )
                                      : const Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Icon(
                                              Icons.save_rounded,
                                              size: 17,
                                              color: Colors.white,
                                            ),
                                            SizedBox(width: 8),
                                            Text(
                                              'Simpan Survei',
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w700,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ],
                                        ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
