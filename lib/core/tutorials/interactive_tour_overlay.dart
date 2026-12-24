import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:study_vault/core/design/theme/app_personalization_provider.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'interactive_tour_controller.dart';

/// Live spotlight overlay that highlights the real underlying UI control,
/// passes taps straight through to operate it, and shows a compact 1-line
/// action pill with `Skip`, `Skip All`, and `Next` / `Done`.
class InteractiveTourOverlay extends ConsumerStatefulWidget {
  final Widget child;
  final void Function(String route) onNavigate;

  const InteractiveTourOverlay({
    super.key,
    required this.child,
    required this.onNavigate,
  });

  @override
  ConsumerState<InteractiveTourOverlay> createState() =>
      _InteractiveTourOverlayState();
}

class _InteractiveTourOverlayState extends ConsumerState<InteractiveTourOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  Rect? _targetRect;
  Timer? _measureTimer;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _measureTimer?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  void _scheduleMeasure(GlobalKey? key) {
    _measureTimer?.cancel();
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureTarget(key));
    _measureTimer = Timer(const Duration(milliseconds: 220), () {
      if (mounted) _measureTarget(key);
    });
  }

  void _measureTarget(GlobalKey? key) {
    if (!mounted) return;
    if (key == null) {
      if (_targetRect != null) setState(() => _targetRect = null);
      return;
    }
    final ctx = key.currentContext;
    if (ctx == null) {
      if (_targetRect != null) setState(() => _targetRect = null);
      return;
    }
    final renderBox = ctx.findRenderObject() as RenderBox?;
    if (renderBox == null || !renderBox.hasSize) {
      if (_targetRect != null) setState(() => _targetRect = null);
      return;
    }
    final topLeft = renderBox.localToGlobal(Offset.zero);
    final rawRect = topLeft & renderBox.size;
    final inflated = rawRect.inflate(6);
    if (_targetRect != inflated) {
      setState(() => _targetRect = inflated);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tourState = ref.watch(interactiveTourProvider);
    final step = tourState.currentStep;

    if (tourState.isActive && step != null) {
      _scheduleMeasure(step.targetKey);
    } else if (_targetRect != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _targetRect != null) {
          setState(() => _targetRect = null);
        }
      });
    }

    return Stack(
      children: [
        widget.child,
        if (tourState.isActive && step != null)
          _buildSpotlightLayer(context, tourState, step),
      ],
    );
  }

  Widget _buildSpotlightLayer(
    BuildContext context,
    InteractiveTourState tourState,
    OperatedTourStep step,
  ) {
    final size = MediaQuery.sizeOf(context);
    final rect = _targetRect;
    final accent = PersonalizationScope.of(context).accent;
    final adaptiveAccent = accent.adaptive(context);
    final total = tourState.steps.length;
    final isLast = tourState.stepIndex + 1 >= total;
    final notifier = ref.read(interactiveTourProvider.notifier);

    // Smart tooltip placement: never overlap the highlighted control
    final placeAbove = rect != null && rect.center.dy > size.height * 0.58;
    final topPos = rect == null
        ? size.height * 0.40
        : (placeAbove ? (rect.top - 106).clamp(52.0, size.height - 140.0) : (rect.bottom + 14).clamp(52.0, size.height - 140.0));

    final barrierColor = Colors.black.withValues(alpha: 0.62);

    return Positioned.fill(
      child: Stack(
        children: [
          // 4 translucent barrier rectangles around the cutout hole so taps
          // inside `rect` pass 100% natively straight through to the real control!
          if (rect != null) ...[
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: rect.top.clamp(0.0, size.height),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => notifier.nextStep(navigate: widget.onNavigate),
                child: ColoredBox(color: barrierColor),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: rect.bottom.clamp(0.0, size.height),
              bottom: 0,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => notifier.nextStep(navigate: widget.onNavigate),
                child: ColoredBox(color: barrierColor),
              ),
            ),
            Positioned(
              left: 0,
              width: rect.left.clamp(0.0, size.width),
              top: rect.top.clamp(0.0, size.height),
              height: rect.height.clamp(0.0, size.height),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => notifier.nextStep(navigate: widget.onNavigate),
                child: ColoredBox(color: barrierColor),
              ),
            ),
            Positioned(
              left: rect.right.clamp(0.0, size.width),
              right: 0,
              top: rect.top.clamp(0.0, size.height),
              height: rect.height.clamp(0.0, size.height),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => notifier.nextStep(navigate: widget.onNavigate),
                child: ColoredBox(color: barrierColor),
              ),
            ),
            // Pulsing highlight ring around real control
            Positioned.fromRect(
              rect: rect,
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _pulseController,
                  builder: (_, _) {
                    final v = _pulseController.value;
                    return Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: adaptiveAccent.withValues(alpha: 0.55 + v * 0.45),
                          width: 2.0 + v * 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: accent.primary.withValues(alpha: 0.25 + v * 0.25),
                            blurRadius: 12 + v * 8,
                            spreadRadius: v * 2,
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
            // Non-blocking listener inside the hole: real button tap fires AND tour advances
            if (step.advanceOnTargetTap)
              Positioned.fromRect(
                rect: rect,
                child: Listener(
                  behavior: HitTestBehavior.translucent,
                  onPointerUp: (_) {
                    Future<void>.delayed(const Duration(milliseconds: 140), () {
                      if (mounted &&
                          ref.read(interactiveTourProvider).activeTour ==
                              tourState.activeTour &&
                          ref.read(interactiveTourProvider).stepIndex ==
                              tourState.stepIndex) {
                        notifier.nextStep(navigate: widget.onNavigate);
                      }
                    });
                  },
                  child: const SizedBox.expand(),
                ),
              ),
          ] else
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => notifier.nextStep(navigate: widget.onNavigate),
                child: ColoredBox(color: barrierColor),
              ),
            ),

          // Compact 1-line operated coach pill (zero text walls!)
          Positioned(
            left: 16,
            right: 16,
            top: topPos,
            child: Material(
              color: Colors.transparent,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xF0151A26),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: adaptiveAccent.withValues(alpha: 0.55),
                        width: 1.0,
                      ),
                      boxShadow: AppElevation.bottomSheet,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: accent.primary.withValues(alpha: 0.22),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '${tourState.stepIndex + 1}/$total',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: adaptiveAccent,
                                ),
                              ),
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Text(
                                step.prompt,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                  height: 1.25,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            TextButton(
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                minimumSize: const Size(0, 28),
                                padding: const EdgeInsets.symmetric(horizontal: 8),
                                foregroundColor: Colors.white70,
                              ),
                              onPressed: notifier.skipTour,
                              child: const Text('Skip', style: TextStyle(fontSize: 12)),
                            ),
                            TextButton(
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                minimumSize: const Size(0, 28),
                                padding: const EdgeInsets.symmetric(horizontal: 8),
                                foregroundColor: Colors.white54,
                              ),
                              onPressed: notifier.skipAll,
                              child: const Text('Skip All', style: TextStyle(fontSize: 12)),
                            ),
                            const Spacer(),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                minimumSize: const Size(0, 30),
                                padding: const EdgeInsets.symmetric(horizontal: 14),
                                backgroundColor: accent.primary,
                                foregroundColor: Colors.white,
                                shape: const StadiumBorder(),
                              ),
                              onPressed: () =>
                                  notifier.nextStep(navigate: widget.onNavigate),
                              child: Text(
                                isLast ? 'Done' : 'Next',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
