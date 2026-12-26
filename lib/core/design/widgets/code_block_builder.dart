import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import '../tokens/tokens.dart';

/// Lightweight syntax highlighter for `flutter_markdown_plus` fenced code blocks
/// without requiring additional third-party dependencies.
class StudyVaultSyntaxHighlighter extends SyntaxHighlighter {
  final BuildContext context;

  StudyVaultSyntaxHighlighter(this.context);

  @override
  TextSpan format(String source) {
    final isDark = AppColors.isDark(context);
    final baseColor = isDark ? const Color(0xFFE4E4E7) : const Color(0xFF1E293B);
    final keywordColor = isDark ? const Color(0xFFC084FC) : const Color(0xFF7C3AED);
    final stringColor = isDark ? const Color(0xFF34D399) : const Color(0xFF059669);
    final commentColor = isDark ? const Color(0xFF71717A) : const Color(0xFF64748B);
    final numberColor = isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706);

    final tokenPattern = RegExp(
      r'''(\/\/[^\n]*|#[^\n]*|"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|\b(?:class|final|const|var|void|int|double|bool|String|Future|Stream|async|await|return|if|else|for|while|switch|case|import|def|function|let|public|private|static|struct|enum|try|catch|throw|new)\b|\b\d+(?:\.\d+)?\b)''',
    );

    final spans = <TextSpan>[];
    int lastEnd = 0;

    for (final match in tokenPattern.allMatches(source)) {
      if (match.start > lastEnd) {
        spans.add(TextSpan(
          text: source.substring(lastEnd, match.start),
          style: TextStyle(color: baseColor),
        ));
      }

      final token = match.group(0)!;
      Color color = keywordColor;
      if (token.startsWith('//') || token.startsWith('#')) {
        color = commentColor;
      } else if (token.startsWith('"') || token.startsWith("'")) {
        color = stringColor;
      } else if (RegExp(r'^\d').hasMatch(token)) {
        color = numberColor;
      }

      spans.add(TextSpan(
        text: token,
        style: TextStyle(color: color),
      ));
      lastEnd = match.end;
    }

    if (lastEnd < source.length) {
      spans.add(TextSpan(
        text: source.substring(lastEnd),
        style: TextStyle(color: baseColor),
      ));
    }

    return TextSpan(
      style: const TextStyle(
        fontFamily: 'monospace',
        fontSize: 13,
        height: 1.45,
      ),
      children: spans,
    );
  }
}

/// Converts common inline/display LaTeX expressions ($...$, $$...$$) into clean,
/// readable Unicode mathematical notation inside Markdown without adding external dependencies.
class MathMarkdownPreprocessor {
  static const Map<String, String> _symbols = {
    r'\alpha': 'α',
    r'\beta': 'β',
    r'\gamma': 'γ',
    r'\delta': 'δ',
    r'\Delta': 'Δ',
    r'\epsilon': 'ε',
    r'\theta': 'θ',
    r'\Theta': 'Θ',
    r'\lambda': 'λ',
    r'\mu': 'μ',
    r'\pi': 'π',
    r'\sigma': 'σ',
    r'\Sigma': 'Σ',
    r'\phi': 'φ',
    r'\omega': 'ω',
    r'\Omega': 'Ω',
    r'\sum': '∑',
    r'\prod': '∏',
    r'\int': '∫',
    r'\infty': '∞',
    r'\approx': '≈',
    r'\neq': '≠',
    r'\leq': '≤',
    r'\geq': '≥',
    r'\times': '×',
    r'\cdot': '·',
    r'\div': '÷',
    r'\pm': '±',
    r'\sqrt': '√',
    r'\to': '→',
    r'\rightarrow': '→',
    r'\leftarrow': '←',
    r'\Rightarrow': '⇒',
    r'\in': '∈',
    r'\notin': '∉',
    r'\forall': '∀',
    r'\exists': '∃',
    r'\subseteq': '⊆',
    r'\cup': '∪',
    r'\cap': '∩',
  };

  static String format(String markdown) {
    if (!markdown.contains(r'$') && !markdown.contains(r'\')) {
      return markdown;
    }

    // Format display math $$ ... $$ as indented quote/formula blocks
    var result = markdown.replaceAllMapped(
      RegExp(r'\$\$([\s\S]*?)\$\$'),
      (m) => '\n> `${_convertLatex(m.group(1) ?? '')}`\n',
    );

    // Format inline math $ ... $ cleanly
    result = result.replaceAllMapped(
      RegExp(r'(?<!\$)\$(?!\$)([^$\n]+?)(?<!\$)\$(?!\$)'),
      (m) => '`${_convertLatex(m.group(1) ?? '')}`',
    );

    return result;
  }

  static String _convertLatex(String raw) {
    var s = raw.trim();
    s = s.replaceAllMapped(
      RegExp(r'\\frac\{([^{}]+)\}\{([^{}]+)\}'),
      (m) => '(${m.group(1)})/(${m.group(2)})',
    );
    _symbols.forEach((k, v) {
      s = s.replaceAll(k, v);
    });
    s = s
        .replaceAll('^2', '²')
        .replaceAll('^3', '³')
        .replaceAll('^n', 'ⁿ')
        .replaceAll('^{2}', '²')
        .replaceAll('^{3}', '³')
        .replaceAll('_{i}', 'ᵢ')
        .replaceAll('_i', 'ᵢ')
        .replaceAll(r'\left', '')
        .replaceAll(r'\right', '')
        .replaceAll(r'\,', ' ')
        .replaceAll(r'\ ', ' ');
    return s.trim();
  }
}
