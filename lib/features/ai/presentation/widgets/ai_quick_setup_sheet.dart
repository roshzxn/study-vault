import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:study_vault/core/ai/ai_config.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/widgets.dart';

/// Fast iOS-style bottom sheet allowing scholars to configure a Gemini,
/// Claude, or LAN Ollama AI provider directly from AI Chat or Study Tools.
class AiQuickSetupSheet extends StatefulWidget {
  const AiQuickSetupSheet({super.key});

  static Future<bool> show(BuildContext context) async {
    final result = await AppBottomSheet.show<bool>(
      context: context,
      title: 'Connect AI Provider',
      child: const AiQuickSetupSheet(),
    );
    return result == true;
  }

  @override
  State<AiQuickSetupSheet> createState() => _AiQuickSetupSheetState();
}

class _AiQuickSetupSheetState extends State<AiQuickSetupSheet> {
  String _provider = 'gemini'; // 'gemini' | 'claude' | 'ollama'
  final _keyController = TextEditingController();
  final _ollamaController = TextEditingController();
  bool _obscure = true;
  bool _isSaving = false;
  String? _statusText;
  bool _isError = false;

  @override
  void initState() {
    super.initState();
    _loadCurrent();
  }

  Future<void> _loadCurrent() async {
    final geminiKey = await AiConfig.getApiKey();
    final ollama = await AiConfig.getOllamaEndpoint();
    if (!mounted) return;
    setState(() {
      _keyController.text = geminiKey;
      _ollamaController.text = ollama;
    });
  }

  @override
  void dispose() {
    _keyController.dispose();
    _ollamaController.dispose();
    super.dispose();
  }

  Future<void> _switchTab(String next) async {
    setState(() {
      _provider = next;
      _statusText = null;
      _isError = false;
    });
    if (next == 'gemini') {
      _keyController.text = await AiConfig.getApiKey();
    } else if (next == 'claude') {
      _keyController.text = await AiConfig.getClaudeApiKey();
    } else {
      _ollamaController.text = await AiConfig.getOllamaEndpoint();
    }
  }

  Future<void> _saveAndClose() async {
    setState(() {
      _isSaving = true;
      _statusText = null;
      _isError = false;
    });

    try {
      if (_provider == 'gemini') {
        final key = _keyController.text.trim();
        await AiConfig.setApiKey(key);
        if (key.isEmpty) {
          setState(() {
            _statusText = 'Enter a valid Gemini API key.';
            _isError = true;
            _isSaving = false;
          });
          return;
        }
      } else if (_provider == 'claude') {
        final key = _keyController.text.trim();
        await AiConfig.setClaudeApiKey(key);
        if (key.isEmpty) {
          setState(() {
            _statusText = 'Enter a valid Anthropic Claude API key.';
            _isError = true;
            _isSaving = false;
          });
          return;
        }
      } else {
        final endpoint = _ollamaController.text.trim();
        await AiConfig.setOllamaEndpoint(endpoint);
        final testResult = await AiConfig.testOllamaConnection(endpoint);
        if (!testResult.isConnected) {
          if (mounted) {
            setState(() {
              _statusText = testResult.message;
              _isError = true;
              _isSaving = false;
            });
          }
          return;
        }
        await AiConfig.setSelectedModel(AiConfig.ollamaLocal);
      }

      HapticFeedback.mediumImpact();
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _statusText = 'Could not save provider settings: $e';
          _isError = true;
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final textSecondary = AppColors.adaptiveTextSecondary(context);
    final isDark = AppColors.isDark(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Study Vault answers strictly from your uploaded materials using your own Gemini, Claude, or local LAN Ollama model.',
          style: AppTypography.bodySmall.copyWith(
            color: textSecondary,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 14),
        AppSegmentedControl.fromLabels<String>(
          groupValue: _provider,
          labels: const {
            'gemini': 'Gemini',
            'claude': 'Claude',
            'ollama': 'Ollama LAN',
          },
          onValueChanged: (val) {
            if (val != null) _switchTab(val);
          },
        ),
        const SizedBox(height: 16),
        if (_provider != 'ollama')
          TextField(
            controller: _keyController,
            obscureText: _obscure,
            style: TextStyle(
              color: AppColors.adaptiveTextPrimary(context),
              fontSize: 14,
            ),
            decoration: InputDecoration(
              labelText: _provider == 'gemini'
                  ? 'Gemini API Key (AIza...)'
                  : 'Claude API Key (sk-ant-...)',
              hintText: _provider == 'gemini' ? 'Paste AIza... key' : 'Paste sk-ant-... key',
              prefixIcon: Icon(
                CupertinoIcons.lock,
                size: 18,
                color: isDark ? AppColors.primaryLight : AppColors.primary,
              ),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscure ? CupertinoIcons.eye : CupertinoIcons.eye_slash,
                  size: 18,
                ),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
          )
        else
          TextField(
            controller: _ollamaController,
            style: TextStyle(
              color: AppColors.adaptiveTextPrimary(context),
              fontSize: 14,
            ),
            decoration: InputDecoration(
              labelText: 'Ollama Server URL',
              hintText: 'http://192.168.1.50:11434',
              prefixIcon: Icon(
                CupertinoIcons.wifi,
                size: 18,
                color: isDark ? AppColors.primaryLight : AppColors.primary,
              ),
            ),
          ),
        if (_statusText != null) ...[
          const SizedBox(height: 10),
          Text(
            _statusText!,
            style: AppTypography.caption.copyWith(
              color: _isError ? AppColors.destructiveLight : AppColors.studyModeAccent,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
        const SizedBox(height: 18),
        CupertinoButton(
          color: AppColors.primary,
          borderRadius: AppRadius.button,
          padding: const EdgeInsets.symmetric(vertical: 13),
          onPressed: _isSaving ? null : _saveAndClose,
          child: _isSaving
              ? const CupertinoActivityIndicator(color: CupertinoColors.white)
              : Text(
                  _provider == 'ollama' ? 'Test & Connect Ollama' : 'Save & Activate',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                    color: Colors.white,
                  ),
                ),
        ),
        const SizedBox(height: 8),
        Center(
          child: TextButton(
            onPressed: () {
              Navigator.of(context).pop(false);
              context.push('/ai/settings');
            },
            child: Text(
              'Open Full AI & Research Settings',
              style: AppTypography.caption.copyWith(
                color: isDark ? AppColors.primaryLight : AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
