import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/app_pressable.dart';
import 'package:study_vault/features/dashboard/domain/models/dashboard_models.dart';

/// Small dashboard preview of unorganized pending items in the Inbox.
/// Adheres strictly to Section 16: real data only, zero fake materials.
class InboxPreviewSection extends StatelessWidget {
  final List<DashboardInboxItem> items;
  final int totalCount;
  final VoidCallback onAddMaterial;

  const InboxPreviewSection({
    super.key,
    required this.items,
    required this.totalCount,
    required this.onAddMaterial,
  });

  @override
  Widget build(BuildContext context) {
    final hasItems = items.isNotEmpty;
    final surfaceColor = AppColors.adaptiveSurface(context);
    final borderColor = AppColors.adaptiveBorder(context);
    final textPrimary = AppColors.adaptiveTextPrimary(context);
    final textSecondary = AppColors.adaptiveTextSecondary(context);
    final textMuted = AppColors.adaptiveTextMuted(context);
    final accentColor = AppColors.isDark(context) ? AppColors.primaryLight : AppColors.primary;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: AppRadius.card,
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header row with count badge
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Icon(
                      Icons.inbox_outlined,
                      size: 18,
                      color: accentColor,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Flexible(
                      child: Text(
                        'Inbox',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.subtitle.copyWith(
                          fontWeight: FontWeight.w700,
                          color: textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (hasItems)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.15),
                    borderRadius: AppRadius.chip,
                  ),
                  child: Text(
                    '$totalCount',
                    style: AppTypography.caption.tabular.copyWith(
                      color: accentColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                    ),
                  ),
                ),
            ],
          ),

          const SizedBox(height: AppSpacing.sm),

          // Content or Empty State
          if (!hasItems) ...[
            Text(
              'Nothing waiting here.',
              style: AppTypography.caption.copyWith(
                color: textSecondary,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              onPressed: onAddMaterial,
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: borderColor),
                shape: const RoundedRectangleBorder(borderRadius: AppRadius.button),
                visualDensity: VisualDensity.compact,
              ),
              icon: Icon(Icons.add, size: 14, color: textSecondary),
              label: Text(
                'Add Material',
                style: AppTypography.caption.copyWith(
                  color: textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ] else ...[
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: items.length,
              separatorBuilder: (_, _) => Divider(
                height: 12,
                color: borderColor,
              ),
              itemBuilder: (context, index) {
                final item = items[index];
                return AppPressable(
                  onTap: () => context.push('/inbox'),
                  borderRadius: AppRadius.brSm,
                  padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                  child: Row(
                    children: [
                      Icon(
                        item.type.toUpperCase() == 'NOTE'
                            ? Icons.description_outlined
                            : Icons.picture_as_pdf_outlined,
                        size: 16,
                        color: textMuted,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          item.title,
                          style: AppTypography.body.copyWith(
                            fontSize: 13,
                            color: textPrimary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Text(
                        item.relativeTime,
                        style: AppTypography.caption.tabular.copyWith(
                          color: textMuted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: () => context.push('/inbox'),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(vertical: 4),
                ),
                child: Text(
                  'View Inbox',
                  style: AppTypography.caption.copyWith(
                    color: accentColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
