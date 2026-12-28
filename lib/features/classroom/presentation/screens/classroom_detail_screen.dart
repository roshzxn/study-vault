import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:study_vault/features/academic/presentation/providers/academic_workspace_provider.dart';
import '../providers/classroom_providers.dart';
import '../providers/google_classroom_provider.dart';
import '../widgets/classroom_attachments_list.dart';
import '../../domain/models/models.dart';
import 'package:study_vault/core/design/design_system.dart';

class ClassroomDetailScreen extends ConsumerStatefulWidget {
  final String classroomId;

  const ClassroomDetailScreen({
    super.key,
    required this.classroomId,
  });

  @override
  ConsumerState<ClassroomDetailScreen> createState() => _ClassroomDetailScreenState();
}

class _ClassroomDetailScreenState extends ConsumerState<ClassroomDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final detailAsync = ref.watch(classroomDetailProvider(widget.classroomId));

    return AppGlassBackdrop(
      child: detailAsync.when(
      loading: () => const Scaffold(
        backgroundColor: Colors.transparent,
        body: Center(child: CircularProgressIndicator(color: AppColors.primary)),
      ),
      error: (err, _) => Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppTopBar(
          title: 'Error',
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
                    context.go('/classrooms');
                  }
                },
              ),
            ),
          ),
        ),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, color: Colors.redAccent, size: 48),
              const SizedBox(height: 12),
              Text(
                'Classroom not found',
                style: AppTypography.titleMedium.copyWith(color: AppColors.adaptiveTextPrimary(context)),
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () => context.go('/classrooms'),
                child: const Text('Back to Classrooms'),
              ),
            ],
          ),
        ),
      ),
      data: (state) {
        final c = state.classroom;
        return Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppTopBar(
            title: c.name,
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
                      context.go('/classrooms');
                    }
                  },
                ),
              ),
            ),
            actions: [
              if (c.isGoogleClassroom) ...[
                IconButton(
                  tooltip: 'Sync Google Classroom',
                  icon: Icon(Icons.sync_rounded, color: Theme.of(context).colorScheme.secondary, size: 20),
                  onPressed: () async {
                    await ref.read(googleClassroomProvider.notifier).syncNow(promptIfNeeded: true);
                    await ref.read(classroomDetailProvider(widget.classroomId).notifier).loadDetails();
                  },
                ),
                if (c.externalUrl != null && c.externalUrl!.isNotEmpty)
                  IconButton(
                    tooltip: 'Open in Google Classroom',
                    icon: Icon(Icons.open_in_new_rounded, color: AppColors.adaptiveTextSecondary(context), size: 20),
                    onPressed: () => launchUrl(
                      Uri.parse(c.externalUrl!),
                      mode: LaunchMode.externalApplication,
                    ),
                  ),
              ] else
                IconButton(
                  tooltip: 'Copy Class Code',
                  icon: Icon(Icons.copy, color: AppColors.adaptiveTextSecondary(context), size: 20),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: c.code));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Class code ${c.code} copied to clipboard!'),
                        backgroundColor: AppColors.primary,
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  },
                ),
              const SizedBox(width: 8),
            ],
            bottom: TabBar(
              controller: _tabController,
              indicatorColor: Theme.of(context).colorScheme.secondary,
              indicatorWeight: 3,
              labelColor: Theme.of(context).colorScheme.secondary,
              unselectedLabelColor: AppColors.adaptiveTextMuted(context),
              labelStyle: AppTypography.bodySmall.copyWith(fontWeight: FontWeight.bold),
              tabs: const [
                Tab(text: 'Stream'),
                Tab(text: 'Classwork'),
                Tab(text: 'People'),
                Tab(text: 'Grades'),
              ],
            ),
          ),
          body: TabBarView(
            controller: _tabController,
            children: [
              _buildStreamTab(context, state),
              _buildClassworkTab(context, state),
              _buildPeopleTab(context, state),
              _buildGradesTab(context, state),
            ],
          ),
        );
      },
      ),
    );
  }

  // ==========================================
  // TAB 1: STREAM
  // ==========================================

  Widget _buildStreamTab(BuildContext context, ClassroomDetailState state) {
    final c = state.classroom;
    Color headerBg = const Color(0xFF312E81);
    if (c.bannerTheme == 'emerald') headerBg = const Color(0xFF064E3B);
    if (c.bannerTheme == 'amber') headerBg = const Color(0xFF78350F);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Class Banner Card
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: headerBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.adaptiveBorder(context)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      c.name,
                      style: AppTypography.titleLarge.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.black45,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.key, size: 14, color: Colors.white70),
                        const SizedBox(width: 4),
                        Text(
                          c.code,
                          style: AppTypography.labelSmall.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (c.section != null) ...[
                const SizedBox(height: 6),
                Text(
                  c.section!,
                  style: AppTypography.bodySmall.copyWith(color: Colors.white70),
                ),
              ],
              if (c.description != null && c.description!.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  c.description!,
                  style: AppTypography.bodySmall.copyWith(color: Colors.white.withValues(alpha: 0.85)),
                ),
              ],
              const SizedBox(height: 12),
              _buildSubjectLinkRow(context, c),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Source-aware Announcement Composer vs Read-Only Google Notice
        if (c.isGoogleClassroom)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.adaptiveSurface(context),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.adaptiveBorder(context)),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.sync_lock_rounded,
                  size: 18,
                  color: Theme.of(context).colorScheme.secondary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Read-only stream synced from Google Classroom.',
                    style: AppTypography.bodySmall.copyWith(
                      color: AppColors.adaptiveTextSecondary(context),
                    ),
                  ),
                ),
                if (c.externalUrl != null && c.externalUrl!.isNotEmpty)
                  TextButton(
                    onPressed: () => launchUrl(
                      Uri.parse(c.externalUrl!),
                      mode: LaunchMode.externalApplication,
                    ),
                    child: const Text('Open'),
                  ),
              ],
            ),
          )
        else
          _buildAnnouncementComposer(context),
        const SizedBox(height: 16),

        // Stream Announcements List
        if (state.announcements.isEmpty)
          Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                children: [
                  Icon(Icons.chat_bubble_outline, size: 40, color: AppColors.adaptiveTextMuted(context)),
                  const SizedBox(height: 8),
                  Text(
                    'No stream announcements yet',
                    style: AppTypography.bodySmall.copyWith(color: AppColors.adaptiveTextMuted(context)),
                  ),
                ],
              ),
            ),
          )
        else
          ...state.announcements.map(
            (ann) => _buildAnnouncementCard(
              context,
              ann,
              subjectId: c.academicSubjectId,
            ),
          ),
      ],
    );
  }

  Widget _buildAnnouncementComposer(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.adaptiveSurface(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.adaptiveBorder(context)),
      ),
      child: InkWell(
        onTap: () => _showPostAnnouncementDialog(context),
        child: Row(
          children: [
            const CircleAvatar(
              radius: 18,
              backgroundColor: AppColors.primary,
              child: Icon(Icons.edit, size: 18, color: Colors.white),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Announce something to your class...',
                style: AppTypography.bodyMedium.copyWith(color: AppColors.adaptiveTextMuted(context)),
              ),
            ),
            const Icon(Icons.send_outlined, color: AppColors.primary, size: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildAnnouncementCard(
    BuildContext context,
    ClassroomAnnouncement ann, {
    String? subjectId,
  }) {
    final isTeacher = ann.authorRole == 'teacher';
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.adaptiveSurface(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.adaptiveBorder(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: isTeacher
                    ? AppColors.primary
                    : AppColors.adaptiveSurfaceElevated(context),
                child: Text(
                  ann.authorName.isNotEmpty ? ann.authorName[0].toUpperCase() : 'U',
                  style: TextStyle(
                    color: isTeacher ? Colors.white : AppColors.adaptiveTextPrimary(context),
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          ann.authorName,
                          style: AppTypography.bodyMedium.copyWith(
                            color: AppColors.adaptiveTextPrimary(context),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (isTeacher) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              'Teacher',
                              style: AppTypography.labelSmall.copyWith(
                                color: AppColors.primary,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    Text(
                      _formatDate(ann.createdAt),
                      style: AppTypography.labelSmall.copyWith(color: AppColors.adaptiveTextMuted(context)),
                    ),
                  ],
                ),
              ),
              if (ann.isPinned)
                const Icon(Icons.push_pin, size: 16, color: Colors.amberAccent),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            ann.content,
            style: AppTypography.bodyMedium.copyWith(color: AppColors.adaptiveTextPrimary(context), height: 1.4),
          ),
          if (ann.attachments.isNotEmpty) ...[
            const SizedBox(height: 12),
            ClassroomAttachmentsList(
              attachments: ann.attachments,
              classroomId: widget.classroomId,
              announcementId: ann.id,
              subjectId: subjectId,
            ),
          ],
        ],
      ),
    );
  }

  // ==========================================
  // TAB 2: CLASSWORK
  // ==========================================

  Widget _buildClassworkTab(BuildContext context, ClassroomDetailState state) {
    final accent = Theme.of(context).colorScheme.secondary;
    final filteredItems = state.selectedTopicId == null
        ? state.items
        : state.items.where((i) => i.topicId == state.selectedTopicId).toList();

    return Column(
      children: [
        // Topic Filter Chips
        if (state.topics.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: AppColors.adaptiveSurface(context),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ChoiceChip(
                    label: const Text('All Topics'),
                    selected: state.selectedTopicId == null,
                    onSelected: (_) => ref
                        .read(classroomDetailProvider(widget.classroomId).notifier)
                        .filterByTopic(null),
                    selectedColor: accent,
                    labelStyle: TextStyle(
                      color: state.selectedTopicId == null ? Colors.white : AppColors.adaptiveTextSecondary(context),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(width: 8),
                  ...state.topics.map(
                    (topic) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(topic.title),
                        selected: state.selectedTopicId == topic.id,
                        onSelected: (_) => ref
                            .read(classroomDetailProvider(widget.classroomId).notifier)
                            .filterByTopic(topic.id),
                        selectedColor: accent,
                        labelStyle: TextStyle(
                          color: state.selectedTopicId == topic.id
                              ? Colors.white
                              : AppColors.adaptiveTextSecondary(context),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

        // Items List
        Expanded(
          child: filteredItems.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.assignment_outlined, size: 48, color: AppColors.adaptiveTextMuted(context)),
                      const SizedBox(height: 12),
                      Text(
                        state.selectedTopicId == null
                            ? 'No classwork posted yet'
                            : 'No items in this topic',
                        style: AppTypography.bodyMedium.copyWith(color: AppColors.adaptiveTextSecondary(context)),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: filteredItems.length,
                  itemBuilder: (context, index) {
                    final item = filteredItems[index];
                    final sub = state.submissions.cast<ClassroomSubmission?>().firstWhere(
                          (s) => s?.itemId == item.id,
                          orElse: () => null,
                        );
                    return _buildClassworkItemCard(context, item, submission: sub);
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildClassworkItemCard(
    BuildContext context,
    ClassroomItem item, {
    ClassroomSubmission? submission,
  }) {
    final accent = Theme.of(context).colorScheme.secondary;
    IconData iconData = Icons.assignment;
    Color iconColor = accent;
    if (item.isMaterial) {
      iconData = Icons.menu_book;
      iconColor = AppColors.cyan;
    } else if (item.isQuiz) {
      iconData = Icons.quiz;
      iconColor = AppColors.amber;
    } else if (item.isQuestion) {
      iconData = Icons.help_outline_rounded;
      iconColor = AppColors.info;
    }

    String? statusText;
    Color? statusColor;
    if ((item.isAssignment || item.isQuestion) && submission != null) {
      if (submission.isGraded) {
        statusText = 'Graded ${submission.grade?.toInt() ?? 0}/${item.maxPoints}';
        statusColor = AppColors.emerald;
      } else if (submission.isTurnedIn) {
        statusText = 'Turned In';
        statusColor = AppColors.emerald;
      } else if (submission.late) {
        statusText = 'Late';
        statusColor = AppColors.destructive;
      } else {
        statusText = 'Assigned';
        statusColor = AppColors.warning;
      }
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.adaptiveBorder(context)),
      ),
      child: Material(
        color: AppColors.adaptiveSurface(context),
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          leading: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(iconData, color: iconColor, size: 22),
          ),
          title: Text(
            item.title,
            style: AppTypography.bodyLarge.copyWith(
              color: AppColors.adaptiveTextPrimary(context),
              fontWeight: FontWeight.bold,
            ),
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (item.description.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  item.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodySmall.copyWith(color: AppColors.adaptiveTextSecondary(context)),
                ),
              ],
              const SizedBox(height: 6),
              Wrap(
                spacing: 10,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (item.dueDate != null)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.access_time, size: 13, color: AppColors.adaptiveTextMuted(context)),
                        const SizedBox(width: 4),
                        Text(
                          'Due ${_formatDate(item.dueDate!)}',
                          style: AppTypography.labelSmall.copyWith(color: AppColors.adaptiveTextMuted(context)),
                        ),
                      ],
                    ),
                  if (item.attachments.isNotEmpty)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.attach_file_rounded, size: 13, color: AppColors.adaptiveTextMuted(context)),
                        const SizedBox(width: 2),
                        Text(
                          '${item.attachments.length}',
                          style: AppTypography.labelSmall.copyWith(color: AppColors.adaptiveTextMuted(context)),
                        ),
                      ],
                    ),
                  if (statusText != null && statusColor != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        statusText,
                        style: AppTypography.labelSmall.copyWith(
                          color: statusColor,
                          fontWeight: FontWeight.w700,
                          fontSize: 10,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
          trailing: Icon(Icons.chevron_right, color: AppColors.adaptiveTextMuted(context)),
          onTap: () {
            context.push('/classroom/${widget.classroomId}/assignment/${item.id}');
          },
        ),
      ),
    );
  }

  // ==========================================
  // TAB 3: PEOPLE
  // ==========================================

  Widget _buildPeopleTab(BuildContext context, ClassroomDetailState state) {
    final teachers = state.members.where((m) => m.isTeacher).toList();
    final students = state.members.where((m) => !m.isTeacher).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Teachers Section
        Text(
          'Teachers',
          style: AppTypography.titleMedium.copyWith(
            color: AppColors.primary,
            fontWeight: FontWeight.bold,
          ),
        ),
        Divider(color: AppColors.adaptiveBorder(context), height: 16),
        ...teachers.map((t) => _buildPersonTile(context, t.name, t.email, isTeacher: true)),
        const SizedBox(height: 24),

        // Students Section
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Classmates',
              style: AppTypography.titleMedium.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              '${students.length} students',
              style: AppTypography.bodySmall.copyWith(color: AppColors.adaptiveTextMuted(context)),
            ),
          ],
        ),
        Divider(color: AppColors.adaptiveBorder(context), height: 16),
        if (students.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              state.classroom.isGoogleClassroom
                  ? 'Classmate roster is not synced in student read-only mode. Open this course in Google Classroom to view People.'
                  : 'No students enrolled yet. Share the class code "${state.classroom.code}" to invite them.',
              style: AppTypography.bodySmall.copyWith(color: AppColors.adaptiveTextMuted(context)),
            ),
          )
        else
          ...students.map((s) => _buildPersonTile(context, s.name, s.email, isTeacher: false)),
      ],
    );
  }

  Widget _buildPersonTile(BuildContext context, String name, String? email, {required bool isTeacher}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: isTeacher ? AppColors.primary : AppColors.adaptiveSurfaceElevated(context),
            child: Text(
              name.isNotEmpty ? name[0].toUpperCase() : 'U',
              style: TextStyle(
                color: isTeacher ? Colors.white : AppColors.adaptiveTextPrimary(context),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: AppTypography.bodyMedium.copyWith(
                    color: AppColors.adaptiveTextPrimary(context),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (email != null && email.isNotEmpty)
                  Text(
                    email,
                    style: AppTypography.labelSmall.copyWith(color: AppColors.adaptiveTextMuted(context)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // TAB 4: GRADES
  // ==========================================

  Widget _buildGradesTab(BuildContext context, ClassroomDetailState state) {
    final gradedItems = state.items
        .where((i) => i.isAssignment || i.isQuestion)
        .toList();
    if (gradedItems.isEmpty) {
      return Center(
        child: Text(
          'No assignments created to grade yet.',
          style: AppTypography.bodyMedium.copyWith(color: AppColors.adaptiveTextSecondary(context)),
        ),
      );
    }

    int gradedCount = 0;
    int turnedInCount = 0;
    int pendingCount = 0;
    for (final item in gradedItems) {
      final sub = state.submissions.cast<ClassroomSubmission?>().firstWhere(
            (s) => s?.itemId == item.id,
            orElse: () => null,
          );
      if (sub != null && sub.isGraded) {
        gradedCount++;
      } else if (sub != null && sub.isTurnedIn) {
        turnedInCount++;
      } else {
        pendingCount++;
      }
    }
    final accent = Theme.of(context).colorScheme.secondary;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Class Gradebook',
          style: AppTypography.titleMedium.copyWith(
            color: AppColors.adaptiveTextPrimary(context),
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _buildGradeStatPill(context, '$gradedCount', 'Graded', AppColors.emerald),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildGradeStatPill(context, '$turnedInCount', 'Turned In', accent),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildGradeStatPill(context, '$pendingCount', 'Pending', AppColors.warning),
            ),
          ],
        ),
        const SizedBox(height: 16),
        ...gradedItems.map((item) {
          final itemSubs = state.submissions.where((s) => s.itemId == item.id).toList();
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.adaptiveSurface(context),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.adaptiveBorder(context)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        item.title,
                        style: AppTypography.bodyMedium.copyWith(
                          color: AppColors.adaptiveTextPrimary(context),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Text(
                      'Max: ${item.maxPoints} pts',
                      style: AppTypography.labelSmall.copyWith(
                        color: accent,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (itemSubs.isEmpty)
                  Text(
                    'Not submitted yet',
                    style: AppTypography.bodySmall.copyWith(color: AppColors.adaptiveTextMuted(context)),
                  )
                else
                  ...itemSubs.map((sub) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                sub.studentName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.bodySmall.copyWith(color: AppColors.adaptiveTextPrimary(context)),
                              ),
                            ),
                            Text(
                              sub.grade != null
                                  ? '${sub.grade!.toInt()}/${item.maxPoints} pts'
                                  : (sub.isTurnedIn
                                      ? 'Turned In'
                                      : (sub.late ? 'Late' : 'Assigned')),
                              style: AppTypography.bodySmall.copyWith(
                                color: sub.grade != null || sub.isTurnedIn
                                    ? AppColors.emerald
                                    : (sub.late ? AppColors.destructive : AppColors.warning),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      )),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _buildGradeStatPill(BuildContext context, String value, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.adaptiveSurface(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.adaptiveBorder(context)),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: AppTypography.titleSmall.copyWith(
              color: color,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            label,
            style: AppTypography.caption.copyWith(
              color: AppColors.adaptiveTextMuted(context),
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubjectLinkRow(BuildContext context, Classroom c) {
    final subjects = ref.watch(academicWorkspaceProvider.select((s) => s.subjects));
    final linked = c.academicSubjectId == null
        ? null
        : subjects.cast<dynamic>().firstWhere(
              (s) => s.id == c.academicSubjectId,
              orElse: () => null,
            );

    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () => _showSubjectPicker(context, c),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.black38,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: Colors.white24),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  linked != null ? Icons.link_rounded : Icons.add_link_rounded,
                  size: 14,
                  color: Colors.white,
                ),
                const SizedBox(width: 5),
                Text(
                  linked != null
                      ? 'Vault: ${linked.name}'
                      : 'Link Vault Subject',
                  style: AppTypography.labelSmall.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (linked != null)
          InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: () => context.push('/subject/${linked.id}'),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.white12,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: Colors.white24),
              ),
              child: Text(
                'Open Subject',
                style: AppTypography.labelSmall.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _showSubjectPicker(BuildContext context, Classroom c) async {
    final subjects = ref.read(academicWorkspaceProvider).subjects;
    final accent = Theme.of(context).colorScheme.secondary;

    await AppBottomSheet.show<void>(
      context: context,
      isScrollable: true,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Link Vault Subject',
            style: AppTypography.title.copyWith(
              color: AppColors.adaptiveTextPrimary(context),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Synced materials and assignments will group under this subject for Vault browsing and AI Study Mode.',
            style: AppTypography.caption.copyWith(
              color: AppColors.adaptiveTextMuted(context),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (subjects.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Text(
                'No subjects yet. Add subjects in Academic Workspace or enable Auto-create Vault Subjects in Google Classroom Sync.',
                style: AppTypography.bodySmall.copyWith(
                  color: AppColors.adaptiveTextSecondary(context),
                ),
              ),
            )
          else
            ...subjects.map(
              (subj) => ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  subj.id == c.academicSubjectId
                      ? Icons.check_circle_rounded
                      : Icons.book_outlined,
                  color: subj.id == c.academicSubjectId
                      ? accent
                      : AppColors.adaptiveTextSecondary(context),
                ),
                title: Text(
                  subj.name,
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.adaptiveTextPrimary(context),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () async {
                  Navigator.of(context).pop();
                  await ref
                      .read(classroomDetailProvider(widget.classroomId).notifier)
                      .linkAcademicSubject(subj.id);
                },
              ),
            ),
          if (c.academicSubjectId != null)
            TextButton.icon(
              icon: const Icon(Icons.link_off_rounded, size: 16),
              label: const Text('Unlink Subject'),
              onPressed: () async {
                Navigator.of(context).pop();
                await ref
                    .read(classroomDetailProvider(widget.classroomId).notifier)
                    .linkAcademicSubject(null);
              },
            ),
        ],
      ),
    );
  }

  String _formatDate(DateTime dt) {
    return '${dt.day}/${dt.month}/${dt.year}';
  }

  void _showPostAnnouncementDialog(BuildContext context) {
    final textCtrl = TextEditingController();
    AppModal.show<void>(
      context: context,
      title: 'Post Announcement',
      content: TextField(
        controller: textCtrl,
        autofocus: true,
        maxLines: 4,
        style: TextStyle(color: AppColors.adaptiveTextPrimary(context)),
        decoration: InputDecoration(
          hintText: 'Share an update, notes, or discussion with your class...',
          hintStyle: TextStyle(color: AppColors.adaptiveTextMuted(context).withValues(alpha: 0.6)),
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
            final text = textCtrl.text.trim();
            if (text.isEmpty) return;

            final userProfile = ref.read(currentUserProfileProvider);
            Navigator.pop(context);
            await ref.read(classroomDetailProvider(widget.classroomId).notifier).postAnnouncement(
                  authorId: userProfile.id,
                  authorName: userProfile.name,
                  content: text,
                );
          },
          child: const Text('Post', style: TextStyle(color: Colors.white)),
        ),
      ],
    );
  }
}
