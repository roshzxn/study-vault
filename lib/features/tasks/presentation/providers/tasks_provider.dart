import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:study_vault/features/academic/presentation/providers/academic_workspace_provider.dart';
import 'package:study_vault/features/auth/presentation/providers/auth_provider.dart';
import 'package:uuid/uuid.dart';
import '../../data/repositories/task_repository.dart';
import '../../domain/models/academic_task.dart';

final taskRepositoryProvider = Provider<TaskRepository>((ref) {
  return TaskRepository();
});

class TasksState {
  final List<AcademicTask> tasks;
  final bool isLoading;
  final String? errorMessage;

  const TasksState({
    this.tasks = const [],
    this.isLoading = false,
    this.errorMessage,
  });

  List<AcademicTask> get pendingTasks => tasks.where((t) => !t.isCompleted).toList();
  List<AcademicTask> get completedTasks => tasks.where((t) => t.isCompleted).toList();
  List<AcademicTask> get todayTasks =>
      tasks.where((t) => !t.isCompleted && (t.isDueToday || t.isOverdue)).toList();
  List<AcademicTask> get assignmentsAndProjects => tasks
      .where((t) =>
          t.taskType == AcademicTaskType.assignment ||
          t.taskType == AcademicTaskType.project)
      .toList();

  TasksState copyWith({
    List<AcademicTask>? tasks,
    bool? isLoading,
    String? errorMessage,
  }) {
    return TasksState(
      tasks: tasks ?? this.tasks,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
    );
  }
}

class TasksNotifier extends StateNotifier<TasksState> {
  final TaskRepository _repo;
  final String _userId;
  final String? _workspaceId;
  final String? _periodId;
  final Uuid _uuid = const Uuid();

  TasksNotifier({
    required this._repo,
    required this._userId,
    this._workspaceId,
    this._periodId,
  }) : super(const TasksState(isLoading: true)) {
    loadTasks();
  }

  Future<void> loadTasks() async {
    try {
      await _repo.syncClassroomAssignments(
        userId: _userId,
        workspaceId: _workspaceId,
        academicPeriodId: _periodId,
      );
      final list = await _repo.fetchTasks(
        userId: _userId,
        workspaceId: _workspaceId,
      );
      if (mounted) {
        state = state.copyWith(tasks: list, isLoading: false);
      }
    } catch (e) {
      if (mounted) {
        state = state.copyWith(isLoading: false, errorMessage: e.toString());
      }
    }
  }

  Future<AcademicTask> addTask({
    required String title,
    String? description,
    String? subjectId,
    AcademicTaskType taskType = AcademicTaskType.task,
    AcademicTaskPriority priority = AcademicTaskPriority.medium,
    DateTime? dueDate,
    DateTime? reminderAt,
    List<TaskChecklistItem> checklist = const [],
    int estimatedMinutes = 30,
  }) async {
    final now = DateTime.now();
    final task = AcademicTask(
      id: _uuid.v4(),
      userId: _userId,
      workspaceId: _workspaceId,
      academicPeriodId: _periodId,
      subjectId: subjectId,
      title: title.trim(),
      description: description?.trim().isEmpty == true ? null : description?.trim(),
      taskType: taskType,
      priority: priority,
      dueDate: dueDate,
      reminderAt: reminderAt,
      checklist: checklist,
      estimatedMinutes: estimatedMinutes,
      createdAt: now,
      updatedAt: now,
    );
    final saved = await _repo.saveTask(task);
    await loadTasks();
    return saved;
  }

  Future<void> updateTask(AcademicTask task) async {
    await _repo.saveTask(task);
    await loadTasks();
  }

  Future<void> toggleTask(AcademicTask task) async {
    await _repo.toggleCompletion(task);
    await loadTasks();
  }

  Future<void> toggleChecklistItem(AcademicTask task, String itemId) async {
    await _repo.toggleChecklistItem(task, itemId);
    await loadTasks();
  }

  Future<void> deleteTask(String taskId) async {
    await _repo.deleteTask(taskId);
    await loadTasks();
  }
}

final tasksProvider = StateNotifierProvider<TasksNotifier, TasksState>((ref) {
  final repo = ref.watch(taskRepositoryProvider);
  final userId = ref.watch(authControllerProvider.select((s) => s.userId ?? 'guest'));
  final ws = ref.watch(academicWorkspaceProvider.select((s) => s.activeWorkspace));
  final period = ref.watch(academicWorkspaceProvider.select((s) => s.selectedPeriod ?? s.currentPeriod));
  return TasksNotifier(
    repo: repo,
    userId: userId,
    workspaceId: ws?.id,
    periodId: period?.id,
  );
});
