import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/design_system.dart';
import 'package:study_vault/features/onboarding/presentation/providers/onboarding_provider.dart';
import 'purpose_selection_screen.dart';
import 'college_setup_screen.dart';
import 'college_subjects_screen.dart';
import 'school_setup_screen.dart';
import 'school_subjects_screen.dart';
import 'personal_learning_screen.dart';
import 'onboarding_complete_screen.dart';

enum _SubStage {
  purpose,
  schoolSetup,
  schoolSubjects,
  collegeSetup,
  collegeSubjects,
  universitySetup,
  universitySubjects,
  personalLearning,
  otherLearning,
  complete,
}

/// Master onboarding coordinator orchestrating multi-level student progression,
/// validation guards, draft restoration, and workspace provisioning.
class OnboardingFlowScreen extends ConsumerStatefulWidget {
  const OnboardingFlowScreen({super.key});

  @override
  ConsumerState<OnboardingFlowScreen> createState() => _OnboardingFlowScreenState();
}

class _OnboardingFlowScreenState extends ConsumerState<OnboardingFlowScreen> {
  _SubStage _currentSubStage = _SubStage.purpose;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _restoreSubStage());
  }

  List<_SubStage> _stagesFor(OnboardingState s) => [
        _SubStage.purpose,
        if (s.isSchoolSelected) ...[_SubStage.schoolSetup, _SubStage.schoolSubjects],
        if (s.isCollegeSelected) ...[_SubStage.collegeSetup, _SubStage.collegeSubjects],
        if (s.isUniversitySelected) ...[
          _SubStage.universitySetup,
          _SubStage.universitySubjects,
        ],
        if (s.isPersonalLearningSelected) _SubStage.personalLearning,
        if (s.isOtherSelected) _SubStage.otherLearning,
        _SubStage.complete,
      ];

  OnboardingStep _stepForStage(_SubStage stage) {
    switch (stage) {
      case _SubStage.purpose:
        return OnboardingStep.purpose;
      case _SubStage.schoolSetup:
      case _SubStage.collegeSetup:
      case _SubStage.universitySetup:
        return OnboardingStep.setup;
      case _SubStage.schoolSubjects:
      case _SubStage.collegeSubjects:
      case _SubStage.universitySubjects:
      case _SubStage.personalLearning:
      case _SubStage.otherLearning:
        return OnboardingStep.subjects;
      case _SubStage.complete:
        return OnboardingStep.complete;
    }
  }

  void _restoreSubStage() {
    final state = ref.read(onboardingProvider);
    final stages = _stagesFor(state);

    if (!state.hasSelectedPurposes || state.currentStep == OnboardingStep.purpose) {
      setState(() => _currentSubStage = _SubStage.purpose);
      return;
    }

    if (state.currentStep == OnboardingStep.complete) {
      setState(() => _currentSubStage = _SubStage.complete);
      return;
    }

    // Resume into first unconfigured stage for the active OnboardingStep.
    for (final stage in stages) {
      if (_stepForStage(stage) == state.currentStep) {
        setState(() => _currentSubStage = stage);
        return;
      }
    }
    setState(() => _currentSubStage = _SubStage.purpose);
  }

  void _goNext() {
    final state = ref.read(onboardingProvider);
    final stages = _stagesFor(state);
    final idx = stages.indexOf(_currentSubStage);
    final nextStage = (idx >= 0 && idx + 1 < stages.length)
        ? stages[idx + 1]
        : _SubStage.complete;
    ref.read(onboardingProvider.notifier).setStep(_stepForStage(nextStage));
    setState(() => _currentSubStage = nextStage);
  }

  void _goBack() {
    final state = ref.read(onboardingProvider);
    final stages = _stagesFor(state);
    final idx = stages.indexOf(_currentSubStage);
    if (idx <= 0) {
      ref.read(onboardingProvider.notifier).setStep(OnboardingStep.purpose);
      setState(() => _currentSubStage = _SubStage.purpose);
      return;
    }
    final prevStage = stages[idx - 1];
    ref.read(onboardingProvider.notifier).setStep(_stepForStage(prevStage));
    setState(() => _currentSubStage = prevStage);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(onboardingProvider);
    return AnimatedSwitcher(
      duration: AppAnimations.normal,
      transitionBuilder: (child, animation) =>
          FadeTransition(opacity: animation, child: child),
      child: KeyedSubtree(
        key: ValueKey(_currentSubStage),
        child: _buildCurrentSubStage(state),
      ),
    );
  }

  Widget _buildCurrentSubStage(OnboardingState state) {
    switch (_currentSubStage) {
      case _SubStage.purpose:
        return PurposeSelectionScreen(onContinue: _goNext);
      case _SubStage.schoolSetup:
        return SchoolSetupScreen(onContinue: _goNext, onBack: _goBack);
      case _SubStage.schoolSubjects:
        return SchoolSubjectsScreen(onContinue: _goNext, onBack: _goBack);
      case _SubStage.collegeSetup:
        return CollegeSetupScreen(
          purpose: OnboardingPurpose.college,
          onContinue: _goNext,
          onBack: _goBack,
        );
      case _SubStage.collegeSubjects:
        return CollegeSubjectsScreen(
          purpose: OnboardingPurpose.college,
          onContinue: _goNext,
          onBack: _goBack,
        );
      case _SubStage.universitySetup:
        return CollegeSetupScreen(
          purpose: OnboardingPurpose.university,
          onContinue: _goNext,
          onBack: _goBack,
        );
      case _SubStage.universitySubjects:
        return CollegeSubjectsScreen(
          purpose: OnboardingPurpose.university,
          onContinue: _goNext,
          onBack: _goBack,
        );
      case _SubStage.personalLearning:
        return PersonalLearningScreen(
          purpose: OnboardingPurpose.personalLearning,
          onContinue: _goNext,
          onBack: _goBack,
        );
      case _SubStage.otherLearning:
        return PersonalLearningScreen(
          purpose: OnboardingPurpose.other,
          onContinue: _goNext,
          onBack: _goBack,
        );
      case _SubStage.complete:
        return OnboardingCompleteScreen(
          onFinish: () {
            if (mounted) context.go('/home');
          },
        );
    }
  }
}
