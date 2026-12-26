import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/app_card.dart';
import 'package:study_vault/features/ai/presentation/providers/chat_provider.dart';

/// Displays up to 3 recent AI study conversations on the Home dashboard
/// for instant one-tap resumption.
class RecentConversationsSection extends ConsumerWidget {
  const RecentConversationsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chatState = ref.watch(chatProvider);
    final conversations = chatState.conversations.take(3).toList();
    if (conversations.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Recent Conversations',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.title.copyWith(
                  color: AppColors.adaptiveTextPrimary(context),
                  fontSize: 16,
                ),
              ),
            ),
            TextButton(
              onPressed: () {
                ref.read(chatProvider.notifier).startNewChat();
                context.push('/ai');
              },
              child: const Text('New Chat', style: TextStyle(fontSize: 13)),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        if (conversations.isEmpty)
          AppCard.standard(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                Icon(
                  Icons.chat_bubble_outline_rounded,
                  size: 18,
                  color: AppColors.adaptiveTextMuted(context),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Start a subject-grounded chat with Study Vault AI.',
                    style: AppTypography.bodySmall.copyWith(
                      color: AppColors.adaptiveTextSecondary(context),
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => context.push('/ai'),
                  child: const Text('Ask AI'),
                ),
              ],
            ),
          )
        else
          Column(
            children: conversations.map((conv) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AppCard.standard(
                  padding: EdgeInsets.zero,
                  child: ListTile(
                  dense: true,
                  leading: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: AppColors.studyModeSubtle,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.auto_awesome_rounded,
                      size: 16,
                      color: AppColors.studyModeAccent,
                    ),
                  ),
                  title: Text(
                    conv.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.body.copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppColors.adaptiveTextPrimary(context),
                    ),
                  ),
                  subtitle: Text(
                    _formatMode(conv.mode),
                    style: AppTypography.caption.copyWith(
                      color: AppColors.adaptiveTextSecondary(context),
                    ),
                  ),
                  trailing: Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: AppColors.adaptiveTextMuted(context),
                  ),
                  onTap: () async {
                    await ref.read(chatProvider.notifier).loadConversation(conv.id);
                    if (context.mounted) {
                      context.push('/ai');
                    }
                  },
                ),
                ),
              );
            }).toList(),
          ),
      ],
    );
  }

  String _formatMode(String mode) {
    return switch (mode) {
      'tutor' => 'Socratic Tutor',
      'summarize' => 'Summary Mode',
      'quiz' => 'Practice Quiz',
      'explain' => 'Step-by-Step Explain',
      _ => 'Study Mode Q&A',
    };
  }
}
