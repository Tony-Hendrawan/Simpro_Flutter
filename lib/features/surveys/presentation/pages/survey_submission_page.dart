import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/access_control.dart';
import '../../../../core/ui/app_components.dart';
import '../../../projects/data/models/project_model.dart';
import '../../../projects/data/repositories/projects_repository.dart';
import '../../../progress/presentation/widgets/progress_modern_chrome.dart';
import '../../data/repositories/surveys_repository.dart';
import '../../domain/entities/surveys_fetch_result.dart';
import '../../domain/entities/survey_mutation_result.dart';
import '../../domain/use_cases/create_survey_use_case.dart';
import '../../domain/use_cases/get_surveys_use_case.dart';
import '../../domain/use_cases/submit_survey_draft_use_case.dart';
import '../../domain/use_cases/update_survey_use_case.dart';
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

  List<ProjectModel> _projects = const [];
  bool _photoRequired = false;
  bool _loading = true;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _loadContext();
  }

  Future<void> _loadContext() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final projFuture = _projectsRepo
          .fetchProjects()
          .then<List<ProjectModel>?>((res) => res.projects)
          .catchError((Object _) => null);
      final metaFuture = _getSurveys
          .call()
          .then<SurveysFetchResult?>((res) => res)
          .catchError((Object _) => null);

      var projects = await projFuture;
      projects ??= (await _projectsRepo.readCached())?.projects;
      final meta = await metaFuture;

      if (!mounted) return;
      setState(() {
        _projects = (projects ?? const [])
            .where((p) => p.status != 'selesai' && p.status != 'tertunda')
            .toList();
        _photoRequired = meta?.photoRequired ?? false;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = e.toString();
        _loading = false;
      });
    }
  }

  void _onSaved(SurveyMutationResult outcome) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(outcome.message),
        backgroundColor:
            outcome.status == SurveyMutationStatus.syncedImmediately
            ? AppColors.success
            : AppColors.warning,
        behavior: SnackBarBehavior.floating,
      ),
    );
    if (Navigator.canPop(context)) {
      Navigator.pop(context, true);
    } else {
      unawaited(Navigator.pushReplacementNamed(context, SurveysPage.routeName));
    }
  }

  @override
  Widget build(BuildContext context) {
    final canListSurveys = AccessControl.canPermission(
      AppPermissions.siteSurveysView,
    );

    return Scaffold(
      backgroundColor: const Color(0xFFEAF2FC),
      body: Stack(
        fit: StackFit.expand,
        children: [
          const ProgressRichBackdrop(
            assetPath: 'assets/images/validation_backdrop.jpg',
            vivid: true,
          ),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                ProgressModernHeader(
                  eyebrow: 'LAPANGAN',
                  title: 'Pengajuan Survei',
                  backButtonKey: const Key('survey_submission_back_button'),
                  onBack: () => Navigator.maybePop(context),
                  solidCard: true,
                  trailing: canListSurveys
                      ? Tooltip(
                          message: 'Daftar Survei',
                          child: Material(
                            color: const Color(0xFFF1F5FB),
                            borderRadius: BorderRadius.circular(13),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(13),
                              onTap: () => Navigator.pushNamed(
                                context,
                                SurveysPage.routeName,
                              ),
                              child: const SizedBox(
                                width: 40,
                                height: 38,
                                child: Icon(
                                  Icons.list_alt_rounded,
                                  color: Color(0xFF1E3A8A),
                                  size: 20,
                                ),
                              ),
                            ),
                          ),
                        )
                      : null,
                ),
                const OfflineSyncBanner(),
                Expanded(
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(
                      parent: BouncingScrollPhysics(),
                    ),
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
                    children: [
                      if (_loading)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 12),
                          child: LinearProgressIndicator(minHeight: 2),
                        ),
                      if (_loadError != null) ...[
                        AppErrorCard(
                          message: _loadError!,
                          onRetry: _loadContext,
                        ),
                        const SizedBox(height: 12),
                      ],
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(color: const Color(0xFFD6E3F4)),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x121E3A8A),
                              blurRadius: 18,
                              offset: Offset(0, 6),
                            ),
                          ],
                        ),
                        child: _loading
                            ? const AppLoadingSkeleton(itemCount: 3)
                            : SurveySubmissionForm(
                                createSurvey: _createSurvey,
                                submitDraft: _submitSurveyDraft,
                                updateSurvey: _updateSurvey,
                                projects: _projects,
                                photoRequired: _photoRequired,
                                showSheetChrome: false,
                                onSaved: _onSaved,
                              ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
