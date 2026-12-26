import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
  static const _termSystems = ['Semester', 'Trimester', 'Quarter', 'Annual', 'Custom'];
  static const _attendanceTargets = [60, 75, 80, 85, 90];
  static const _workingDayOptions = ['Mon–Fri', 'Mon–Sat', 'Sun–Thu'];

  late final TextEditingController _institutionController;
  late final TextEditingController _degreeController;
  late final TextEditingController _branchController;
  late final TextEditingController _streamController;
  late final TextEditingController _customTermController;
  Map<String, dynamic> _rawPrefsMap = {};
  bool _isSaving = false;
  String? _successMessage;
  late String _educationLevel;
  late int _dailyStudyGoalMinutes;
  late int _preferredFocusMinutes;
  late String _preferredStudyWindow;
  late bool _trackAttendance;
  late String _termSystem;
  late int _attendanceTargetPercent;
  late String _workingDays;
  late bool _showSubjectTeacher;
  late bool _showSubjectRoom;
  late bool _showSubjectCredits;
  late bool _showSubjectAttendance;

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
        final decoded = jsonDecode(rawPrefs);
        if (decoded is Map<String, dynamic>) {
          prefsMap = decoded;
        }
      } catch (_) {}
    }
    _rawPrefsMap = Map<String, dynamic>.from(prefsMap);
    _preferredFocusMinutes =
        (prefsMap['preferred_focus_minutes'] as num?)?.toInt() ?? 25;
    _preferredStudyWindow =
        prefsMap['preferred_study_window'] as String? ?? 'Evening';
    _trackAttendance = prefsMap['track_attendance'] as bool? ?? true;

    final rawTerm = prefsMap['term_system'] as String? ?? 'Semester';
    _termSystem = _termSystems.contains(rawTerm) ? rawTerm : 'Semester';
    _customTermController = TextEditingController(
      text: prefsMap['custom_term_label'] as String? ?? '',
    );

    final rawTarget = (prefsMap['attendance_target_percent'] as num?)?.toInt() ?? 75;
    _attendanceTargetPercent =
        _attendanceTargets.contains(rawTarget) ? rawTarget : 75;

    final rawWorkingDays = prefsMap['working_days'] as String? ?? 'Mon–Fri';
    _workingDays =
        _workingDayOptions.contains(rawWorkingDays) ? rawWorkingDays : 'Mon–Fri';

    _showSubjectTeacher = prefsMap['show_subject_teacher'] as bool? ?? true;
    _showSubjectRoom = prefsMap['show_subject_room'] as bool? ?? true;
    _showSubjectCredits = prefsMap['show_subject_credits'] as bool? ?? true;
    _showSubjectAttendance = prefsMap['show_subject_attendance'] as bool? ?? true;
  }

  @override
  void dispose() {
    _institutionController.dispose();
    _degreeController.dispose();
    _branchController.dispose();
    _streamController.dispose();
    _customTermController.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    setState(() {
      _isSaving = true;
      _successMessage = null;
    });

    final updatedPrefs = <String, dynamic>{
      ..._rawPrefsMap,
      'preferred_focus_minutes': _preferredFocusMinutes,
      'preferred_study_window': _preferredStudyWindow,
      'track_attendance': _trackAttendance,
      'term_system': _termSystem,
      'custom_term_label': _customTermController.text.trim(),
      'attendance_target_percent': _attendanceTargetPercent,
      'working_days': _workingDays,
      'show_subject_teacher': _showSubjectTeacher,
      'show_subject_room': _showSubjectRoom,
      'show_subject_credits': _showSubjectCredits,
      'show_subject_attendance': _showSubjectAttendance,
    };

    final notifier = ref.read(academicWorkspaceProvider.notifier);
    final ok = await notifier.updateProfile(
      institutionName: _institutionController.text.trim(),
      degree: _degreeController.text.trim(),
      branch: _branchController.text.trim(),
      stream: _streamController.text.trim(),
      educationLevel: _educationLevel,
      dailyStudyGoalMinutes: _dailyStudyGoalMinutes,
      studyPreferencesJson: jsonEncode(updatedPrefs),
    );

    if (mounted) {
      setState(() {
        _isSaving = false;
        if (ok) {
          _rawPrefsMap = updatedPrefs;
          _successMessage = 'Academic profile updated successfully.';
        }
      });
    }
  }

  Widget _buildOptionPill({
    required BuildContext context,
    required String label,
    required bool selected,
    required Color accent,
    required VoidCallback onTap,
  }) {
    final isDark = AppColors.isDark(context);
    return AppGlassSurface(
      pill: true,
      variant: selected ? AppGlassVariant.elevated : AppGlassVariant.subtle,
      tintColor: selected ? accent.withValues(alpha: isDark ? 0.26 : 0.16) : null,
      borderColorOverride: selected ? accent.withValues(alpha: 0.80) : null,
      borderWidth: selected ? 1.2 : 0.85,
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Text(
        label,
        style: AppTypography.caption.copyWith(
          color: selected
              ? (isDark ? Colors.white : accent)
              : AppColors.adaptiveTextSecondary(context),
          fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
          fontSize: 12.5,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(academicWorkspaceProvider);
    final accent = PersonalizationScope.of(context).accent.adaptive(context);
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);

    return AppGlassBackdrop(
      accentHint: accent,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          children: [
            SafeArea(
              bottom: false,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      AppSpacing.sm,
                      AppSpacing.md,
                      AppSpacing.xs,
                    ),
                    child: Row(
                      children: [
                        AppGlassIconButton(
                          icon: AppIcons.back,
                          size: 38,
                          iconSize: 18,
                          tooltip: 'Back',
                          onPressed: () {
                            if (context.canPop()) {
                              context.pop();
                            } else {
                              context.go('/academic');
                            }
                          },
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Academic Settings',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.title.copyWith(
                              fontWeight: FontWeight.w700,
                              color: textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        AppSpacing.md,
                        AppSpacing.lg,
                        MediaQuery.paddingOf(context).bottom + AppSpacing.xxl,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Header card
                          AppCard.standard(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            child: Row(
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: accent.withValues(alpha: 0.14),
                                    borderRadius: AppRadius.brMd,
                                    border: Border.all(
                                      color: accent.withValues(alpha: 0.28),
                                      width: AppBorders.subtleWidth,
                                    ),
                                  ),
                                  child: Icon(Icons.badge_outlined, size: 20, color: accent),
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

                          AppSpacing.v16,

                          // Manage Subjects & Curriculum Card
                          AppCard.standard(
                            padding: const EdgeInsets.all(AppSpacing.md),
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
                                  onPressed: () => context.push('/academic/subjects'),
                                ),
                              ],
                            ),
                          ),

                          AppSpacing.v16,

                          // Success feedback
                          if (_successMessage != null) ...[
                            AppCard.subtle(
                              padding: const EdgeInsets.all(AppSpacing.md),
                              child: Row(
                                children: [
                                  Icon(Icons.check_circle_outline, color: accent, size: 18),
                                  AppSpacing.h8,
                                  Expanded(
                                    child: Text(
                                      _successMessage!,
                                      style: AppTypography.bodySmall.copyWith(color: accent),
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
                          AppCard.subtle(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text('Current Active Semester', style: AppTypography.label),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: accent.withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        state.currentPeriod?.name ?? 'Semester 1',
                                        style: AppTypography.caption.copyWith(
                                          fontSize: 10,
                                          letterSpacing: 0.8,
                                          color: accent,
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

                          // Education Level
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
                                    return _buildOptionPill(
                                      context: context,
                                      label: level.title,
                                      selected: _educationLevel == level.id,
                                      accent: accent,
                                      onTap: () => setState(() => _educationLevel = level.id),
                                    );
                                  }).toList(),
                                ),
                              ],
                            ),
                          ),

                          AppSpacing.v16,

                          // Academic Customization: Term System, Attendance Target, Working Days
                          AppCard.standard(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(Icons.calendar_view_month_rounded, size: 18, color: accent),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Academic Cycle & Schedule',
                                        style: AppTypography.title.copyWith(fontSize: 15, color: textPrimary),
                                      ),
                                    ),
                                  ],
                                ),
                                AppSpacing.v12,
                                Text(
                                  'Term System',
                                  style: AppTypography.caption.copyWith(
                                    color: textSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                AppSpacing.v8,
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: _termSystems.map((term) {
                                    return _buildOptionPill(
                                      context: context,
                                      label: term,
                                      selected: _termSystem == term,
                                      accent: accent,
                                      onTap: () => setState(() => _termSystem = term),
                                    );
                                  }).toList(),
                                ),
                                if (_termSystem == 'Custom') ...[
                                  AppSpacing.v12,
                                  AppTextField(
                                    label: 'Custom Term Label',
                                    hint: 'e.g. Module, Block, Cycle',
                                    controller: _customTermController,
                                  ),
                                ],
                                AppSpacing.v16,
                                Text(
                                  'Attendance Target %',
                                  style: AppTypography.caption.copyWith(
                                    color: textSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                AppSpacing.v8,
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: _attendanceTargets.map((pct) {
                                    return _buildOptionPill(
                                      context: context,
                                      label: '$pct%',
                                      selected: _attendanceTargetPercent == pct,
                                      accent: accent,
                                      onTap: () => setState(() => _attendanceTargetPercent = pct),
                                    );
                                  }).toList(),
                                ),
                                AppSpacing.v16,
                                Text(
                                  'Working Days',
                                  style: AppTypography.caption.copyWith(
                                    color: textSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                AppSpacing.v8,
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: _workingDayOptions.map((days) {
                                    return _buildOptionPill(
                                      context: context,
                                      label: days,
                                      selected: _workingDays == days,
                                      accent: accent,
                                      onTap: () => setState(() => _workingDays = days),
                                    );
                                  }).toList(),
                                ),
                              ],
                            ),
                          ),

                          AppSpacing.v16,

                          // Show Subject Details toggles
                          AppCard.standard(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    AppSpacing.md,
                                    AppSpacing.sm,
                                    AppSpacing.md,
                                    AppSpacing.xs,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(Icons.visibility_outlined, size: 18, color: accent),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'Show Subject Details',
                                          style: AppTypography.title.copyWith(fontSize: 15, color: textPrimary),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                SwitchListTile.adaptive(
                                  dense: true,
                                  activeThumbColor: accent,
                                  title: Text(
                                    'Teacher',
                                    style: AppTypography.body.copyWith(color: textPrimary),
                                  ),
                                  value: _showSubjectTeacher,
                                  onChanged: (v) => setState(() => _showSubjectTeacher = v),
                                ),
                                SwitchListTile.adaptive(
                                  dense: true,
                                  activeThumbColor: accent,
                                  title: Text(
                                    'Room',
                                    style: AppTypography.body.copyWith(color: textPrimary),
                                  ),
                                  value: _showSubjectRoom,
                                  onChanged: (v) => setState(() => _showSubjectRoom = v),
                                ),
                                SwitchListTile.adaptive(
                                  dense: true,
                                  activeThumbColor: accent,
                                  title: Text(
                                    'Credits',
                                    style: AppTypography.body.copyWith(color: textPrimary),
                                  ),
                                  value: _showSubjectCredits,
                                  onChanged: (v) => setState(() => _showSubjectCredits = v),
                                ),
                                SwitchListTile.adaptive(
                                  dense: true,
                                  activeThumbColor: accent,
                                  title: Text(
                                    'Attendance %',
                                    style: AppTypography.body.copyWith(color: textPrimary),
                                  ),
                                  value: _showSubjectAttendance,
                                  onChanged: (v) => setState(() => _showSubjectAttendance = v),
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
                  ),
                ],
              ),
            ),
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: AppStatusBarScrim(),
            ),
          ],
        ),
      ),
    );
  }
}
