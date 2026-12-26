import 'dart:math' as math;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:study_vault/core/providers/ai_providers.dart';
import 'package:study_vault/core/database/local_db_service.dart';
import 'package:study_vault/core/services/spaced_repetition_service.dart';
import 'package:study_vault/core/services/flashcard_export_service.dart';
import 'package:study_vault/features/ai/presentation/widgets/ai_quick_setup_sheet.dart';
import 'package:study_vault/core/design/design_system.dart';

class FlashcardScreen extends ConsumerStatefulWidget {
  final String topic;
  final String? materialId;
  final List<String>? materialIds;
  final String? subjectId;
  final List<Map<String, String>>? initialCards;
  final bool persistProgress;

  const FlashcardScreen({
    super.key,
    required this.topic,
    this.materialId,
    this.materialIds,
    this.subjectId,
    this.initialCards,
    this.persistProgress = true,
  });

  @override
  ConsumerState<FlashcardScreen> createState() => _FlashcardScreenState();
}

class _FlashcardScreenState extends ConsumerState<FlashcardScreen>
    with SingleTickerProviderStateMixin {
  bool _isFlipped = false;
  int _currentIndex = 0;
  int _masteredCount = 0;
  int _reviewCount = 0;
  bool _isCompleted = false;
  bool _isLoading = true;
  bool _needsAiSetup = false;

  late final AnimationController _flipController;
  late final Animation<double> _flipAnimation;

  List<Map<String, String>> _cards = [];

  @override
  void initState() {
    super.initState();
    _flipController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _flipAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _flipController, curve: Curves.easeInOutCubic),
    );

    if (widget.initialCards != null && widget.initialCards!.isNotEmpty) {
      _cards = List.from(widget.initialCards!);
      _isLoading = false;
    } else {
      _fetchDynamicFlashcards();
    }
  }

  @override
  void dispose() {
    _flipController.dispose();
    super.dispose();
  }

  void _toggleFlip() {
    if (_flipController.isAnimating) return;
    HapticFeedback.lightImpact();
    if (_isFlipped) {
      _flipController.reverse();
      setState(() => _isFlipped = false);
    } else {
      _flipController.forward();
      setState(() => _isFlipped = true);
    }
  }

  Future<void> _fetchDynamicFlashcards() async {
    if (mounted && (_needsAiSetup || !_isLoading)) {
      setState(() {
        _isLoading = true;
        _needsAiSetup = false;
      });
    }
    try {
      final localCards = await LocalDbService.instance.getFlashcards(topic: widget.topic);
      if (localCards.isNotEmpty) {
        if (mounted) {
          setState(() {
            _cards = localCards.map((c) => {
              'id': c['id']?.toString() ?? '',
              'front': c['front']?.toString() ?? '',
              'back': c['back']?.toString() ?? '',
              'topic': c['topic']?.toString() ?? widget.topic,
            }).toList();
            _isLoading = false;
          });
        }
        return;
      }

      final orchestrator = ref.read(aiOrchestratorProvider);
      final generated = await orchestrator.generateFlashcards(
        widget.topic,
        materialId: widget.materialId,
        materialIds: widget.materialIds,
        isStrictGrounded: true,
      );
      final cards = generated
          .map((f) => {
                'front': f.front,
                'back': f.back,
                if (f.sourceReference != null)
                  'source_reference': f.sourceReference!,
              })
          .toList();
      if (cards.isNotEmpty) {
        final now = DateTime.now().toIso8601String();
        User? user;
        try {
          user = Supabase.instance.client.auth.currentUser;
        } catch (_) {}
        final userId = user?.id ?? 'guest';
        final dbCards = cards.asMap().entries.map((entry) {
          final idx = entry.key;
          final c = entry.value;
          final cardId = 'card_${DateTime.now().millisecondsSinceEpoch}_$idx';
          return {
            'id': cardId,
            'user_id': userId,
            'topic': widget.topic,
            'front': c['front'] ?? '',
            'back': c['back'] ?? '',
            'mastery_level': 0,
            'created_at': now,
            'last_reviewed': null,
          };
        }).toList();
        if (widget.persistProgress) {
          await LocalDbService.instance.saveFlashcards(dbCards);
        }
        if (mounted) {
          setState(() {
            _cards = dbCards.map((c) => {
              'id': c['id']?.toString() ?? '',
              'front': c['front']?.toString() ?? '',
              'back': c['back']?.toString() ?? '',
              'topic': c['topic']?.toString() ?? widget.topic,
            }).toList();
            _isLoading = false;
          });
        }
      } else {
        if (mounted) {
          setState(() => _isLoading = false);
        }
      }
    } catch (e) {
      if (mounted) {
        final msg = e.toString();
        setState(() {
          _needsAiSetup = msg.contains('NO_PROVIDER_CONFIGURED') ||
              msg.contains('API key') ||
              msg.contains('not configured');
          _isLoading = false;
        });
      }
    }
  }

  final Map<String, ({int repetitions, double easeFactor, int intervalDays})> _sm2State = {};

  void _rateCard(FlashcardRating rating) {
    HapticFeedback.lightImpact();
    final card = _cards.isNotEmpty && _currentIndex < _cards.length
        ? _cards[_currentIndex]
        : null;
    final cardId = card?['id'];
    final prev = cardId != null ? _sm2State[cardId] : null;
    final result = SpacedRepetitionService.calculateNextReview(
      rating: rating,
      currentRepetitions: prev?.repetitions ??
          int.tryParse(card?['repetitions'] ?? '') ??
          0,
      currentEaseFactor: prev?.easeFactor ??
          double.tryParse(card?['ease_factor'] ?? '') ??
          2.5,
      currentIntervalDays: prev?.intervalDays ??
          int.tryParse(card?['interval_days'] ?? '') ??
          0,
    );

    if (widget.persistProgress) {
      if (cardId != null && cardId.isNotEmpty) {
        _sm2State[cardId] = (
          repetitions: result.repetitions,
          easeFactor: result.easeFactor,
          intervalDays: result.intervalDays,
        );
        LocalDbService.instance.updateFlashcardSm2(
          id: cardId,
          masteryLevel: result.masteryLevel,
          intervalDays: result.intervalDays,
          repetitions: result.repetitions,
          easeFactor: result.easeFactor,
          nextReviewDate: result.nextReviewDate,
        );
      }
      LocalDbService.instance.recordStudyAction('flashcard_review');
    }

    if (rating == FlashcardRating.hard) {
      _reviewCount++;
    } else {
      _masteredCount++;
    }

    _flipController.reset();
    if (_currentIndex < _cards.length - 1) {
      setState(() {
        _currentIndex++;
        _isFlipped = false;
      });
    } else {
      setState(() => _isCompleted = true);
    }
  }

  void _handleHorizontalDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    if (velocity < -200) {
      // Swiped left -> Hard
      _rateCard(FlashcardRating.hard);
    } else if (velocity > 200) {
      // Swiped right -> Easy
      _rateCard(FlashcardRating.easy);
    }
  }

  void _restartDeck() {
    _flipController.reset();
    setState(() {
      _currentIndex = 0;
      _masteredCount = 0;
      _reviewCount = 0;
      _isFlipped = false;
      _isCompleted = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final topicName = widget.topic.isEmpty || widget.topic == 'general' ? 'Core Concepts' : widget.topic;

    if (_isLoading) {
      return AppGlassBackdrop(
        child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppTopBar(title: 'Flashcards • $topicName'),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.style_outlined, size: 36, color: AppColors.primary),
                ),
                const SizedBox(height: 20),
                const Text(
                  "Generating Flashcard Deck...",
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  "Google Gemini is distilling high-yield flashcards for '$topicName'",
                  style: TextStyle(fontSize: 13, color: AppColors.adaptiveTextSecondary(context)),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2)),
              ],
            ),
          ),
        ),
      ),
      );
    }

    if (_isCompleted) {
      final scorePercent = _cards.isNotEmpty ? ((_masteredCount / _cards.length) * 100).toInt() : 0;

      return AppGlassBackdrop(
        child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: const AppTopBar(title: 'Flashcard Results'),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: 120,
                  height: 120,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        width: 120,
                        height: 120,
                        child: CircularProgressIndicator(
                          value: _cards.isNotEmpty ? (_masteredCount / _cards.length) : 0.0,
                          strokeWidth: 8,
                          strokeCap: StrokeCap.round,
                          backgroundColor: AppColors.adaptiveBorder(context),
                          valueColor: const AlwaysStoppedAnimation<Color>(AppColors.emerald),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: AppColors.emerald.withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.emoji_events_rounded, size: 48, color: AppColors.emerald),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  "$scorePercent% Mastered",
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: AppColors.adaptiveTextPrimary(context)),
                ),
                const SizedBox(height: 8),
                Text(
                  "You mastered $_masteredCount of ${_cards.length} flashcards for '$topicName'.",
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.adaptiveTextSecondary(context), fontSize: 14),
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.emerald.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.emerald.withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.check_circle_rounded, size: 16, color: AppColors.emerald),
                          const SizedBox(width: 6),
                          Text("$_masteredCount Mastered", style: const TextStyle(color: AppColors.emerald, fontWeight: FontWeight.bold, fontSize: 12)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.rose.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.rose.withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.refresh_rounded, size: 16, color: AppColors.rose),
                          const SizedBox(width: 6),
                          Text("$_reviewCount Review Needed", style: const TextStyle(color: AppColors.rose, fontWeight: FontWeight.bold, fontSize: 12)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 32),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                        onPressed: _restartDeck,
                        icon: const Icon(Icons.replay),
                        label: const Text("Study Again"),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                        onPressed: () => context.push('/study/quiz/${Uri.encodeComponent(topicName)}'),
                        icon: const Icon(Icons.quiz),
                        label: const Text("Take Quiz"),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: () => context.go('/home'),
                  child: const Text("Return to Dashboard"),
                ),
              ],
            ),
          ),
        ),
      ),
      );
    }

    if (_cards.isEmpty) {
      final hasMaterialScope = widget.materialId != null ||
          (widget.materialIds?.isNotEmpty ?? false);
      return AppGlassBackdrop(
        child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppTopBar(title: 'Flashcards • $topicName'),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.style_outlined, size: 48, color: AppColors.adaptiveTextMuted(context)),
                const SizedBox(height: 16),
                Text(
                  "No grounded flashcards available",
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: AppColors.adaptiveTextPrimary(context),
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  _needsAiSetup
                      ? "Configure Gemini, Claude, or Ollama on your LAN to generate grounded flashcards from your materials."
                      : hasMaterialScope
                          ? "I couldn't find enough indexed content in your selected study materials to build grounded flashcards. Ensure the document is indexed or upload relevant notes."
                          : "Please select or upload study materials to generate grounded flashcards.",
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.adaptiveTextSecondary(context),
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                if (_needsAiSetup)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: CupertinoButton.filled(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                      onPressed: () async {
                        final ok = await AiQuickSetupSheet.show(context);
                        if (ok && mounted) _fetchDynamicFlashcards();
                      },
                      child: const Text('Configure AI Provider'),
                    ),
                  ),
                ElevatedButton(onPressed: _fetchDynamicFlashcards, child: const Text("Retry")),
              ],
            ),
          ),
        ),
      ),
      );
    }

    final card = _cards[_currentIndex];
    final progress = (_currentIndex + 1) / _cards.length;

    return AppGlassBackdrop(
      child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppTopBar(
        title: 'Flashcards • $topicName',
        actions: [
          IconButton(
            key: const ValueKey('export_flashcards_button'),
            icon: const Icon(Icons.ios_share_rounded),
            tooltip: 'Export Deck (Anki / Quizlet / Markdown)',
            onPressed: () {
              FlashcardExportService.showExportDialog(
                context,
                topic: topicName,
                cards: _cards,
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Restart Deck',
            onPressed: _restartDeck,
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
        child: Column(
          children: [
            // Progress Bar & Counts
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "Card ${_currentIndex + 1} of ${_cards.length}",
                  style: AppTypography.caption.tabular.copyWith(
                    fontWeight: FontWeight.bold,
                    color: AppColors.adaptiveTextSecondary(context),
                  ),
                ),
                Row(
                  children: [
                    const Icon(Icons.check_circle_rounded, size: 16, color: AppColors.emerald),
                    const SizedBox(width: 4),
                    Text("$_masteredCount", style: AppTypography.caption.tabular.copyWith(color: AppColors.emerald, fontWeight: FontWeight.bold)),
                    const SizedBox(width: 12),
                    const Icon(Icons.cancel_rounded, size: 16, color: AppColors.rose),
                    const SizedBox(width: 4),
                    Text("$_reviewCount", style: AppTypography.caption.tabular.copyWith(color: AppColors.rose, fontWeight: FontWeight.bold)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 6,
                backgroundColor: AppColors.adaptiveBorder(context),
                valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
              ),
            ),
            const SizedBox(height: 24),

            // 3D Perspective Flashcard Interactive Box
            Expanded(
              child: GestureDetector(
                onTap: _toggleFlip,
                onHorizontalDragEnd: _handleHorizontalDragEnd,
                child: AnimatedBuilder(
                  animation: _flipAnimation,
                  builder: (context, child) {
                    final angle = _flipAnimation.value * math.pi;
                    final isUnder = angle > math.pi / 2;

                    return Transform(
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, 0.001)
                        ..rotateY(angle),
                      alignment: Alignment.center,
                      child: isUnder
                          ? Transform(
                              transform: Matrix4.identity()..rotateY(math.pi),
                              alignment: Alignment.center,
                              child: _buildCardSide(
                                context,
                                title: 'ANSWER / DEFINITION',
                                content: card['back'] ?? '',
                                hint: 'Tap to see question • Swipe ← Hard | Easy →',
                                isAnswer: true,
                              ),
                            )
                          : _buildCardSide(
                              context,
                              title: 'QUESTION / TERM',
                              content: card['front'] ?? '',
                              hint: 'Tap to reveal answer • Swipe ← Hard | Easy →',
                              isAnswer: false,
                            ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Spaced Repetition 3-Tier Action Buttons
            Row(
              children: [
                // Hard (1d)
                Expanded(
                  child: OutlinedButton(
                    key: const ValueKey('flashcard_hard_button'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.rose,
                      side: const BorderSide(color: AppColors.rose),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: () => _rateCard(FlashcardRating.hard),
                    child: const Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text("Hard", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        SizedBox(height: 2),
                        Text("1d", style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // Good (3d)
                Expanded(
                  child: OutlinedButton(
                    key: const ValueKey('flashcard_good_button'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.amber,
                      side: const BorderSide(color: AppColors.amber),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: () => _rateCard(FlashcardRating.good),
                    child: const Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text("Good", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        SizedBox(height: 2),
                        Text("3d", style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // Easy / I Knew It! (7d)
                Expanded(
                  child: ElevatedButton(
                    key: const ValueKey('flashcard_easy_button'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.emerald,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: () => _rateCard(FlashcardRating.easy),
                    child: const Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text("I Knew It!", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        SizedBox(height: 2),
                        Text("Easy (7d)", style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
      ),
    );
  }

  Widget _buildCardSide(
    BuildContext context, {
    required String title,
    required String content,
    required String hint,
    required bool isAnswer,
  }) {
    final isDark = AppColors.isDark(context);
    final gradientColors = isDark
        ? (isAnswer
            ? const [Color(0xFF161F2E), Color(0xFF0F141C)]
            : const [Color(0xFF1E212B), Color(0xFF141720)])
        : (isAnswer
            ? const [Color(0xFFF0FDFA), Color(0xFFFFFFFF)]
            : const [Color(0xFFFFFFFF), Color(0xFFF5F6FA)]);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradientColors,
        ),
        borderRadius: AppRadius.card,
        border: Border.all(
          color: isAnswer
              ? AppColors.fileImage.withValues(alpha: 0.5)
              : AppColors.primaryLight.withValues(alpha: 0.4),
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark ? const Color(0x40000000) : const Color(0x14000000),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: (isAnswer ? AppColors.fileImage : AppColors.primary).withValues(alpha: 0.15),
                  borderRadius: AppRadius.chip,
                ),
                child: Text(
                  title,
                  style: TextStyle(
                    color: isAnswer
                        ? (isDark ? AppColors.fileImage : AppColors.primaryDark)
                        : (isDark ? AppColors.primaryLight : AppColors.primary),
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.swipe_rounded,
                    color: (isAnswer ? AppColors.fileImage : AppColors.primaryLight).withValues(alpha: 0.45),
                    size: 16,
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.touch_app_rounded,
                    color: isAnswer
                        ? AppColors.fileImage.withValues(alpha: 0.6)
                        : AppColors.primaryLight.withValues(alpha: 0.6),
                    size: 18,
                  ),
                ],
              ),
            ],
          ),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    content,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: isAnswer ? 18 : 22,
                      fontWeight: FontWeight.w700,
                      color: AppColors.adaptiveTextPrimary(context),
                      height: 1.45,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.adaptiveSurfaceSecondary(context).withValues(alpha: isDark ? 0.5 : 0.7),
              borderRadius: AppRadius.chip,
            ),
            child: Text(
              hint,
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.adaptiveTextMuted(context), fontSize: 11, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}
