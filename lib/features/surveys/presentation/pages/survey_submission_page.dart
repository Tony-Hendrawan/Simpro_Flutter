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
import '../../../../core/di/app_services.dart';
import '../../../../core/ui/spotlight_tutorial_overlay.dart';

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

  final _tourHeaderKey = GlobalKey();
  final _tourListBtnKey = GlobalKey();
  final _tourFormAreaKey = GlobalKey();
  final _tourSubmitKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _bloc = SurveySubmissionBloc(
      getSurveysUseCase: _getSurveys,
      projectsRepository: _projectsRepo,
    );
    _loadContext();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_startSpotlightTour(force: false));
    });
  }

  Future<void> _startSpotlightTour({required bool force}) async {
    final userId = AppServices.isInitialized
        ? AppServices.instance.currentUser?.id.toString()
        : null;
    final canListSurveys = AccessControl.canPermission(
      AppPermissions.siteSurveysView,
    );

    await SpotlightTutorialOverlay.show(
      context,
      storageKey: 'survey_submission_page',
      userId: userId,
      force: force,
      steps: [
        SpotlightStep(
          targetKey: _tourHeaderKey,
          icon: Icons.assignment_outlined,
          title: 'Pengajuan Survei',
          description:
              'Gunakan halaman ini untuk mengajukan survei lokasi proyek baru agar segera ditinjau oleh tim terkait.',
          borderRadius: 14,
        ),
        if (canListSurveys)
          SpotlightStep(
            targetKey: _tourListBtnKey,
            icon: Icons.list_alt_rounded,
            title: 'Buka Daftar Survei',
            description:
                'Ketuk tombol Daftar di pojok kanan atas untuk melihat hasil dan status seluruh survei lokasi.',
            borderRadius: 20,
          ),
        SpotlightStep(
          targetKey: _tourFormAreaKey,
          icon: Icons.edit_note_rounded,
          title: 'Lengkapi Formulir Survei',
          description:
              'Pilih proyek atau isi data klien & lokasi (opsional), lalu lengkapi jenis tanah, luas area, elevasi, dan unggah foto lokasi.',
          borderRadius: 16,
        ),
        SpotlightStep(
          targetKey: _tourSubmitKey,
          icon: Icons.save_rounded,
          title: 'Simpan Pengajuan Survei',
          description:
              'Setelah seluruh data dan foto sesuai, ketuk tombol ini untuk menyimpan dan mengirimkan pengajuan survei.',
          borderRadius: 14,
        ),
      ],
    );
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
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierLabel: 'Tutup',
      barrierColor: Colors.black.withValues(alpha: 0.45),
      transitionDuration: AppMotion.resolveDuration(
        context,
        AppMotion.popupDuration,
      ),
      pageBuilder: (ctx, _, _) => Center(
        child: Dialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: synced
                        ? AppColors.successSoft
                        : AppColors.warningSoft,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(
                    synced
                        ? Icons.check_circle_rounded
                        : Icons.cloud_upload_outlined,
                    color: synced ? AppColors.success : AppColors.warning,
                    size: 28,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  synced
                      ? 'Pengajuan Survei Terkirim'
                      : 'Disimpan di Antrean Offline',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  outcome.message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.45,
                    color: AppColors.muted,
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: SpringPressButton(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => Navigator.pop(ctx),
                    child: Container(
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text(
                        'Selesai',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      transitionBuilder: (_, animation, _, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: AppMotion.easeOut,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.95, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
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
                  Container(
                    key: _tourHeaderKey,
                    child: ProgressModernHeader(
                      eyebrow: '',
                      title: 'Pengajuan Survei',
                      backButtonKey: const Key('survey_submission_back_button'),
                      onBack: () => Navigator.maybePop(context),
                      solidCard: true,
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SpringPressButton(
                            borderRadius: BorderRadius.circular(999),
                            onTap: () => _startSpotlightTour(force: true),
                            child: Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: AppColors.primarySoft,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: const Color(0xFFBFDBFE),
                                ),
                              ),
                              child: const Icon(
                                Icons.help_outline_rounded,
                                size: 18,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                          if (canListSurveys) ...[
                            const SizedBox(width: 6),
                            Container(
                              key: _tourListBtnKey,
                              child: SpringPressButton(
                                key: const Key('survey_submission_list_button'),
                              borderRadius: BorderRadius.circular(999),
                              onTap: () => Navigator.pushNamed(
                                context,
                                SurveysPage.routeName,
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primarySoft,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: const Color(0xFFBFDBFE),
                                  ),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.list_alt_rounded,
                                      color: AppColors.primary,
                                      size: 16,
                                    ),
                                    SizedBox(width: 5),
                                    Text(
                                      'Daftar',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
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
                          Container(
                            key: _tourFormAreaKey,
                            child: SurveySubmissionForm(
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
                              key: _tourSubmitKey,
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
                                  height: 48,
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
