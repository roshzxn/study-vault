import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:study_vault/core/design/design_system.dart';
import 'package:study_vault/features/academic/domain/models/models.dart';
import 'package:study_vault/features/academic/presentation/providers/academic_workspace_provider.dart';

/// Modal dialog for adding or renaming a subject within the active academic period.
class SubjectEditDialog extends ConsumerStatefulWidget {
  final AcademicSubjectEntity? existingSubject;

  const SubjectEditDialog({
    super.key,
    this.existingSubject,
  });

  static Future<bool?> show({
    required BuildContext context,
    AcademicSubjectEntity? existingSubject,
  }) {
    return showDialog<bool>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.7),
      builder: (ctx) => SubjectEditDialog(existingSubject: existingSubject),
    );
  }

  @override
  ConsumerState<SubjectEditDialog> createState() => _SubjectEditDialogState();
}

class _SubjectEditDialogState extends ConsumerState<SubjectEditDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _codeController;
  late final TextEditingController _descController;
  late final TextEditingController _teacherController;
  late final TextEditingController _roomController;
  late String _selectedColorHex;
  late int _targetAttendance;
  late int _credits;
  bool _isLoading = false;
  String? _errorMessage;

  bool get isEditing => widget.existingSubject != null;

  @override
  void initState() {
    super.initState();
    _nameController =
        TextEditingController(text: widget.existingSubject?.name ?? '');
    _codeController =
        TextEditingController(text: widget.existingSubject?.code ?? '');
    _descController =
        TextEditingController(text: widget.existingSubject?.description ?? '');
    _teacherController =
        TextEditingController(text: widget.existingSubject?.teacherName ?? '');
    _roomController =
        TextEditingController(text: widget.existingSubject?.room ?? '');
    _selectedColorHex =
        widget.existingSubject?.colorHex ?? AppColors.subjectPaletteHex.first;
    _targetAttendance = widget.existingSubject?.targetAttendancePercent ?? 75;
    _credits = widget.existingSubject?.credits ?? 0;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _codeController.dispose();
    _descController.dispose();
    _teacherController.dispose();
    _roomController.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _errorMessage = 'Subject name is required.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final notifier = ref.read(academicWorkspaceProvider.notifier);
    bool success;

    if (isEditing) {
      success = await notifier.renameSubject(
        subjectId: widget.existingSubject!.id,
        newName: name,
        code: _codeController.text.trim(),
        description: _descController.text.trim(),
        teacherName: _teacherController.text.trim(),
        room: _roomController.text.trim(),
        colorHex: _selectedColorHex,
        targetAttendancePercent: _targetAttendance,
        credits: _credits,
      );
    } else {
      success = await notifier.addSubject(
        name: name,
        code: _codeController.text.trim(),
        description: _descController.text.trim(),
        teacherName: _teacherController.text.trim(),
        room: _roomController.text.trim(),
        colorHex: _selectedColorHex,
        targetAttendancePercent: _targetAttendance,
        credits: _credits,
      );
    }

    if (mounted) {
      setState(() => _isLoading = false);
      if (success) {
        Navigator.of(context).pop(true);
      } else {
        setState(() {
          _errorMessage = ref.read(academicWorkspaceProvider).errorMessage ??
              'Failed to save subject.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.adaptiveSurface(context),
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.modal,
        side: BorderSide(
          color: AppColors.adaptiveBorder(context),
          width: AppBorders.subtleWidth,
        ),
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: AppDimensions.dialogMaxWidth,
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                isEditing ? 'Rename Subject' : 'Add Subject',
                style: AppTypography.title,
              ),
              AppSpacing.v16,
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppTextField(
                        label: 'Subject Name *',
                        hint: 'e.g. Operating Systems, Physics',
                        controller: _nameController,
                        autofocus: true,
                      ),
                      AppSpacing.v12,
                      Row(
                        children: [
                          Expanded(
                            child: AppTextField(
                              label: 'Course Code',
                              hint: 'e.g. CS301',
                              controller: _codeController,
                            ),
                          ),
                          AppSpacing.h12,
                          Expanded(
                            child: AppTextField(
                              label: 'Classroom / Room',
                              hint: 'e.g. Lab 204',
                              controller: _roomController,
                            ),
                          ),
                        ],
                      ),
                      AppSpacing.v12,
                      AppTextField(
                        label: 'Instructor / Teacher',
                        hint: 'e.g. Prof. Sharma',
                        controller: _teacherController,
                      ),
                      AppSpacing.v12,
                      AppTextField(
                        label: 'Description (optional)',
                        hint: 'Brief syllabus or professor notes',
                        controller: _descController,
                        maxLines: 2,
                      ),
                      AppSpacing.v16,
                      Text(
                        'Subject Color',
                        style: AppTypography.caption.copyWith(
                          color: AppColors.adaptiveTextSecondary(context),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      AppSpacing.v8,
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: AppColors.subjectPaletteHex.map((hex) {
                          final color = AppColors.colorForSubject(hex: hex);
                          final selected = _selectedColorHex == hex;
                          return GestureDetector(
                            onTap: () => setState(() => _selectedColorHex = hex),
                            child: Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: selected ? Colors.white : Colors.transparent,
                                  width: 2.5,
                                ),
                                boxShadow: selected
                                    ? [
                                        BoxShadow(
                                          color: color.withValues(alpha: 0.45),
                                          blurRadius: 8,
                                        )
                                      ]
                                    : null,
                              ),
                              child: selected
                                  ? const Icon(Icons.check, size: 16, color: Colors.white)
                                  : null,
                            ),
                          );
                        }).toList(),
                      ),
                      AppSpacing.v12,
                      Text(
                        'Attendance Goal: $_targetAttendance%',
                        style: AppTypography.caption.copyWith(
                          color: AppColors.adaptiveTextSecondary(context),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Slider.adaptive(
                        value: _targetAttendance.toDouble(),
                        min: 50,
                        max: 95,
                        divisions: 9,
                        label: '$_targetAttendance%',
                        onChanged: (v) =>
                            setState(() => _targetAttendance = v.round()),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Credits (optional)',
                            style: AppTypography.caption.copyWith(
                              color: AppColors.adaptiveTextSecondary(context),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.remove_circle_outline, size: 20),
                                onPressed: _credits > 0
                                    ? () => setState(() => _credits--)
                                    : null,
                              ),
                              Text('$_credits', style: AppTypography.body),
                              IconButton(
                                icon: const Icon(Icons.add_circle_outline, size: 20),
                                onPressed: _credits < 10
                                    ? () => setState(() => _credits++)
                                    : null,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              if (_errorMessage != null) ...[
                AppSpacing.v12,
                Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: AppColors.destructiveSubtle,
                    borderRadius: AppRadius.brSm,
                    border: Border.all(
                      color: AppColors.destructive.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Text(
                    _errorMessage!,
                    style: AppTypography.caption.copyWith(
                      color: AppColors.destructiveLight,
                    ),
                  ),
                ),
              ],

              AppSpacing.v24,

              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  AppButton.tertiary(
                    text: 'Cancel',
                    onPressed: () => Navigator.of(context).pop(false),
                    size: AppButtonSize.md,
                  ),
                  AppSpacing.h12,
                  AppButton.primary(
                    text: isEditing ? 'Save Changes' : 'Add Subject',
                    isLoading: _isLoading,
                    onPressed: _handleSave,
                    size: AppButtonSize.md,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
