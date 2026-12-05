import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../tokens/tokens.dart';
import 'app_button.dart';

/// Clean iOS-inspired modal dialog + native [CupertinoAlertDialog] confirmation helper.
class AppModal extends StatelessWidget {
  final String title;
  final String? message;
  final Widget? content;
  final String? confirmText;
  final VoidCallback? onConfirm;
  final String cancelText;
  final VoidCallback? onCancel;
  final bool isDestructive;
  final bool isConfirmLoading;
  final IconData? icon;

  const AppModal({
    super.key,
    required this.title,
    this.message,
    this.content,
    this.confirmText = 'Confirm',
    this.onConfirm,
    this.cancelText = 'Cancel',
    this.onCancel,
    this.isDestructive = false,
    this.isConfirmLoading = false,
    this.icon,
  });

  /// Native iOS [CupertinoAlertDialog] confirmation prompt.
  static Future<bool> confirmCupertino({
    required BuildContext context,
    required String title,
    String? message,
    String confirmText = 'Confirm',
    String cancelText = 'Cancel',
    bool isDestructive = false,
  }) async {
    final result = await showCupertinoDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => CupertinoAlertDialog(
        title: Text(title),
        content: message != null
            ? Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(message),
              )
            : null,
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(cancelText),
          ),
          CupertinoDialogAction(
            isDestructiveAction: isDestructive,
            isDefaultAction: !isDestructive,
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(confirmText),
          ),
        ],
      ),
    );
    return result == true;
  }

  static Future<T?> show<T>({
    required BuildContext context,
    required String title,
    String? message,
    Widget? content,
    String? confirmText,
    VoidCallback? onConfirm,
    String cancelText = 'Cancel',
    VoidCallback? onCancel,
    bool isDestructive = false,
    IconData? icon,
  }) {
    return showDialog<T>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.65),
      builder: (ctx) => AppModal(
        title: title,
        message: message,
        content: content,
        confirmText: confirmText,
        onConfirm: onConfirm,
        cancelText: cancelText,
        onCancel: onCancel ?? () => Navigator.of(ctx).pop(),
        isDestructive: isDestructive,
        icon: icon,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 25, sigmaY: 25),
          child: Container(
            decoration: BoxDecoration(
              color: isDark ? const Color(0xF21C1C1E) : const Color(0xFAFFFFFF),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.12)
                    : AppColors.lightBorder,
                width: 0.5,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x66000000),
                  blurRadius: 30,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppDimensions.dialogMaxWidth),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
              if (icon != null) ...[
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: isDestructive
                        ? AppColors.destructiveSubtle
                        : AppColors.adaptiveSurfaceSecondary(context),
                    borderRadius: AppRadius.brMd,
                    border: Border.all(
                      color: isDestructive
                          ? AppColors.destructive.withValues(alpha: 0.3)
                          : AppColors.adaptiveBorder(context),
                      width: AppBorders.hairlineWidth,
                    ),
                  ),
                  child: Icon(
                    icon,
                    size: AppIcons.md,
                    color: isDestructive
                        ? AppColors.destructiveLight
                        : AppColors.primaryLight,
                  ),
                ),
                AppSpacing.v16,
              ],
              Text(
                title,
                style: AppTypography.title.copyWith(
                  color: AppColors.adaptiveTextPrimary(context),
                ),
              ),
              if (message != null) ...[
                AppSpacing.v8,
                Text(
                  message!,
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.adaptiveTextSecondary(context),
                  ),
                ),
              ],
              if (content != null) ...[
                AppSpacing.v16,
                content!,
              ],
              AppSpacing.v24,
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  AppButton.tertiary(
                    text: cancelText,
                    onPressed: onCancel ?? () => Navigator.of(context).pop(),
                    size: AppButtonSize.md,
                  ),
                  if (confirmText != null && onConfirm != null) ...[
                    AppSpacing.h12,
                    isDestructive
                        ? AppButton.destructive(
                            text: confirmText!,
                            onPressed: onConfirm,
                            size: AppButtonSize.md,
                            isLoading: isConfirmLoading,
                          )
                        : AppButton.primary(
                            text: confirmText!,
                            onPressed: onConfirm,
                            size: AppButtonSize.md,
                            isLoading: isConfirmLoading,
                          ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  ),
),
);
  }
}
