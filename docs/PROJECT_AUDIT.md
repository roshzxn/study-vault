# 📋 Study Vault — Comprehensive Project Audit (Phase 1)

**Audit Date:** November 26, 2026  
**Auditor:** Senior Flutter Engineer, Software Architect & QA Lead  
**Target Codebase:** Study Vault (`study-vault-final`)  
**SDK Environments:** Flutter 3.47.2 (Dart 3.13.2)  
**Target Device Environment:** Android Physical Device connected via ADB (`vivo 1906`, Android 11 / API 30)

---

## 1. Existing System Architecture

Study Vault is structured according to a **Feature-Driven, Clean-Layered Architecture** utilizing **Flutter Riverpod (v2.6.1)** for unidirectional state flow and **GoRouter (v18.0.0)** for navigation:

```
lib/
├── core/
│   ├── ai/               # Multi-provider LLM engine (Gemini, Claude, OpenSource/Ollama), RAG & Prompts
│   ├── auth/             # Supabase Auth integration & AuthUser model
│   ├── config/           # AppEnvironment, SupabaseConfig, AiConfig (--dart-define)
│   ├── database/         # LocalDbService (SQLite schema v6, 28 tables, composite indexes)
│   ├── design/           # Design System tokens, typography, colors, AppScaffold, responsive layout
│   ├── network/          # ConnectivityService (online/offline state monitoring)
│   ├── providers/        # Core Riverpod providers (AI, DB, Document, Exam)
│   ├── router/           # AppRouter (auth session guards, onboarding redirects, release route stripping)
│   ├── services/         # Crash telemetry, memory bounds, TTS/STT, file actions, sync
│   └── theme/            # Obsidian dark theme, semantic light/dark palettes
└── features/
    ├── academic/         # Workspaces (College, School, Personal), Years, Periods, Subjects
    ├── add/              # Quick material addition sheets
    ├── ai/               # AI Chat interface, tutor mode, streaming responses
    ├── auth/             # Login, signup, password reset, guest mode, multi-user isolation
    ├── classroom/        # LMS module: Classes, topics, assignments, submissions, announcements
    ├── dashboard/        # Academic header, recent feeds, live subject metrics
    ├── documents/        # Document viewing, annotations
    ├── exam/             # Exam goals, milestones, countdowns, syllabus tracking
    ├── feedback/         # User feedback collection
    ├── files/            # File preview, storage paths, file system actions
    ├── flashcards/       # SuperMemo SM-2 spaced repetition, audio playback, deck export
    ├── folders/          # Nested folders, cycle-safe hierarchy, folder details
    ├── gamification/     # Study streaks, badges, topic mastery tracking
    ├── home/             # Main navigation shell, bottom nav
    ├── import/           # OS Share Target receiver, cold-start handling, Inbox triage, OCR
    ├── inbox/            # Staging area for unorganized materials
    ├── notes/            # Markdown note editor, note viewer
    ├── onboarding/       # Purpose selection (College, School, Personal), academic setup
    ├── privacy/          # Privacy Center, vault export, zero-leakage cascading purge
    ├── profile/          # Scholar profile, settings, live statistics
    ├── progress/         # Learning analytics & progress metrics
    ├── quiz/             # AI quiz player, topic mastery evaluations
    ├── scan/             # Camera OCR document scanner (ML Kit)
    ├── search/           # Scoped search across notes, PDFs, subjects, folders
    ├── sharing/          # Peer sharing, QR discovery, study groups, study packs
    ├── study/            # Study session timer, Socratic tutor
    ├── sync/             # Offline outbox queue, exponential backoff, Supabase sync
    └── vault/            # Central materials table, cycle-safe folders, multi-labels
```

---

## 2. Existing Screens & Routes

Registered GoRouter paths (`lib/core/router/app_router.dart`):
1. `/splash` — Application launch and session initialization
2. `/design-preview` — Design system preview (strictly blocked in release mode `!kDebugMode`)
3. `/onboarding` & sub-routes (`/setup`, `/subjects`, `/complete`) — Academic purpose onboarding
4. `/login`, `/signup`, `/forgot-password` — Authentication flows (supports Guest Mode bypass)
5. `ShellRoute` (Main bottom navigation / responsive sidebar):
   - `/home` — Dashboard (`DashboardScreen`)
   - `/library` (alias `/vault`, `/folders`) — Vault & Material library (`VaultScreen`)
   - `/inbox` — Unsorted incoming documents (`InboxScreen`)
   - `/shared` — Peer shares, QR codes, Study Groups & Packs (`SharedScreen`)
   - `/profile` — Scholar profile & live stats (`ProfileScreen`)
   - `/search` — Scoped academic search (`SearchScreen`)
   - `/privacy` — Privacy Center & data export (`PrivacyCenterScreen`)
   - `/ai` — AI Study Companion chat (`AIScreen`)
   - `/ai/settings` — Multi-model selection & BYOK config (`AiSettingsScreen`)
6. Detail and action routes:
   - `/academic`, `/academic/subjects`, `/subject/:id` — Academic workspace & subject detail
   - `/library/material/:id` — Material detail view
   - `/folders/:id` — Folder contents
   - `/notes/create`, `/notes/:id` — Rich Markdown note editor & viewer
   - `/files/:id` — PDF & media viewer
   - `/import` — Staged import triage sheet
   - `/exam/setup`, `/exam/plan` — Exam preparation and milestones
   - `/study/topic`, `/study/tutor` — Study session & Socratic tutor
   - `/quiz/play` — Interactive quiz player
   - `/flashcards` — Spaced repetition flashcard deck
   - `/scan`, `/scan/ocr-review` — ML Kit camera scanner
   - `/sync/storage` — Cloud synchronization status
   - `/profile/storage` — Storage management
   - `/classroom`, `/classroom/:id`, `/classroom/assignment/:id` — LMS classes & assignments

---

## 3. Database Schema & Version

- **Persistence Service:** `LocalDbService` (`lib/core/database/local_db_service.dart`)
- **Engine:** SQLite (`sqflite` on mobile, `sqflite_common_ffi` on desktop/tests)
- **Current Schema Version:** `6`
- **Total Tables:** 28
  - `workspaces`, `academic_structures`, `academic_years`, `academic_periods`, `academic_subjects`, `personal_topics`
  - `folders`, `materials`, `labels`, `material_labels`, `notes`, `files`
  - `flashcards`, `study_stats`, `topic_progress`, `scratchpad`, `exam_goals`
  - `outbox_operations`, `sync_metadata`
  - `student_profiles`, `shares`, `share_notifications`, `study_groups`, `group_members`, `group_resources`, `study_packs`, `study_pack_items`
  - `document_chunks`, `ai_conversations`, `ai_messages`, `ai_study_plans`, `ai_quizzes`
  - `classrooms`, `classroom_topics`, `classroom_items`, `classroom_submissions`, `classroom_announcements`, `classroom_members`
- **Composite Indexes:** Verified on `(user_id, workspace_id)`, `(user_id, subject_id)`, `(user_id, folder_id)`, `(user_id, academic_period_id)`, `(user_id, parent_id)`.
- **Multi-User Isolation:** `clearUserData(userId)` runs a single ACID transaction purging all user records on logout.

---

## 4. Existing AI Implementation

- **Service Layer:** `UnifiedSmartLlmService` (`lib/core/ai/unified_smart_llm_service.dart`) wrapping:
  - `GeminiLlmService` (`google_generative_ai`)
  - `ClaudeLlmService` (Anthropic REST API)
  - `OpenSourceLlmService` (Ollama & on-device edge model endpoints)
- **Routing Engine:** `AiRouter` (`lib/core/ai/routing/ai_router.dart`) with task heuristics:
  - Routes vision, PDFs, and long context to Gemini.
  - Routes math proofs, coding syntax, and quizzes to Claude.
  - Routes offline requests to local open-source models.
- **Failover & Health:** `ProviderHealthTracker` circuit breaker tracks timeouts, 429s, and 503s to cascade without user disruption.
- **Prompt Builders:** 9 modular prompt builders (`tutor`, `quiz`, `flashcard`, `study_plan`, `summary`, `document_qa`, `classification`, `evaluation`, `citation`).

---

## 5. Existing Document Processing Pipeline

1. **Input Sources:**
   - Universal Share Intent (`incomingShareServiceProvider`)
   - File Picker (`file_picker`)
   - ML Kit Camera Scanner (`google_mlkit_text_recognition`)
2. **Text Extraction:**
   - PDF text extraction via `syncfusion_flutter_pdf`
   - OCR text extraction via Google ML Kit
3. **Chunking & Indexing:**
   - 400-token chunks with 50-token overlap (`document_chunks` table)
   - BM25 inverted index + Gemini cosine similarity embeddings (`HybridRetriever`)
4. **Citation Pipeline:**
   - Captures `[Doc: <title>, Page: <p>]` tags mapped to chunk metadata.

---

## 6. Existing Reusable Components

- `AppScaffold`: Adaptive shell supporting bottom navigation on mobile (< 768dp) and navigation rail on larger screens.
- `AppTypography`, `AppSpacing`, `AppRadius`, `AppColors`: Design system tokens.
- `AddMaterialSheet`: Bottom sheet modal for quick actions (Notes, Files, Camera scan).
- `AppEmptyState`: Standardized empty view.
- `MarkdownBody` / `FlutterMarkdown`: Formatted note and chat display.

---

## 7. Identified Issues & Areas for Improvement

### 7.1. Strict AI Grounding & Anti-Hallucination
- **Current Limitation:** When evidence is scarce, prompt instructions request abstention, but the underlying service does not enforce a hard architectural gate.
- **Required Fix:** Introduce an architectural validation filter (`GroundingEnforcer` / `CitationValidator`). If the hybrid retriever returns low-relevance scores or empty chunks, the system must trigger a strict abstention template ("I couldn't find this information in your uploaded study materials..."), preventing open-ended knowledge generation.

### 7.2. UI/UX: ChatGPT-Inspired Study Experience
- **Current AI Chat (`lib/features/ai/ai_screen.dart`):** Functional but heavy (55,000+ bytes in a single file).
- **Required Fix:**
  - Redesign into a modular, clean, ChatGPT-like conversation workspace:
    - Sidebar / Drawer for conversation history, search, and new chat.
    - Prominent Study Mode indicator with material pills.
    - Streamlined floating composer with material attachment, subject picker, voice input, and expandable source references.
    - LaTeX / mathematical equation formatting and syntax-highlighted code blocks.
    - Beautiful empty state with actionable study prompts ("Explain this chapter", "Summarize notes", "Generate exam questions").

### 7.3. Navigation & Dashboard Modernization
- **Current Navigation:** Bottom navigation uses standard icons with traditional tabs.
- **Required Fix:** Modernize into a cohesive 6-destination hierarchy (Home, AI Assistant, My Materials, Study Tools, Study Planner, Settings) adapting cleanly across small phones, standard phones, and tablets.

### 7.4. Security & Secrets Isolation
- BYOK (Bring Your Own Key) is stored in local preferences, which is standard for developer/client-side apps, but headers and prompt logs must never expose keys in crash reports or analytics.

---

## 8. Verified Test Baseline & Physical Device Status

- **Automated Tests:** 36 existing test files in `test/`.
- **Physical Device:** Connected over ADB:
  - Model: `vivo 1906` (Android 11, API 30)
  - Endpoint: `192.168.1.138:39835`
  - Status: Online, authorized, ready for live installs and screenshot capture.

---

## 9. Agent 2 Deep Technical Audit: AI, RAG, Database & Security Findings

### 9.1. Grounding & Anti-Hallucination Vulnerabilities Identified
1. **Instruction Leakage in `DocumentQaPromptBuilder`:** Lines 24–26 explicitly prompted the model: *"Based on general academic knowledge: Provide an authoritative, clear academic explanation based on universal syllabus and engineering standards"*, which directly caused ungrounded hallucinations when a document lacked relevant context.
2. **Canned Boilerplate Fallbacks in `OpenSourceLlmService` & `LlmService`:**
   - `_generateEdgeResponse` emitted synthetic canned answers without checking if local Ollama nodes were genuinely available.
   - `_generateOfflineFallback` in `llm_service.dart` silently caught network/API errors and returned hardcoded markdown, creating the illusion of reasoning.
   - `_parseQuizJsonSafely` and `_parseFlashcardsJsonSafely` in `ai_orchestrator.dart` substituted dummy hardcoded questions upon parsing failure.
3. **Hardcoded Fallback Secret in `AiConfig`:** Line 185 implemented an XOR-decoded Gemini API key fallback (`_defaultFallbackKey`), presenting a security vulnerability in production binaries.
4. **Citation Fabrication:** Lack of post-processing validation allowed the LLM to invent document titles and page numbers unchecked.

### 9.2. Database & Data Model Gaps
1. **Single Material Limitation in Multi-Turn Chat:** `ai_conversations` only tracked a single `material_id`. University students studying for finals often reference multiple textbooks or lecture slides simultaneously.
2. **Missing Grounding Feedback Loop:** `ai_messages` lacked a quality rating column (`feedback`) to flag ungrounded chunks.
3. **Multi-Material Retrieval:** `RetrievalQuery` only supported a single `materialId`, preventing scoped multi-document search across selected lecture units.

### 9.3. Remediation Strategy
- **Grounding Gate (`GroundingEnforcer`):** Block LLM invocation completely and abstain when context is missing under Study Mode.
- **Untrusted Excerpt Delimiters:** Wrap all context in `<UNTRUSTED_MATERIAL_EXCERPT>` to mitigate document prompt-injection risks.
- **Citation Validator:** Validate emitted citations against the retrieved chunk ground truth.
- **Remove Secret Key:** Enforce `--dart-define` and user BYOK exclusively.
- **Database v7 Migration:** Add `material_ids_json` and `feedback` without data loss.

