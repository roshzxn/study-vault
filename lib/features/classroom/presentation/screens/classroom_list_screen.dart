import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/design/tokens/app_colors.dart';
import '../../../../core/design/tokens/app_icons.dart';
import '../../../../core/design/tokens/app_typography.dart';
import '../../../../core/design/tokens/app_spacing.dart';
import '../../../../core/design/widgets/app_glass_backdrop.dart';
import '../../../../core/design/widgets/app_glass_icon_button.dart';
import '../../../../core/design/widgets/app_modal.dart';
import '../../../../core/design/widgets/app_top_bar.dart';
import '../providers/classroom_providers.dart';
import '../providers/google_classroom_provider.dart';
import '../widgets/google_classroom_sheet.dart';
import '../../domain/models/models.dart';

class ClassroomListScreen extends ConsumerStatefulWidget {
  const ClassroomListScreen({super.key});

  @override
  ConsumerState<ClassroomListScreen> createState() => _ClassroomListScreenState();
}

class _ClassroomListScreenState extends ConsumerState<ClassroomListScreen> {
  @override
  Widget build(BuildContext context) {
    final classroomsAsync = ref.watch(classroomListProvider);

    return AppGlassBackdrop(
      child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppTopBar(
        title: 'Classrooms',
        leading: Center(
          child: Padding(
            padding: const EdgeInsets.only(left: 10),
            child: AppGlassIconButton(
              icon: AppIcons.back,
              size: 36,
              iconSize: 18,
              tooltip: 'Back',
              onPressed: () {
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go('/home');
                }
              },
            ),
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Join with Code',
            icon: Icon(Icons.add_link, color: Theme.of(context).colorScheme.secondary),
            onPressed: () => _showJoinClassDialog(context),
          ),
          IconButton(
            tooltip: 'Create Class',
            icon: Icon(Icons.add_circle_outline, color: Theme.of(context).colorScheme.secondary),
            onPressed: () => _showCreateClassDialog(context),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: classroomsAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
        error: (err, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, color: Colors.redAccent, size: 48),
              const SizedBox(height: 12),
              Text(
                'Failed to load classrooms',
                style: AppTypography.bodyMedium.copyWith(color: AppColors.adaptiveTextSecondary(context)),
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () => ref.read(classroomListProvider.notifier).loadClassrooms(),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
        data: (classrooms) {
          if (classrooms.isEmpty) {
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, 0),
                  child: _buildGoogleClassroomBanner(context),
                ),
                Expanded(child: _buildEmptyState(context)),
              ],
            );
          }

          return RefreshIndicator(
            color: AppColors.primary,
            backgroundColor: AppColors.adaptiveSurface(context),
            onRefresh: () async {
              final gc = ref.read(googleClassroomProvider);
              if (gc.isConnected) {
                await ref.read(googleClassroomProvider.notifier).syncNow(promptIfNeeded: false);
              }
              await ref.read(classroomListProvider.notifier).loadClassrooms();
            },
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, AppSpacing.xxl),
              itemCount: classrooms.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: _buildGoogleClassroomBanner(context),
                  );
                }
                final c = classrooms[index - 1];
                return _buildClassroomCard(context, c);
              },
            ),
          );
        },
      ),
      ),
    );
  }

  Widget _buildGoogleClassroomBanner(BuildContext context) {
    final gcState = ref.watch(googleClassroomProvider);
    final accent = Theme.of(context).colorScheme.secondary;
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textMuted = AppColors.adaptiveTextMuted(context);

    return Material(
      color: AppColors.adaptiveSurface(context),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => GoogleClassroomSheet.show(context),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: gcState.isConnected
                  ? accent.withValues(alpha: 0.4)
                  : AppColors.adaptiveBorder(context),
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.sync_rounded, size: 20, color: accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      gcState.isConnected
                          ? 'Google Classroom Connected'
                          : 'Sync Real Google Classroom',
                      style: AppTypography.bodySmall.copyWith(
                        color: textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      gcState.isSyncing
                          ? 'Syncing courses, assignments & materials...'
                          : gcState.isConnected
                              ? (gcState.connectedEmail ?? 'Tap to manage or sync')
                              : 'Connect your college Google account to auto-sync',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.caption.copyWith(color: textMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (gcState.isSyncing)
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: accent),
                )
              else if (gcState.isConnected)
                IconButton(
                  tooltip: 'Sync now',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(Icons.refresh_rounded, color: accent, size: 20),
                  onPressed: () =>
                      ref.read(googleClassroomProvider.notifier).syncNow(promptIfNeeded: true),
                )
              else
                Text(
                  'Connect',
                  style: AppTypography.bodySmall.copyWith(
                    color: accent,
                    fontWeight: FontWeight.bold,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.adaptiveSurfaceElevated(context),
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.adaptiveBorder(context)),
              ),
              child: const Icon(Icons.school_outlined, size: 56, color: AppColors.primary),
            ),
            const SizedBox(height: 20),
            Text(
              'No Classrooms Yet',
              style: AppTypography.titleMedium.copyWith(
                color: AppColors.adaptiveTextPrimary(context),
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Create a course as an instructor or enter a 6-character class code from your teacher to enroll.',
              textAlign: TextAlign.center,
              style: AppTypography.bodyMedium.copyWith(color: AppColors.adaptiveTextMuted(context)),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      side: const BorderSide(color: AppColors.primary),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    ),
                    icon: const Icon(Icons.group_add),
                    label: const Text('Join Class', maxLines: 1, overflow: TextOverflow.ellipsis),
                    onPressed: () => _showJoinClassDialog(context),
                  ),
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    ),
                    icon: const Icon(Icons.add),
                    label: const Text('Create Class', maxLines: 1, overflow: TextOverflow.ellipsis),
                    onPressed: () => _showCreateClassDialog(context),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildClassroomCard(BuildContext context, Classroom c) {
    Color headerBg = const Color(0xFF312E81); // Deep indigo default
    if (c.bannerTheme == 'emerald') headerBg = const Color(0xFF064E3B);
    if (c.bannerTheme == 'amber') headerBg = const Color(0xFF78350F);
    if (c.bannerTheme == 'rose') headerBg = const Color(0xFF881337);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: AppColors.adaptiveSurface(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.adaptiveBorder(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/classroom/${c.id}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Banner
            Container(
              padding: const EdgeInsets.all(16),
              color: headerBg,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              c.name,
                              style: AppTypography.titleMedium.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (c.section != null && c.section!.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                c.section!,
                                style: AppTypography.bodySmall.copyWith(
                                  color: Colors.white70,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black38,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.white24),
                        ),
                        child: Text(
                          c.isGoogleClassroom ? 'Google' : c.code,
                          style: AppTypography.labelSmall.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            letterSpacing: c.isGoogleClassroom ? 0.3 : 1.1,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Icon(Icons.person_outline, size: 16, color: Colors.white70),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          c.creatorName,
                          style: AppTypography.bodySmall.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            // Bottom Info Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.people_alt_outlined, size: 16, color: AppColors.adaptiveTextMuted(context)),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            '${c.studentCount} Students',
                            style: AppTypography.bodySmall.copyWith(color: AppColors.adaptiveTextSecondary(context)),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Enter Classroom',
                        style: AppTypography.bodySmall.copyWith(
                          color: Theme.of(context).colorScheme.secondary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(Icons.arrow_forward_ios, size: 12, color: Theme.of(context).colorScheme.secondary),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showJoinClassDialog(BuildContext context) {
    final codeCtrl = TextEditingController();
    AppModal.show<void>(
      context: context,
      title: 'Join Classroom',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Ask your teacher for the 6-character class code, then enter it below:',
            style: AppTypography.bodySmall.copyWith(color: AppColors.adaptiveTextMuted(context)),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: codeCtrl,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            style: AppTypography.bodyLarge.copyWith(
              color: AppColors.adaptiveTextPrimary(context),
              letterSpacing: 2,
              fontWeight: FontWeight.bold,
            ),
            decoration: InputDecoration(
              hintText: 'e.g. SV-DIST',
              hintStyle: TextStyle(color: AppColors.adaptiveTextMuted(context).withValues(alpha: 0.5)),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Cancel', style: TextStyle(color: AppColors.adaptiveTextMuted(context))),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
          onPressed: () async {
            final code = codeCtrl.text.trim();
            if (code.isEmpty) return;

            final messenger = ScaffoldMessenger.of(context);
            final router = GoRouter.of(context);
            final userProfile = ref.read(currentUserProfileProvider);
            Navigator.pop(context);
            final joined = await ref.read(classroomListProvider.notifier).joinClassroomWithCode(
                  code: code,
                  studentId: userProfile.id,
                  studentName: userProfile.name,
                );

            if (!mounted) return;

            if (joined != null) {
              messenger.showSnackBar(
                SnackBar(
                  content: Text('Successfully enrolled in "${joined.name}"!'),
                  backgroundColor: Colors.green,
                ),
              );
              router.push('/classroom/${joined.id}');
            } else {
              messenger.showSnackBar(
                const SnackBar(
                  content: Text('Class code not found. Please verify with instructor.'),
                  backgroundColor: Colors.redAccent,
                ),
              );
            }
          },
          child: const Text('Join', style: TextStyle(color: Colors.white)),
        ),
      ],
    ).whenComplete(() {
      codeCtrl.dispose();
    });
  }

  void _showCreateClassDialog(BuildContext context) {
    final nameCtrl = TextEditingController();
    final sectionCtrl = TextEditingController();
    final subjectCtrl = TextEditingController();
    final roomCtrl = TextEditingController();

    AppModal.show<void>(
      context: context,
      title: 'Create Classroom',
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              autofocus: true,
              style: TextStyle(color: AppColors.adaptiveTextPrimary(context)),
              decoration: InputDecoration(
                labelText: 'Class Name (required)',
                labelStyle: TextStyle(color: AppColors.adaptiveTextSecondary(context)),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: sectionCtrl,
              style: TextStyle(color: AppColors.adaptiveTextPrimary(context)),
              decoration: InputDecoration(
                labelText: 'Section (e.g. Fall 2026)',
                labelStyle: TextStyle(color: AppColors.adaptiveTextSecondary(context)),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: subjectCtrl,
              style: TextStyle(color: AppColors.adaptiveTextPrimary(context)),
              decoration: InputDecoration(
                labelText: 'Subject',
                labelStyle: TextStyle(color: AppColors.adaptiveTextSecondary(context)),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: roomCtrl,
              style: TextStyle(color: AppColors.adaptiveTextPrimary(context)),
              decoration: InputDecoration(
                labelText: 'Room',
                labelStyle: TextStyle(color: AppColors.adaptiveTextSecondary(context)),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Cancel', style: TextStyle(color: AppColors.adaptiveTextMuted(context))),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
          onPressed: () async {
            final name = nameCtrl.text.trim();
            if (name.isEmpty) return;

            final messenger = ScaffoldMessenger.of(context);
            final router = GoRouter.of(context);
            final userProfile = ref.read(currentUserProfileProvider);
            Navigator.pop(context);
            final created = await ref.read(classroomListProvider.notifier).createClassroom(
                  name: name,
                  section: sectionCtrl.text.trim().isEmpty ? null : sectionCtrl.text.trim(),
                  subject: subjectCtrl.text.trim().isEmpty ? null : subjectCtrl.text.trim(),
                  room: roomCtrl.text.trim().isEmpty ? null : roomCtrl.text.trim(),
                  creatorId: userProfile.id,
                  creatorName: userProfile.name,
                );

            if (!mounted) return;

            if (created != null) {
              messenger.showSnackBar(
                SnackBar(
                  content: Text('Created class "${created.name}" (Code: ${created.code})'),
                  backgroundColor: Colors.green,
                ),
              );
              router.push('/classroom/${created.id}');
            }
          },
          child: const Text('Create', style: TextStyle(color: Colors.white)),
        ),
      ],
    ).whenComplete(() {
      nameCtrl.dispose();
      sectionCtrl.dispose();
      subjectCtrl.dispose();
      roomCtrl.dispose();
    });
  }
}
