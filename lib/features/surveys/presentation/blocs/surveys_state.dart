import 'package:equatable/equatable.dart';

import '../../domain/entities/survey_entity.dart';

class SurveysState extends Equatable {
  final List<SurveyEntity> surveys;
  final bool photoRequired;
  final bool loading;
  final bool fromCache;
  final String? error;

  const SurveysState({
    this.surveys = const [],
    this.photoRequired = false,
    this.loading = true,
    this.fromCache = false,
    this.error,
  });

  @override
  List<Object?> get props => [
    surveys,
    photoRequired,
    loading,
    fromCache,
    error,
  ];
}
