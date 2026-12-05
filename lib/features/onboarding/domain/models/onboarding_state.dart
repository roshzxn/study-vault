import 'onboarding_models.dart';

/// Complete state container for user onboarding.
class OnboardingState {
  final OnboardingStatus status;
  final bool isLoaded;
  final Set<OnboardingPurpose> selectedPurposes;
  final CollegeSetupData? collegeData;
  final CollegeSetupData? universityData;
  final SchoolSetupData? schoolData;
  final PersonalLearningData? personalLearningData;
  final PersonalLearningData? otherData;
  final int dailyStudyGoalMinutes;
  final int preferredFocusMinutes;
  final String preferredStudyWindow;
  final bool trackAttendance;
  final OnboardingStep currentStep;
  final bool isLoading;
  final String? errorMessage;

  const OnboardingState({
    this.status = OnboardingStatus.notStarted,
    this.isLoaded = false,
    this.selectedPurposes = const {},
    this.collegeData,
    this.universityData,
    this.schoolData,
    this.personalLearningData,
    this.otherData,
    this.dailyStudyGoalMinutes = 120,
    this.preferredFocusMinutes = 25,
    this.preferredStudyWindow = 'Evening',
    this.trackAttendance = true,
    this.currentStep = OnboardingStep.purpose,
    this.isLoading = false,
    this.errorMessage,
  });

  // Backward compatibility getters for Phase 0/1/2 components
  bool get hasCompletedOnboarding => status == OnboardingStatus.completed;

  String? get course {
    if (collegeData != null) {
      final deg = collegeData!.degree.trim();
      final branch = collegeData!.branch.trim();
      return '$deg $branch'.trim();
    }
    if (universityData != null) {
      final deg = universityData!.degree.trim();
      final branch = universityData!.branch.trim();
      return '$deg $branch'.trim();
    }
    if (schoolData != null) {
      return schoolData!.grade.trim();
    }
    if (otherData != null && otherData!.topics.isNotEmpty) {
      return otherData!.topics.first;
    }
    if (personalLearningData != null && personalLearningData!.topics.isNotEmpty) {
      return personalLearningData!.topics.first;
    }
    return null;
  }

  String? get studyGoal {
    if (collegeData != null) return collegeData!.semester;
    if (universityData != null) return universityData!.semester;
    if (schoolData != null) return schoolData!.grade;
    if (otherData != null) return 'Independent Learning';
    return 'Personal Learning';
  }

  List<String> get subjects {
    final list = <String>[];
    if (collegeData != null) list.addAll(collegeData!.subjects);
    if (universityData != null) list.addAll(universityData!.subjects);
    if (schoolData != null) list.addAll(schoolData!.subjects);
    if (otherData != null) list.addAll(otherData!.topics);
    if (personalLearningData != null) list.addAll(personalLearningData!.topics);
    return list;
  }

  bool get hasSelectedPurposes => selectedPurposes.isNotEmpty;

  bool get isCollegeSelected => selectedPurposes.contains(OnboardingPurpose.college);
  bool get isUniversitySelected => selectedPurposes.contains(OnboardingPurpose.university);
  bool get isSchoolSelected => selectedPurposes.contains(OnboardingPurpose.school);
  bool get isOtherSelected => selectedPurposes.contains(OnboardingPurpose.other);
  bool get isPersonalLearningSelected =>
      selectedPurposes.contains(OnboardingPurpose.personalLearning);

  OnboardingState copyWith({
    OnboardingStatus? status,
    bool? isLoaded,
    Set<OnboardingPurpose>? selectedPurposes,
    CollegeSetupData? collegeData,
    CollegeSetupData? universityData,
    SchoolSetupData? schoolData,
    PersonalLearningData? personalLearningData,
    PersonalLearningData? otherData,
    int? dailyStudyGoalMinutes,
    int? preferredFocusMinutes,
    String? preferredStudyWindow,
    bool? trackAttendance,
    OnboardingStep? currentStep,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return OnboardingState(
      status: status ?? this.status,
      isLoaded: isLoaded ?? this.isLoaded,
      selectedPurposes: selectedPurposes ?? this.selectedPurposes,
      collegeData: collegeData ?? this.collegeData,
      universityData: universityData ?? this.universityData,
      schoolData: schoolData ?? this.schoolData,
      personalLearningData: personalLearningData ?? this.personalLearningData,
      otherData: otherData ?? this.otherData,
      dailyStudyGoalMinutes: dailyStudyGoalMinutes ?? this.dailyStudyGoalMinutes,
      preferredFocusMinutes: preferredFocusMinutes ?? this.preferredFocusMinutes,
      preferredStudyWindow: preferredStudyWindow ?? this.preferredStudyWindow,
      trackAttendance: trackAttendance ?? this.trackAttendance,
      currentStep: currentStep ?? this.currentStep,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  Map<String, dynamic> toJson() => {
        'status': status.toSerializedString(),
        'selected_purposes': selectedPurposes.map((e) => e.id).toList(),
        'college_data': collegeData?.toJson(),
        'university_data': universityData?.toJson(),
        'school_data': schoolData?.toJson(),
        'personal_learning_data': personalLearningData?.toJson(),
        'other_data': otherData?.toJson(),
        'daily_study_goal_minutes': dailyStudyGoalMinutes,
        'preferred_focus_minutes': preferredFocusMinutes,
        'preferred_study_window': preferredStudyWindow,
        'track_attendance': trackAttendance,
        'current_step': currentStep.name,
      };

  factory OnboardingState.fromJson(Map<String, dynamic> json) {
    final rawPurposes = (json['selected_purposes'] as List<dynamic>?)
            ?.map((e) => OnboardingPurpose.fromId(e.toString()))
            .toSet() ??
        {};

    return OnboardingState(
      status: OnboardingStatus.fromString(json['status'] as String?),
      isLoaded: true,
      selectedPurposes: rawPurposes,
      collegeData: json['college_data'] != null
          ? CollegeSetupData.fromJson(json['college_data'] as Map<String, dynamic>)
          : null,
      universityData: json['university_data'] != null
          ? CollegeSetupData.fromJson(json['university_data'] as Map<String, dynamic>)
          : null,
      schoolData: json['school_data'] != null
          ? SchoolSetupData.fromJson(json['school_data'] as Map<String, dynamic>)
          : null,
      personalLearningData: json['personal_learning_data'] != null
          ? PersonalLearningData.fromJson(
              json['personal_learning_data'] as Map<String, dynamic>)
          : null,
      otherData: json['other_data'] != null
          ? PersonalLearningData.fromJson(json['other_data'] as Map<String, dynamic>)
          : null,
      dailyStudyGoalMinutes:
          (json['daily_study_goal_minutes'] as num?)?.toInt() ?? 120,
      preferredFocusMinutes:
          (json['preferred_focus_minutes'] as num?)?.toInt() ?? 25,
      preferredStudyWindow:
          json['preferred_study_window'] as String? ?? 'Evening',
      trackAttendance: json['track_attendance'] as bool? ?? true,
      currentStep: OnboardingStep.fromString(json['current_step'] as String?),
    );
  }
}
