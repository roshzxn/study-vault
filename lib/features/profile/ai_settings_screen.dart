import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:study_vault/core/ai/ai_config.dart';
import 'package:study_vault/core/design/tokens/tokens.dart';
import 'package:study_vault/core/design/widgets/widgets.dart';

/// Comprehensive AI Intelligence, Research Rigor & Privacy Settings Screen.
/// Manages model selection (Gemini & Claude), API credentials, key acquisition guides,
/// academic research depth, temperature determinism, Socratic hinting, and device optimization.
class AiSettingsScreen extends ConsumerStatefulWidget {
  const AiSettingsScreen({super.key});

  @override
  ConsumerState<AiSettingsScreen> createState() => _AiSettingsScreenState();
}

class _AiSettingsScreenState extends ConsumerState<AiSettingsScreen> {
  final _apiKeyController = TextEditingController();
  final _claudeKeyController = TextEditingController();
  final _ollamaEndpointController = TextEditingController();
  final _ollamaModelController = TextEditingController();
  final _openSourceCloudKeyController = TextEditingController();
  bool _isAiEnabled = true;
  bool _isVaultContextEnabled = true;
  String _selectedModel = AiConfig.primaryModel;
  bool _obscureKey = true;
  bool _obscureClaudeKey = true;
  bool _obscureCloudKey = true;
  bool _isTestingKey = false;
  bool _isTestingOllama = false;
  bool _keyValidated = false;
  bool _claudeKeySaved = false;
  bool _openSourceCloudKeySaved = false;
  bool _ollamaConnected = false;
  String _ollamaStatusMessage = '';
  bool _isLoading = true;

  // Professional Research & Academic Rigor State
  String _researchDepth = 'balanced';
  double _temperature = 0.4;
  String _academicLevel = 'undergraduate';
  bool _citationFootnotes = true;
  bool _socraticMode = true;
  String _tokenBudget = 'standard';
  bool _batterySaver = false;
  bool _streamResponses = true;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    setState(() => _isLoading = true);
    final key = await AiConfig.getApiKey();
    final claudeKey = await AiConfig.getClaudeApiKey();
    final ollamaEndpoint = await AiConfig.getOllamaEndpoint();
    final ollamaModel = await AiConfig.getOllamaSelectedModel();
    final openSourceCloudKey = await AiConfig.getOpenSourceCloudApiKey();
    final model = await AiConfig.getSelectedModel();
    final enabled = await AiConfig.isAiEnabled();
    final vaultContext = await AiConfig.isVaultContextEnabled();

    // Research options
    final depth = await AiConfig.getResearchDepth();
    final temp = await AiConfig.getTemperature();
    final level = await AiConfig.getAcademicLevel();
    final citations = await AiConfig.isCitationFootnotesEnabled();
    final socratic = await AiConfig.isSocraticModeEnabled();
    final budget = await AiConfig.getTokenBudget();
    final batterySaver = await AiConfig.isBatterySaverEnabled();
    final streamResponses = await AiConfig.isStreamResponsesEnabled();

    if (mounted) {
      setState(() {
        _apiKeyController.text = key;
        _claudeKeyController.text = claudeKey;
        _ollamaEndpointController.text = ollamaEndpoint;
        _ollamaModelController.text = ollamaModel;
        _openSourceCloudKeyController.text = openSourceCloudKey;
        _selectedModel = model;
        _isAiEnabled = enabled;
        _isVaultContextEnabled = vaultContext;
        _keyValidated = key.isNotEmpty;
        _claudeKeySaved = claudeKey.isNotEmpty;
        _openSourceCloudKeySaved = openSourceCloudKey.isNotEmpty;

        _researchDepth = depth;
        _temperature = temp;
        _academicLevel = level;
        _citationFootnotes = citations;
        _socraticMode = socratic;
        _tokenBudget = budget;
        _batterySaver = batterySaver;
        _streamResponses = streamResponses;

        _isLoading = false;
      });
    }
  }

  Future<void> _saveAiEnabled(bool val) async {
    setState(() => _isAiEnabled = val);
    await AiConfig.setAiEnabled(val);
  }

  Future<void> _saveVaultContext(bool val) async {
    setState(() => _isVaultContextEnabled = val);
    await AiConfig.setVaultContextEnabled(val);
  }

  Future<void> _saveResearchDepth(String depth) async {
    setState(() => _researchDepth = depth);
    await AiConfig.setResearchDepth(depth);
  }

  Future<void> _saveTemperature(double temp) async {
    setState(() => _temperature = temp);
    await AiConfig.setTemperature(temp);
  }

  Future<void> _saveAcademicLevel(String level) async {
    setState(() => _academicLevel = level);
    await AiConfig.setAcademicLevel(level);
  }

  Future<void> _saveCitationFootnotes(bool val) async {
    setState(() => _citationFootnotes = val);
    await AiConfig.setCitationFootnotesEnabled(val);
  }

  Future<void> _saveSocraticMode(bool val) async {
    setState(() => _socraticMode = val);
    await AiConfig.setSocraticModeEnabled(val);
  }

  Future<void> _saveTokenBudget(String budget) async {
    setState(() => _tokenBudget = budget);
    await AiConfig.setTokenBudget(budget);
  }

  Future<void> _saveBatterySaver(bool val) async {
    setState(() => _batterySaver = val);
    await AiConfig.setBatterySaverEnabled(val);
  }

  Future<void> _saveStreamResponses(bool val) async {
    setState(() => _streamResponses = val);
    await AiConfig.setStreamResponsesEnabled(val);
  }

  Future<void> _saveAndTestApiKey() async {
    final key = _apiKeyController.text.trim();
    if (key.isEmpty) {
      await AiConfig.setApiKey('');
      if (mounted) {
        setState(() => _keyValidated = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gemini API key removed. Running in offline/fallback mode.')),
        );
      }
      return;
    }

    setState(() => _isTestingKey = true);
    final isValid = await AiConfig.validateApiKey(key);
    await AiConfig.setApiKey(key);
    await AiConfig.setSelectedModel(_selectedModel);

    if (mounted) {
      setState(() {
        _isTestingKey = false;
        _keyValidated = isValid;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isValid
              ? 'Connected to Google Gemini successfully ($_selectedModel)!'
              : 'Key saved, but verification failed. Please verify API Studio permissions.'),
          backgroundColor: isValid ? AppColors.emerald : AppColors.amber,
        ),
      );
    }
  }

  Future<void> _saveClaudeApiKey() async {
    final key = _claudeKeyController.text.trim();
    await AiConfig.setClaudeApiKey(key);
    if (mounted) {
      setState(() => _claudeKeySaved = key.isNotEmpty);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(key.isNotEmpty
              ? 'Anthropic Claude API key saved securely on device!'
              : 'Claude API key cleared.'),
          backgroundColor: key.isNotEmpty ? AppColors.emerald : AppColors.amber,
        ),
      );
    }
  }

  Future<void> _saveOllamaSettings() async {
    final endpoint = _ollamaEndpointController.text.trim();
    final model = _ollamaModelController.text.trim();
    await AiConfig.setOllamaEndpoint(endpoint.isNotEmpty ? endpoint : AiConfig.defaultOllamaEndpoint);
    await AiConfig.setOllamaSelectedModel(model.isNotEmpty ? model : AiConfig.defaultOllamaModel);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ollama local node settings saved!'),
          backgroundColor: AppColors.emerald,
        ),
      );
    }
  }

  Future<void> _testOllamaNode() async {
    final endpoint = _ollamaEndpointController.text.trim();
    if (endpoint.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter an Ollama node endpoint URL.')),
      );
      return;
    }

    setState(() {
      _isTestingOllama = true;
      _ollamaStatusMessage = 'Connecting to local node...';
    });

    final result = await AiConfig.testOllamaConnection(endpoint);
    await AiConfig.setOllamaEndpoint(endpoint);

    if (mounted) {
      setState(() {
        _isTestingOllama = false;
        _ollamaConnected = result.isConnected;
        _ollamaStatusMessage = result.message;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.message),
          backgroundColor: result.isConnected ? AppColors.emerald : AppColors.amber,
        ),
      );
    }
  }

  Future<void> _saveOpenSourceCloudKey() async {
    final key = _openSourceCloudKeyController.text.trim();
    await AiConfig.setOpenSourceCloudApiKey(key);
    if (mounted) {
      setState(() => _openSourceCloudKeySaved = key.isNotEmpty);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(key.isNotEmpty
              ? 'Open-source cloud API key saved!'
              : 'Open-source cloud API key cleared.'),
          backgroundColor: key.isNotEmpty ? AppColors.emerald : AppColors.amber,
        ),
      );
    }
  }

  Future<void> _selectOpenSourceModel(String modelId, String displayName) async {
    setState(() => _selectedModel = modelId);
    await AiConfig.setSelectedModel(modelId);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Active AI model set to $displayName!'),
          backgroundColor: AppColors.emerald,
        ),
      );
    }
  }

  Future<void> _openUrl(String url) async {
    try {
      final uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not open $url')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error launching browser: $e')),
        );
      }
    }
  }

  @override
  void dispose() {
    _apiKeyController.dispose();
    _claudeKeyController.dispose();
    _ollamaEndpointController.dispose();
    _ollamaModelController.dispose();
    _openSourceCloudKeyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: AppColors.adaptiveBackground(context),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.adaptiveBackground(context),
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          tooltip: 'Back to Profile',
          onPressed: () {
            if (GoRouter.maybeOf(context)?.canPop() ?? false) {
              context.pop();
            } else if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            } else if (GoRouter.maybeOf(context) != null) {
              context.go('/profile');
            }
          },
        ),
        title: const Text('AI & Privacy Settings'),
        backgroundColor: AppColors.adaptiveBackground(context),
        elevation: 0,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.xxl),
            children: [
              // ===================================================================
              // 1. MASTER AI STATUS
              // ===================================================================
              Card(
                color: AppColors.adaptiveSurface(context),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: AppColors.adaptiveBorder(context)),
                ),
                child: SwitchListTile(
                  secondary: CircleAvatar(
                    backgroundColor: _isAiEnabled
                        ? AppColors.primary.withValues(alpha: 0.12)
                        : AppColors.adaptiveSurfaceSecondary(context),
                    child: Icon(
                      Icons.psychology_outlined,
                      color: _isAiEnabled ? AppColors.primaryLight : AppColors.adaptiveTextMuted(context),
                    ),
                  ),
                  title: const Text(
                    'AI Study Features',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  subtitle: Text(
                    'Powers scholarly research, Socratic tutoring, document Q&A, and exam synthesis.',
                    style: TextStyle(fontSize: 12.5, color: AppColors.adaptiveTextSecondary(context)),
                  ),
                  value: _isAiEnabled,
                  onChanged: _saveAiEnabled,
                ),
              ),

              const SizedBox(height: AppSpacing.md),

              // ===================================================================
              // 2. MODEL & API KEYS ORCHESTRATION
              // ===================================================================
              _buildSectionHeader(context, 'MODEL ORCHESTRATION & CREDENTIALS'),
              _buildApiKeyGuideCard(context),
              const SizedBox(height: AppSpacing.sm),
              _buildGeminiConfigCard(context),
              const SizedBox(height: AppSpacing.sm),
              _buildClaudeConfigCard(context),
              const SizedBox(height: AppSpacing.sm),
              _buildOpenSourceMobileCard(context),

              const SizedBox(height: AppSpacing.lg),

              // ===================================================================
              // 3. RESEARCH RIGOR & ACADEMIC PERSONA
              // ===================================================================
              _buildSectionHeader(context, 'RESEARCH RIGOR & ACADEMIC SYNTHESIS'),
              _buildResearchRigorCard(context),

              const SizedBox(height: AppSpacing.lg),

              // ===================================================================
              // 4. REASONING TEMPERATURE & PEDAGOGICAL CONTROL
              // ===================================================================
              _buildSectionHeader(context, 'REASONING & PEDAGOGICAL CONTROL'),
              _buildReasoningAndSocraticCard(context),

              const SizedBox(height: AppSpacing.lg),

              // ===================================================================
              // 5. VAULT GROUNDING, CITATIONS & TOKEN BUDGET
              // ===================================================================
              _buildSectionHeader(context, 'VAULT GROUNDING & CITATION EVIDENCE'),
              _buildGroundingAndCitationsCard(context),

              const SizedBox(height: AppSpacing.lg),

              // ===================================================================
              // 6. LOW-END MOBILE & PERFORMANCE TUNING
              // ===================================================================
              _buildSectionHeader(context, 'DEVICE OPTIMIZATION & PERFORMANCE'),
              _buildPerformanceAndMobileCard(context),

              const SizedBox(height: AppSpacing.lg),

              // Privacy Architecture Notice
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.adaptiveSurfaceSecondary(context),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.adaptiveBorder(context)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.shield_rounded, size: 18, color: AppColors.emerald),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Privacy Commitment: Your documents and notes are parsed and indexed locally on your device. Only relevant, contextual snippets are sent to Gemini or Claude when you request answers. Your private vault is never used for training foundation models.',
                        style: TextStyle(fontSize: 11.5, color: AppColors.adaptiveTextSecondary(context), height: 1.45),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
          color: AppColors.adaptiveTextMuted(context),
        ),
      ),
    );
  }

  /// Interactive step-by-step API Key Acquisition Guide Card.
  Widget _buildApiKeyGuideCard(BuildContext context) {
    return Card(
      color: AppColors.adaptiveSurface(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppColors.primaryLight.withValues(alpha: 0.3)),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: !_keyValidated && !_claudeKeySaved,
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.help_outline_rounded, color: AppColors.primaryLight, size: 20),
          ),
          title: const Text(
            'How to Get Free & Pro API Keys',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5),
          ),
          subtitle: Text(
            'Step-by-step instructions for Google Gemini (Free) & Anthropic Claude',
            style: TextStyle(fontSize: 11.5, color: AppColors.adaptiveTextSecondary(context)),
          ),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Divider(color: AppColors.adaptiveBorder(context)),
                  const SizedBox(height: 8),

                  // Gemini Section
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.adaptiveBackground(context),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.adaptiveBorder(context)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: AppColors.emerald.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text('100% FREE', style: TextStyle(color: AppColors.emerald, fontSize: 11, fontWeight: FontWeight.bold)),
                            ),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'Google Gemini API Key',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '1. Visit Google AI Studio with your Google account.\n'
                          '2. Click "Get API Key" or "Create API Key in new project".\n'
                          '3. Copy the string starting with "AIzaSy...".\n'
                          '4. Paste below and tap "Save & Verify Gemini Key".',
                          style: TextStyle(fontSize: 12, height: 1.45, color: AppColors.adaptiveTextSecondary(context)),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: AppColors.primaryLight),
                            visualDensity: VisualDensity.compact,
                          ),
                          icon: const Icon(Icons.open_in_new_rounded, size: 14),
                          label: const Text('Open Google AI Studio (aistudio.google.com)'),
                          onPressed: () => _openUrl('https://aistudio.google.com/'),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  // Claude Section
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.adaptiveBackground(context),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.adaptiveBorder(context)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: AppColors.primaryLight.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text('PRO REASONING', style: TextStyle(color: AppColors.primaryLight, fontSize: 11, fontWeight: FontWeight.bold)),
                            ),
                            const Text(
                              'Anthropic Claude API Key',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '1. Visit Anthropic Console and create/sign into your account.\n'
                          '2. Navigate to "API Keys" in settings.\n'
                          '3. Click "Create Key", name it "StudyVault", and copy the key starting with "sk-ant-api03-...".\n'
                          '4. Paste below in the Claude key card.',
                          style: TextStyle(fontSize: 12, height: 1.45, color: AppColors.adaptiveTextSecondary(context)),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: AppColors.primaryLight),
                            foregroundColor: AppColors.primaryLight,
                            visualDensity: VisualDensity.compact,
                          ),
                          icon: const Icon(Icons.open_in_new_rounded, size: 14),
                          label: const Text('Open Anthropic Console (console.anthropic.com)'),
                          onPressed: () => _openUrl('https://console.anthropic.com/settings/keys'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Google Gemini configuration card.
  Widget _buildGeminiConfigCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.adaptiveSurface(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.adaptiveBorder(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Row(
                  children: [
                    Icon(Icons.key_rounded, size: 18, color: AppColors.primaryLight),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Google Gemini API Key',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5),
                      ),
                    ),
                  ],
                ),
              ),
              if (_keyValidated) ...[
                const SizedBox(width: 8),
                Chip(
                  label: const Text('Verified', style: TextStyle(fontSize: 11, color: AppColors.emerald)),
                  backgroundColor: AppColors.emerald.withValues(alpha: 0.15),
                  side: BorderSide(color: AppColors.emerald.withValues(alpha: 0.25)),
                  padding: EdgeInsets.zero,
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Generous free tier: 15 RPM, 1M TPM. Powers multimodal document search & fast answers.',
            style: TextStyle(fontSize: 12, color: AppColors.adaptiveTextSecondary(context)),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _apiKeyController,
            obscureText: _obscureKey,
            decoration: InputDecoration(
              hintText: 'AIzaSy...',
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              suffixIcon: IconButton(
                icon: Icon(_obscureKey ? Icons.visibility_off : Icons.visibility, size: 18),
                onPressed: () => setState(() => _obscureKey = !_obscureKey),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Target Model Selection',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.adaptiveTextSecondary(context)),
          ),
          const SizedBox(height: 6),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: _selectedModel,
            decoration: InputDecoration(
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            ),
            items: AiConfig.supportedModels.map((m) {
              final id = m['id']!;
              final name = m['name']!;
              final provider = m['provider']!;
              final tag = m['tag']!;
              return DropdownMenuItem<String>(
                value: id,
                child: Text(
                  '$name ($provider - $tag)',
                  style: const TextStyle(fontSize: 13),
                  overflow: TextOverflow.ellipsis,
                ),
              );
            }).toList(),
            onChanged: (val) {
              if (val != null) {
                setState(() => _selectedModel = val);
                AiConfig.setSelectedModel(val);
              }
            },
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: _isTestingKey ? null : _saveAndTestApiKey,
              icon: _isTestingKey
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.check_circle_outline, size: 18),
              label: Text(_isTestingKey ? 'Verifying...' : 'Save & Verify Gemini Key'),
            ),
          ),
        ],
      ),
    );
  }

  /// Anthropic Claude configuration card.
  Widget _buildClaudeConfigCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.adaptiveSurface(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.adaptiveBorder(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Row(
                  children: [
                    Icon(Icons.psychology_rounded, size: 18, color: AppColors.primaryLight),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Anthropic Claude API Key',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5),
                      ),
                    ),
                  ],
                ),
              ),
              if (_claudeKeySaved) ...[
                const SizedBox(width: 8),
                Chip(
                  label: const Text('Saved', style: TextStyle(fontSize: 11, color: AppColors.primaryLight)),
                  backgroundColor: AppColors.primaryLight.withValues(alpha: 0.15),
                  side: BorderSide(color: AppColors.primaryLight.withValues(alpha: 0.25)),
                  padding: EdgeInsets.zero,
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Enables Claude 3.7 Sonnet, Claude 3.5 Sonnet, and Claude 3.5 Haiku for mathematical proofs, coding syntax, and exam synthesis.',
            style: TextStyle(fontSize: 12, color: AppColors.adaptiveTextSecondary(context)),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _claudeKeyController,
            obscureText: _obscureClaudeKey,
            decoration: InputDecoration(
              hintText: 'sk-ant-api03-...',
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              suffixIcon: IconButton(
                icon: Icon(_obscureClaudeKey ? Icons.visibility_off : Icons.visibility, size: 18),
                onPressed: () => setState(() => _obscureClaudeKey = !_obscureClaudeKey),
              ),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primaryLight,
                side: const BorderSide(color: AppColors.primaryLight),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: _saveClaudeApiKey,
              icon: const Icon(Icons.save_rounded, size: 18),
              label: const Text('Save Claude API Key'),
            ),
          ),
        ],
      ),
    );
  }

  /// Dedicated Mobile & Local Open-Source AI Engine card (Ollama, Gemma 2, Llama 3.2, Qwen 2.5, DeepSeek-R1).
  Widget _buildOpenSourceMobileCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.adaptiveSurface(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.adaptiveBorder(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Row(
                  children: [
                    Icon(Icons.memory_rounded, size: 18, color: AppColors.cyan),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Mobile & Open-Source AI Engine',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (_ollamaConnected)
                Chip(
                  label: const Text('Ollama Online', style: TextStyle(fontSize: 11, color: AppColors.emerald)),
                  backgroundColor: AppColors.emerald.withValues(alpha: 0.15),
                  side: BorderSide(color: AppColors.emerald.withValues(alpha: 0.25)),
                  padding: EdgeInsets.zero,
                )
              else if (_openSourceCloudKeySaved)
                Chip(
                  label: const Text('Cloud Open-Weights', style: TextStyle(fontSize: 11, color: AppColors.cyan)),
                  backgroundColor: AppColors.cyan.withValues(alpha: 0.15),
                  side: BorderSide(color: AppColors.cyan.withValues(alpha: 0.25)),
                  padding: EdgeInsets.zero,
                )
              else
                Chip(
                  label: Text('Edge Ready', style: TextStyle(fontSize: 11, color: AppColors.adaptiveTextSecondary(context))),
                  backgroundColor: AppColors.adaptiveSurfaceSecondary(context),
                  side: BorderSide(color: AppColors.adaptiveBorder(context)),
                  padding: EdgeInsets.zero,
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Run open models on mobile (Gemma 2, Llama 3.2, Qwen 2.5, DeepSeek-R1) or link to your laptop over Wi-Fi via Ollama with 0 battery drain.',
            style: TextStyle(fontSize: 12, color: AppColors.adaptiveTextSecondary(context)),
          ),
          const SizedBox(height: 14),

          // Preset Chips
          Text(
            'One-Tap Mobile & Open Presets',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.adaptiveTextSecondary(context)),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildPresetChip('⚡ Gemma 2 (2B)', AiConfig.gemma2_2b, 'Google On-Device (1.4GB)'),
              _buildPresetChip('🦙 Llama 3.2 (3B)', AiConfig.llama32_3b, 'Meta Mobile (2.1GB)'),
              _buildPresetChip('🪶 Llama 3.2 (1B)', AiConfig.llama32_1b, 'Ultra-Lite (750MB)'),
              _buildPresetChip('🌐 Qwen 2.5 (1.5B)', AiConfig.qwen25_15b, 'Alibaba Math/Code'),
              _buildPresetChip('🧠 DeepSeek-R1 (1.5B)', AiConfig.deepseekR1_15b, 'Reasoning CoT'),
              _buildPresetChip('💻 Ollama Local Node', AiConfig.ollamaLocal, 'PC Wi-Fi Link'),
            ],
          ),

          const SizedBox(height: 18),
          Divider(color: AppColors.adaptiveBorder(context)),
          const SizedBox(height: 10),

          // Ollama Local Network Node Settings
          const Row(
            children: [
              Icon(Icons.wifi_tethering_rounded, size: 16, color: AppColors.cyan),
              SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Ollama Local Network Link (PC over Wi-Fi)',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Run 7B/14B/70B models on your PC and query them over Wi-Fi. Default for Android Emulator is http://10.0.2.2:11434. For physical phone use your PC IP (e.g. http://192.168.1.x:11434).',
            style: TextStyle(fontSize: 11.5, color: AppColors.adaptiveTextSecondary(context), height: 1.4),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: TextField(
                  controller: _ollamaEndpointController,
                  decoration: InputDecoration(
                    labelText: 'Ollama Node Address',
                    hintText: 'http://192.168.1.100:11434',
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: TextField(
                  controller: _ollamaModelController,
                  decoration: InputDecoration(
                    labelText: 'Node Model',
                    hintText: 'gemma2:2b',
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.cyan,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: _isTestingOllama ? null : _testOllamaNode,
                  icon: _isTestingOllama
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                        )
                      : const Icon(Icons.network_check_rounded, size: 16),
                  label: Text(_isTestingOllama ? 'Pinging Node...' : 'Ping Local Node'),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.cyan,
                  side: const BorderSide(color: AppColors.cyan),
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: _saveOllamaSettings,
                icon: const Icon(Icons.save_outlined, size: 16),
                label: const Text('Save Node'),
              ),
            ],
          ),

          if (_ollamaStatusMessage.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: _ollamaConnected
                    ? AppColors.emerald.withValues(alpha: 0.15)
                    : AppColors.warning.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: _ollamaConnected
                      ? AppColors.emerald.withValues(alpha: 0.25)
                      : AppColors.warning.withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _ollamaConnected ? Icons.check_circle_outline : Icons.info_outline,
                    size: 16,
                    color: _ollamaConnected ? AppColors.emerald : AppColors.amber,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _ollamaStatusMessage,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: _ollamaConnected ? AppColors.emerald : AppColors.amber,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 16),
          Divider(color: AppColors.adaptiveBorder(context)),
          const SizedBox(height: 10),

          // Cloud Open-Weights Key (Groq / OpenRouter)
          const Text(
            'Cloud Open-Weights API Key (Optional - 300+ tokens/sec)',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          ),
          const SizedBox(height: 4),
          Text(
            'For instant cloud-hosted Gemma, Llama 3.2, Qwen or DeepSeek-R1 inference on mobile without a local PC.',
            style: TextStyle(fontSize: 11.5, color: AppColors.adaptiveTextSecondary(context)),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _openSourceCloudKeyController,
            obscureText: _obscureCloudKey,
            decoration: InputDecoration(
              hintText: 'gsk_... or sk-or-...',
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              suffixIcon: IconButton(
                icon: Icon(_obscureCloudKey ? Icons.visibility_off : Icons.visibility, size: 18),
                onPressed: () => setState(() => _obscureCloudKey = !_obscureCloudKey),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.cyan,
                side: const BorderSide(color: AppColors.cyan),
                padding: const EdgeInsets.symmetric(vertical: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: _saveOpenSourceCloudKey,
              icon: const Icon(Icons.cloud_upload_outlined, size: 16),
              label: const Text('Save Cloud Open-Weights Key'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPresetChip(String label, String modelId, String tooltip) {
    final isSelected = _selectedModel == modelId;
    return Tooltip(
      message: tooltip,
      child: FilterChip(
        selected: isSelected,
        label: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            color: isSelected ? Colors.black : AppColors.adaptiveTextPrimary(context),
          ),
        ),
        selectedColor: AppColors.cyan,
        backgroundColor: AppColors.adaptiveSurfaceSecondary(context),
        checkmarkColor: Colors.black,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: isSelected ? AppColors.cyan : AppColors.adaptiveBorder(context),
          ),
        ),
        onSelected: (_) => _selectOpenSourceModel(modelId, label),
      ),
    );
  }

  /// Research Rigor and Academic Persona Card.
  Widget _buildResearchRigorCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.adaptiveSurface(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.adaptiveBorder(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.biotech_rounded, size: 20, color: AppColors.primaryLight),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Academic Depth & Synthesis Rigor',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Select how thoroughly the AI unpacks research papers, course materials, and technical proofs.',
            style: TextStyle(fontSize: 12, color: AppColors.adaptiveTextSecondary(context)),
          ),
          const SizedBox(height: 14),

          // Research Depth Segmented Control (responsive across 320dp+ viewports)
          SizedBox(
            width: double.infinity,
            child: AppSegmentedControl.fromLabels<String>(
              groupValue: _researchDepth,
              labels: const {
                'summary': 'Summary',
                'balanced': 'Balanced',
                'deep': 'Deep',
              },
              onValueChanged: (val) {
                if (val != null) _saveResearchDepth(val);
              },
            ),
          ),
          const SizedBox(height: 10),
          Text(
            switch (_researchDepth) {
              'summary' => '⚡ Concise summaries: Core formulas, bullet definitions, minimal token usage.',
              'deep' => '🎓 Exhaustive scholarly rigor: Full theoretical proofs, methodology nuances, and counter-perspectives.',
              _ => '⚖️ Balanced Academic: Structured headings, mental models, code snippets, and key takeaways.',
            },
            style: TextStyle(fontSize: 12, color: AppColors.adaptiveTextSecondary(context), fontStyle: FontStyle.italic),
          ),

          const SizedBox(height: 18),
          Divider(color: AppColors.adaptiveBorder(context)),
          const SizedBox(height: 12),

          Text(
            'Target Academic Persona',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.adaptiveTextSecondary(context)),
          ),
          const SizedBox(height: 6),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: _academicLevel,
            decoration: InputDecoration(
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            ),
            items: const [
              DropdownMenuItem(
                value: 'high_school',
                child: Text('High School / AP & Foundation Prep', style: TextStyle(fontSize: 13)),
              ),
              DropdownMenuItem(
                value: 'undergraduate',
                child: Text('Undergraduate University (Default)', style: TextStyle(fontSize: 13)),
              ),
              DropdownMenuItem(
                value: 'postgraduate',
                child: Text('Postgraduate / Master\'s Research Depth', style: TextStyle(fontSize: 13)),
              ),
              DropdownMenuItem(
                value: 'expert',
                child: Text('Doctoral / Subject Matter Specialist', style: TextStyle(fontSize: 13)),
              ),
            ],
            onChanged: (val) {
              if (val != null) _saveAcademicLevel(val);
            },
          ),
        ],
      ),
    );
  }

  /// Reasoning Temperature & Socratic Hinting Card.
  Widget _buildReasoningAndSocraticCard(BuildContext context) {
    final tempLabel = _temperature < 0.25
        ? 'Deterministic & Precise (Formulas, Proofs, Code)'
        : (_temperature <= 0.55
            ? 'Balanced Academic (Coursework & Explanations)'
            : 'Exploratory & Brainstorming (Analogies & Thesis Topics)');

    return Material(
      color: AppColors.adaptiveSurface(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppColors.adaptiveBorder(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Row(
                    children: [
                      Icon(Icons.tune_rounded, size: 20, color: AppColors.primaryLight),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Reasoning Temperature',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.adaptiveSurfaceSecondary(context),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: AppColors.adaptiveBorder(context)),
                  ),
                  child: Text(
                    _temperature.toStringAsFixed(2),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.primaryLight),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Active Mode: $tempLabel',
              style: TextStyle(fontSize: 12, color: AppColors.adaptiveTextSecondary(context)),
            ),
            Slider(
              value: _temperature,
              min: 0.0,
              max: 1.0,
              divisions: 20,
              activeColor: AppColors.primaryLight,
              onChanged: _saveTemperature,
            ),

            Divider(color: AppColors.adaptiveBorder(context)),

            // Socratic Hinting Switch
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: CircleAvatar(
                backgroundColor: _socraticMode
                    ? AppColors.primary.withValues(alpha: 0.12)
                    : AppColors.adaptiveSurfaceSecondary(context),
                child: Icon(
                  Icons.lightbulb_outline_rounded,
                  color: _socraticMode ? AppColors.primaryLight : AppColors.adaptiveTextMuted(context),
                ),
              ),
              title: const Text(
                'Socratic Hinting & Active Recall',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              subtitle: Text(
                'Guides you with incremental hints, questions, and conceptual scaffolds rather than revealing raw answers immediately.',
                style: TextStyle(fontSize: 12, color: AppColors.adaptiveTextSecondary(context)),
              ),
              value: _socraticMode,
              onChanged: _saveSocraticMode,
            ),
          ],
        ),
      ),
    );
  }

  /// Vault Grounding, Citations & Token Budget Card.
  Widget _buildGroundingAndCitationsCard(BuildContext context) {
    return Material(
      color: AppColors.adaptiveSurface(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppColors.adaptiveBorder(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Vault Context Switch
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: CircleAvatar(
                backgroundColor: _isVaultContextEnabled
                    ? AppColors.emerald.withValues(alpha: 0.12)
                    : AppColors.adaptiveSurfaceSecondary(context),
                child: Icon(
                  Icons.storage_rounded,
                  color: _isVaultContextEnabled ? AppColors.emerald : AppColors.adaptiveTextMuted(context),
                ),
              ),
              title: const Text(
                'Personal Vault Grounding (RAG)',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              subtitle: Text(
                'Allow AI to search through your imported documents, class notes, and textbook PDFs.',
                style: TextStyle(fontSize: 12, color: AppColors.adaptiveTextSecondary(context)),
              ),
              value: _isVaultContextEnabled,
              onChanged: _isAiEnabled ? _saveVaultContext : null,
            ),

            Divider(color: AppColors.adaptiveBorder(context)),

            // Citation Footnotes Switch
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: CircleAvatar(
                backgroundColor: _citationFootnotes
                    ? AppColors.primary.withValues(alpha: 0.12)
                    : AppColors.adaptiveSurfaceSecondary(context),
                child: Icon(
                  Icons.menu_book_rounded,
                  color: _citationFootnotes ? AppColors.primaryLight : AppColors.adaptiveTextMuted(context),
                ),
              ),
              title: const Text(
                'Mandatory Citation Footnotes',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              subtitle: Text(
                'Strictly cite source filenames and page numbers [Doc: <Title>, Page: <N>] in generated answers.',
                style: TextStyle(fontSize: 12, color: AppColors.adaptiveTextSecondary(context)),
              ),
              value: _citationFootnotes,
              onChanged: _isAiEnabled ? _saveCitationFootnotes : null,
            ),

            const SizedBox(height: 12),
            Divider(color: AppColors.adaptiveBorder(context)),
            const SizedBox(height: 8),

            Text(
              'Retrieval Context Window Budget',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.adaptiveTextSecondary(context)),
            ),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment<String>(
                  value: 'lite',
                  label: Text('Lite (300 tok)', style: TextStyle(fontSize: 11.5)),
                ),
                ButtonSegment<String>(
                  value: 'standard',
                  label: Text('Standard (600 tok)', style: TextStyle(fontSize: 11.5)),
                ),
                ButtonSegment<String>(
                  value: 'deep',
                  label: Text('Deep (1200 tok)', style: TextStyle(fontSize: 11.5)),
                ),
              ],
              selected: {_tokenBudget},
              onSelectionChanged: (set) {
                if (set.isNotEmpty) _saveTokenBudget(set.first);
              },
            ),
          ],
        ),
      ),
    );
  }

  /// Device Optimization and Performance Card.
  Widget _buildPerformanceAndMobileCard(BuildContext context) {
    return Material(
      color: AppColors.adaptiveSurface(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppColors.adaptiveBorder(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Stream Responses Switch
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: CircleAvatar(
                backgroundColor: _streamResponses
                    ? AppColors.primary.withValues(alpha: 0.12)
                    : AppColors.adaptiveSurfaceSecondary(context),
                child: Icon(
                  Icons.stream_rounded,
                  color: _streamResponses ? AppColors.primaryLight : AppColors.adaptiveTextMuted(context),
                ),
              ),
              title: const Text(
                'Real-Time Token Streaming',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              subtitle: Text(
                'Render thoughts and sentences word-by-word as generated by Gemini and Claude.',
                style: TextStyle(fontSize: 12, color: AppColors.adaptiveTextSecondary(context)),
              ),
              value: _streamResponses,
              onChanged: _saveStreamResponses,
            ),

            Divider(color: AppColors.adaptiveBorder(context)),

            // Mobile Battery & Memory Saver Switch
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: CircleAvatar(
                backgroundColor: _batterySaver
                    ? AppColors.amber.withValues(alpha: 0.12)
                    : AppColors.adaptiveSurfaceSecondary(context),
                child: Icon(
                  Icons.battery_saver_rounded,
                  color: _batterySaver ? AppColors.amber : AppColors.adaptiveTextMuted(context),
                ),
              ),
              title: const Text(
                'Mobile Battery & Memory Saver',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              subtitle: Text(
                'Throttles background vectorization and lowers UI frame rates to prevent battery drain on budget devices.',
                style: TextStyle(fontSize: 12, color: AppColors.adaptiveTextSecondary(context)),
              ),
              value: _batterySaver,
              onChanged: _saveBatterySaver,
            ),
          ],
        ),
      ),
    );
  }
}
