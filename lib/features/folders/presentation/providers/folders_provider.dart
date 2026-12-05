import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:study_vault/features/auth/presentation/providers/auth_provider.dart';
import 'package:study_vault/features/vault/presentation/providers/vault_provider.dart';

/// Unified folders provider backed by [VaultRepository] (single source of truth
/// respecting `deleted_at IS NULL` and offline-first Outbox sync).
final foldersProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final userId = ref.watch(authRepositoryProvider).getCurrentUser()?.id ?? 'guest';
  final vaultRepo = ref.watch(vaultRepositoryProvider);
  final folders = await vaultRepo.getFolders(userId: userId);
  return folders.map((f) => f.toMap()).toList();
});

final createFolderProvider = Provider((ref) {
  return ({required String name, String? parentId}) =>
      ref.read(vaultProvider.notifier).createFolder(name, parentId: parentId);
});

final deleteFolderProvider = Provider((ref) {
  return (String id) => ref.read(vaultProvider.notifier).deleteFolder(id);
});
