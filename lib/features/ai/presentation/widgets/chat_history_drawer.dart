import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:study_vault/core/design/theme/glass_quality_provider.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/features/ai/data/repositories/ai_conversation_repository.dart';
import 'package:study_vault/features/ai/presentation/providers/chat_provider.dart';

/// ChatGPT-style conversation history drawer with real-time search,
/// subject badges, New Chat CTA, rename, and delete actions.
class ChatHistoryDrawer extends ConsumerStatefulWidget {
  final VoidCallback onRenamePromptRequired;
  final void Function(AiConversationItem conv) onRenameConversation;

  const ChatHistoryDrawer({
    super.key,
    required this.onRenamePromptRequired,
    required this.onRenameConversation,
  });

  @override
  ConsumerState<ChatHistoryDrawer> createState() => _ChatHistoryDrawerState();
}

class _ChatHistoryDrawerState extends ConsumerState<ChatHistoryDrawer> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _searchController.text = ref.read(chatProvider).historySearchQuery;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final chatState = ref.watch(chatProvider);
    final conversations = chatState.filteredConversations;
    final theme = Theme.of(context);

    final now = DateTime.now();
    final today = <AiConversationItem>[];
    final yesterday = <AiConversationItem>[];
    final prev7Days = <AiConversationItem>[];
    final older = <AiConversationItem>[];

    for (final conv in conversations) {
      final diff = now.difference(conv.updatedAt).inDays;
      if (diff == 0 && now.day == conv.updatedAt.day) {
        today.add(conv);
      } else if (diff <= 1) {
        yesterday.add(conv);
      } else if (diff <= 7) {
        prev7Days.add(conv);
      } else {
        older.add(conv);
      }
    }

    final quality = GlassQualityScope.of(context);
    final isDark = AppColors.isDark(context);
    final sigma = quality == GlassQuality.solid
        ? 0.0
        : (quality == GlassQuality.frosted ? 14.0 : 28.0);
    final drawerContent = SafeArea(
      child: Column(
        children: [
            // Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: AppColors.studyModeSubtle,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.school_rounded,
                      color: AppColors.studyModeAccent,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Study Vault AI',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),

            // New Chat Button
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                  ),
                  icon: const Icon(Icons.add_rounded, size: 19),
                  label: const Text(
                    'New Chat',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  onPressed: () {
                    Navigator.of(context).pop();
                    ref.read(chatProvider.notifier).startNewChat();
                  },
                ),
              ),
            ),

            // Search Conversations Input
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
              child: TextField(
                controller: _searchController,
                onChanged: (val) =>
                    ref.read(chatProvider.notifier).setHistorySearchQuery(val),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: 'Search conversations...',
                  prefixIcon: const Icon(Icons.search_rounded, size: 18),
                  suffixIcon: chatState.historySearchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear_rounded, size: 16),
                          onPressed: () {
                            _searchController.clear();
                            ref
                                .read(chatProvider.notifier)
                                .setHistorySearchQuery('');
                          },
                        )
                      : null,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  filled: true,
                  fillColor: AppColors.adaptiveSurfaceSecondary(context),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),

            Divider(height: 12, color: AppColors.adaptiveBorder(context)),

            // Conversations List
            Expanded(
              child: conversations.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 36,
                            color: AppColors.adaptiveTextMuted(context),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            chatState.historySearchQuery.isNotEmpty
                                ? 'No matching conversations'
                                : 'No previous chats',
                            style: TextStyle(
                              color: AppColors.adaptiveTextSecondary(context),
                            ),
                          ),
                        ],
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      children: [
                        if (today.isNotEmpty) ...[
                          _sectionTitle(context, 'Today'),
                          ...today.map((c) => _conversationTile(context, c, chatState)),
                        ],
                        if (yesterday.isNotEmpty) ...[
                          _sectionTitle(context, 'Yesterday'),
                          ...yesterday
                              .map((c) => _conversationTile(context, c, chatState)),
                        ],
                        if (prev7Days.isNotEmpty) ...[
                          _sectionTitle(context, 'Previous 7 Days'),
                          ...prev7Days
                              .map((c) => _conversationTile(context, c, chatState)),
                        ],
                        if (older.isNotEmpty) ...[
                          _sectionTitle(context, 'Older'),
                          ...older.map((c) => _conversationTile(context, c, chatState)),
                        ],
                      ],
                    ),
            ),
          ],
        ),
      );

    final inner = DecoratedBox(
      decoration: BoxDecoration(
        color: quality == GlassQuality.solid
            ? AppColors.adaptiveSurface(context)
            : (isDark ? const Color(0xCC121622) : const Color(0xE0F8FAFF)),
        border: Border(
          right: BorderSide(
            color: quality == GlassQuality.solid
                ? AppColors.adaptiveBorder(context)
                : AppColors.adaptiveGlassRimTop(context),
            width: 0.85,
          ),
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: drawerContent,
      ),
    );

    return Drawer(
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: sigma > 0
          ? BackdropFilter(
              filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
              child: inner,
            )
          : inner,
    );
  }

  Widget _sectionTitle(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: AppColors.adaptiveTextMuted(context),
        ),
      ),
    );
  }

  Widget _conversationTile(
    BuildContext context,
    AiConversationItem conv,
    ChatState chatState,
  ) {
    final isSelected = chatState.conversationId == conv.id;
    return Container(
      margin: const EdgeInsets.only(bottom: 2),
      decoration: BoxDecoration(
        color: isSelected ? AppColors.primarySubtle : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
      ),
      child: ListTile(
        dense: true,
        contentPadding: const EdgeInsets.only(left: 12, right: 4),
        leading: Icon(
          Icons.chat_bubble_outline_rounded,
          size: 16,
          color: isSelected
              ? AppColors.primaryLight
              : AppColors.adaptiveTextSecondary(context),
        ),
        title: Text(
          conv.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 13,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: AppColors.adaptiveTextPrimary(context),
          ),
        ),
        subtitle: conv.subjectId != null && conv.subjectId!.isNotEmpty
            ? Text(
                conv.subjectId!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  color: AppColors.adaptiveTextMuted(context),
                ),
              )
            : null,
        trailing: PopupMenuButton<String>(
          icon: Icon(
            Icons.more_horiz_rounded,
            size: 17,
            color: AppColors.adaptiveTextMuted(context),
          ),
          onSelected: (action) {
            if (action == 'rename') {
              widget.onRenameConversation(conv);
            } else if (action == 'delete') {
              ref.read(chatProvider.notifier).deleteConversation(conv.id);
            }
          },
          itemBuilder: (_) => const [
            PopupMenuItem(
              value: 'rename',
              child: Row(
                children: [
                  Icon(Icons.edit_outlined, size: 16),
                  SizedBox(width: 8),
                  Text('Rename'),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'delete',
              child: Row(
                children: [
                  Icon(Icons.delete_outline_rounded,
                      size: 16, color: AppColors.destructive),
                  SizedBox(width: 8),
                  Text('Delete', style: TextStyle(color: AppColors.destructive)),
                ],
              ),
            ),
          ],
        ),
        onTap: () {
          Navigator.of(context).pop();
          ref.read(chatProvider.notifier).loadConversation(conv.id);
        },
      ),
    );
  }
}
