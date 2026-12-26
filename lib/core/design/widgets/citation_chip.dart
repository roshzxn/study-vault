import 'package:flutter/material.dart';
import 'package:study_vault/core/ai/ai_models.dart';
import 'package:study_vault/core/ai/citation_builder.dart';
import '../tokens/tokens.dart';

/// Clean expandable source citation chip & evidence card for grounded AI answers.
class CitationChip extends StatelessWidget {
  final AiSource source;
  final bool isSelected;
  final VoidCallback? onTap;

  const CitationChip({
    super.key,
    required this.source,
    this.isSelected = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final label = CitationBuilder.formatCitationChip(source);

    return ActionChip(
      onPressed: onTap,
      avatar: Icon(
        Icons.menu_book_rounded,
        size: 13,
        color: isSelected ? AppColors.primaryLight : AppColors.studyModeAccent,
      ),
      label: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.caption.copyWith(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: AppColors.adaptiveTextPrimary(context),
        ),
      ),
      backgroundColor: isSelected
          ? AppColors.primary.withValues(alpha: 0.16)
          : AppColors.adaptiveSurfaceElevated(context),
      side: BorderSide(
        color: isSelected
            ? AppColors.primary
            : AppColors.adaptiveBorder(context),
        width: 1,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }
}

/// Inline expandable reference card showing the exact quoted material excerpt
/// and a deep-link action to inspect the cited page in the Document Viewer.
class CitationEvidenceCard extends StatelessWidget {
  final AiSource source;
  final VoidCallback? onOpenViewer;
  final VoidCallback? onQuizMaterial;
  final VoidCallback? onClose;

  const CitationEvidenceCard({
    super.key,
    required this.source,
    this.onOpenViewer,
    this.onQuizMaterial,
    this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final confidencePct = (source.similarity * 100).round().clamp(0, 100);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.adaptiveSurface(context),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.adaptiveBorder(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.menu_book_rounded,
                size: 15,
                color: AppColors.studyModeAccent,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  source.fileName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodySmall.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.adaptiveTextPrimary(context),
                  ),
                ),
              ),
              if (source.pageNumber > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.studyModeSubtle,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    'Page ${source.pageNumber}',
                    style: AppTypography.caption.copyWith(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.studyModeAccent,
                    ),
                  ),
                ),
              if (onClose != null) ...[
                const SizedBox(width: 4),
                InkWell(
                  onTap: onClose,
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: Icon(
                      Icons.close_rounded,
                      size: 15,
                      color: AppColors.adaptiveTextMuted(context),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Grounding Confidence: $confidencePct%',
            style: AppTypography.caption.copyWith(
              fontSize: 11,
              color: AppColors.studyModeAccent,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (source.snippet != null && source.snippet!.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              source.snippet!.trim(),
              style: AppTypography.caption.copyWith(
                fontSize: 12.5,
                height: 1.45,
                color: AppColors.adaptiveTextSecondary(context),
              ),
            ),
          ],
          if (onOpenViewer != null || onQuizMaterial != null) ...[
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 6,
              children: [
                if (onQuizMaterial != null)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: onQuizMaterial,
                    icon: const Icon(Icons.quiz_outlined, size: 14),
                    label: const Text(
                      'Quiz Me on this Document',
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                    ),
                  ),
                if (onOpenViewer != null)
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: onOpenViewer,
                    icon: const Icon(Icons.open_in_new_rounded, size: 14),
                    label: Text(
                      source.pageNumber > 0
                          ? 'Open Page ${source.pageNumber} in PDF Reader'
                          : 'Open Document in Viewer',
                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
