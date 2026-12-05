import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/design_system.dart';
import 'package:study_vault/features/academic/presentation/providers/academic_workspace_provider.dart';
import 'package:study_vault/features/onboarding/domain/models/onboarding_models.dart';
import 'package:study_vault/features/onboarding/presentation/widgets/study_preferences_card.dart';

/// Settings screen for configuring institutional profile, degrees, and academic parameters.
class AcademicSettingsScreen extends ConsumerStatefulWidget {
  const AcademicSettingsScreen({super.key});

  @override
  ConsumerState<AcademicSettingsScreen> createState() =>
      _AcademicSettingsScreenState();
}

class _AcademicSettingsScreenState extends ConsumerState<AcademicSettingsScreen> {
  late final TextEditingController _institutionController;
  late final TextEditingController _degreeController;
  late final TextEditingController _branchController;
  late final TextEditingController _streamController;
  bool _isSaving = false;
  String? _successMessage;
  late String _educationLevel;
  late int _dailyStudyGoalMinutes;
  late int _preferredFocusMinutes;
  late String _preferredStudyWindow;
  late bool _trackAttendance;

  @override
  void initState() {
    super.initState();
    final state = ref.read(academicWorkspaceProvider);
    final profile = state.academicProfile;
    _institutionController = TextEditingController(
        text: profile?['institution_name'] as String? ?? '');
    _degreeController =
        TextEditingController(text: profile?['degree'] as String? ?? '');
    _branchController =
        TextEditingController(text: profile?['branch'] as String? ?? '');
    _streamController =
        TextEditingController(text: profile?['stream'] as String? ?? '');
    _educationLevel = (profile?['education_level'] as String?) ??
        state.activeWorkspace?.purpose.id ??
        'college';
    _dailyStudyGoalMinutes =
        (profile?['daily_study_goal_minutes'] as num?)?.toInt() ?? 120;
    Map<String, dynamic> prefsMap = {};
    final rawPrefs = profile?['study_preferences_json'] as String?;
    if (rawPrefs != null && rawPrefs.isNotEmpty) {
      try {
        prefsMap = jsonDecode(rawPrefs) as Map<String, dynamic>;
      } catch (_) {}
    }
    _preferredFocusMinutes =
        (prefsMap['preferred_focus_minutes'] as num?)?.toInt() ?? 25;
    _preferredStudyWindow =
        prefsMap['preferred_study_window'] as String? ?? 'Evening';
    _trackAttendance = prefsMap['track_attendance'] as bool? ?? true;
  }

  @override
  void dispose() {
    _institutionController.dispose();
    _degreeController.dispose();
    _branchController.dispose();
    _streamController.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    setState(() {
      _isSaving = true;
      _successMessage = null;
    });

    final notifier = ref.read(academicWorkspaceProvider.notifier);
    final ok = await notifier.updateProfile(
      institutionName: _institutionController.text.trim(),
      degree: _degreeController.text.trim(),
      branch: _branchController.text.trim(),
      stream: _streamController.text.trim(),
      educationLevel: _educationLevel,
      dailyStudyGoalMinutes: _dailyStudyGoalMinutes,
      studyPreferencesJson: jsonEncode({
        'preferred_focus_minutes': _preferredFocusMinutes,
        'preferred_study_window': _preferredStudyWindow,
        'track_attendance': _trackAttendance,
      }),
    );

    if (mounted) {
      setState(() {
        _isSaving = false;
        if (ok) {
          _successMessage = 'Academic profile updated successfully.';
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(academicWorkspaceProvider);

    return Scaffold(
      backgroundColor: AppColors.adaptiveBackground(context),
      appBar: AppTopBar(
        title: 'Academic Settings',
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.adaptiveTextPrimary(context)),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/academic');
            }
          },
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.xxl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header card
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.adaptiveSurface(context),
                borderRadius: AppRadius.card,
                border: Border.all(
                  color: AppColors.adaptiveBorder(context),
                  width: AppBorders.subtleWidth,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.primarySubtle,
                      borderRadius: AppRadius.brMd,
                      border: Border.all(
                        color: AppColors.adaptiveBorder(context),
                        width: AppBorders.subtleWidth,
                      ),
                    ),
                    child: const Icon(Icons.badge_outlined,
                        size: 20, color: AppColors.primaryLight),
                  ),
                  AppSpacing.h12,
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Academic Profile', style: AppTypography.title),
                        Text(
                          'Configure institutional details and current academic cycle.',
                          style: AppTypography.caption.copyWith(color: AppColors.adaptiveTextMuted(context)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            AppSpacing.v20,

            // Manage Subjects & Curriculum Card
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.adaptiveSurface(context),
                borderRadius: AppRadius.card,
                border: Border.all(
                  color: AppColors.adaptiveBorder(context),
                  width: AppBorders.subtleWidth,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: const Color(0x1A10B981),
                      borderRadius: AppRadius.brMd,
                    ),
                    child: const Icon(Icons.menu_book_rounded, color: Color(0xFF10B981), size: 20),
                  ),
                  AppSpacing.h12,
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Subjects & Curriculum', style: AppTypography.title.copyWith(fontSize: 16)),
                        Text(
                          '${state.subjects.length} active subjects configured',
                          style: AppTypography.caption.copyWith(color: AppColors.adaptiveTextMuted(context)),
                        ),
                      ],
                    ),
                  ),
                  AppSecondaryButton(
                    text: 'Manage',
                    icon: const Icon(Icons.arrow_forward, size: 14),
                    size: AppButtonSize.sm,
                    onPressed: () => context.push('/academic'),
                  ),
                ],
              ),
            ),

            AppSpacing.v20,

            // Success feedback
            if (_successMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.primarySubtle,
                  borderRadius: AppRadius.brMd,
                  border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle_outline,
                        color: AppColors.primaryLight, size: 18),
                    AppSpacing.h8,
                    Expanded(
                      child: Text(
                        _successMessage!,
                        style: AppTypography.bodySmall.copyWith(color: AppColors.primaryLight),
                      ),
                    ),
                  ],
                ),
              ),
              AppSpacing.v16,
            ],

            // Form Fields
            if (state.isCollege) ...[
              AppTextField(
                label: 'Institution / University',
                hint: 'e.g. Stanford University, MIT',
                controller: _institutionController,
              ),
              AppSpacing.v16,
              AppTextField(
                label: 'Degree',
                hint: 'e.g. B.E / B.Tech, B.Sc',
                controller: _degreeController,
              ),
              AppSpacing.v16,
              AppTextField(
                label: 'Department / Major',
                hint: 'e.g. Computer Science Engineering',
                controller: _branchController,
              ),
              AppSpacing.v16,
            ] else if (state.isSchool) ...[
              AppTextField(
                label: 'School Name',
                hint: 'e.g. St. Xavier High School',
                controller: _institutionController,
              ),
              AppSpacing.v16,
              AppTextField(
                label: 'Stream (optional)',
                hint: 'e.g. Science, Commerce, Arts',
                controller: _streamController,
              ),
              AppSpacing.v16,
            ],

            // Current Semester Info Card
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.adaptiveSurfaceSecondary(context),
                borderRadius: AppRadius.brMd,
                border: Border.all(
                  color: AppColors.adaptiveBorder(context),
                  width: AppBorders.subtleWidth,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Current Active Semester', style: AppTypography.label),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.primarySubtle,
                          borderRadius: AppRadius.brSm,
                        ),
                        child: Text(
                          state.currentPeriod?.name ?? 'Semester 1',
                          style: AppTypography.caption.copyWith(
                            fontSize: 10,
                            letterSpacing: 0.8,
                            color: AppColors.primaryLight,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  AppSpacing.v8,
                  Text(
                    'To advance to the next semester or view previous semesters, use the Academic Workspace switcher or history page.',
                    style: AppTypography.caption.copyWith(color: AppColors.adaptiveTextMuted(context)),
                  ),
                ],
              ),
            ),

            AppSpacing.v16,
            AppCard.standard(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Education Level',
                    style: AppTypography.title.copyWith(fontSize: 15),
                  ),
                  AppSpacing.v8,
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OnboardingPurpose.school,
                      OnboardingPurpose.college,
                      OnboardingPurpose.university,
                      OnboardingPurpose.other,
                    ].map((level) {
                      return ChoiceChip(
                        label: Text(level.title),
                        selected: _educationLevel == level.id,
                        onSelected: (_) =>
                            setState(() => _educationLevel = level.id),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            AppSpacing.v16,
            StudyPreferencesCard(
              dailyStudyGoalMinutes: _dailyStudyGoalMinutes,
              preferredStudyWindow: _preferredStudyWindow,
              preferredFocusMinutes: _preferredFocusMinutes,
              trackAttendance: _trackAttendance,
              onDailyGoalChanged: (m) =>
                  setState(() => _dailyStudyGoalMinutes = m),
              onStudyWindowChanged: (w) =>
                  setState(() => _preferredStudyWindow = w),
              onFocusMinutesChanged: (f) =>
                  setState(() => _preferredFocusMinutes = f),
              onTrackAttendanceChanged: (v) =>
                  setState(() => _trackAttendance = v),
            ),
            AppSpacing.v24,

            AppButton.primary(
              text: 'Save Changes',
              isLoading: _isSaving,
              onPressed: _handleSave,
            ),
          ],
        ),
      ),
    );
  }
}
