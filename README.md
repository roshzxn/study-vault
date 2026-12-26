# Study Vault — Personal Academic Companion & Knowledge Hub

<div align="center">

**Study Vault** is an offline-first, student-centric academic companion and knowledge repository built with **Flutter**, **SQLite**, and **Supabase**. It helps students organize notes, PDFs, and lecture materials into structured academic workspaces, plan exams and timetables, collaborate via sharing and classrooms, and study with a multi-provider, strictly grounded AI tutor.

[![Version](https://img.shields.io/badge/Version-1.3.1%2B3-2563EB)](pubspec.yaml)
[![Dart](https://img.shields.io/badge/Dart-%5E3.13.0-0175C2?logo=dart)](pubspec.yaml)
[![SQLite](https://img.shields.io/badge/SQLite-Offline--First%20v8-003B57?logo=sqlite)](lib/core/database/local_db_service.dart)
[![Supabase](https://img.shields.io/badge/Supabase-Auth%20%26%20Cloud%20Sync-3ECF8E?logo=supabase)](https://supabase.com)
[![AI](https://img.shields.io/badge/AI-Gemini%20%C2%B7%20Claude%20%C2%B7%20Ollama-8E75B2)](lib/core/ai/ai_config.dart)
[![MCP](https://img.shields.io/badge/MCP-Ports%203333%20%2F%203334-111827)](mcp-server/README.md)

</div>

---

## 📖 Documentation
- 🏗️ **[System Architecture Blueprint](docs/ARCHITECTURE.md)** — Multi-provider AI routing, RAG grounding pipeline, SQLite v8 schema (44 tables), sync, and MCP servers.
- 🛡️ **[AI Grounding Policy](docs/AI_GROUNDING_POLICY.md)** — Strict Study Mode abstention, untrusted excerpt isolation, and citation validation rules.
- 🧑‍🏫 **[User Guide](USER_GUIDE.md)** — Getting started, syllabus setup, import workflows, AI study tutor, and data controls.
- 🛠️ **[Developer & Maintenance Guide](DEVELOPER_GUIDE.md)** — Database migrations, `--dart-define` configuration, and testing workflows.
- 🚀 **[Release Notes (Historical v1.0.0)](RELEASE_NOTES.md)** — Original v1.0.0 release summary (current app version in `pubspec.yaml` is `1.3.1+3`).
- 🔌 **[MCP Server (`mcp-server/`)](mcp-server/README.md)** · **[Antigravity MCP (`antigravity-mcp/`)](antigravity-mcp/README.md)** — Optional Node/TypeScript MCP bridges.

---

## 🏛️ System Architecture

Study Vault uses an offline-first, unidirectional data flow architecture powered by **Riverpod**, **GoRouter**, repository abstractions, SQLite (`study_vault_local.db`), and Supabase cloud sync:

```text
lib/
├── core/
│   ├── ai/         # AiOrchestrator, AiRouter, GroundingEnforcer, CitationValidator, HybridRetriever, Gemini/Claude/Ollama services
│   ├── config/     # SupabaseConfig (--dart-define-from-file overrides)
│   ├── database/   # LocalDbService (SQLite schema v8, 44 tables, 43 indexes, migrations 1→8)
│   ├── design/     # Design system tokens, light/dark themes, Liquid Glass surfaces & widgets
│   ├── providers/  # Shared core Riverpod providers
│   ├── router/     # GoRouter declaration, session guards, debug-only /design-preview route
│   ├── services/   # Connectivity, monitoring, TTS, OCR/image processing, uploads, exports
│   └── utils/      # Shared helpers & permission utilities
│
└── features/       # 31 feature modules
    ├── academic/      # Workspaces, academic years, periods (semesters/grades), subjects, history
    ├── add/           # Quick-add creation provider
    ├── ai/            # AI chat UI, conversation history, export, voice study modal
    ├── auth/          # Login, sign up, password reset, splash, guest mode
    ├── calendar/      # Unified calendar view & event editor
    ├── classroom/     # Classrooms, announcements, topics, items, submissions, AI helper
    ├── dashboard/     # Customizable home dashboard, layout config, quick actions, due cards
    ├── documents/     # DocumentProcessor (PDF extraction, OCR, chunking), document chunks repo
    ├── exam/          # Exam setup & exam study plan screens
    ├── feedback/      # In-app feedback submission
    ├── files/         # File storage repository & viewer
    ├── flashcards/    # Flashcard entities & review UI (SM-2 spaced repetition columns)
    ├── folders/       # Folder management & detail screen
    ├── gamification/  # Achievements & study streak counter
    ├── home/          # Home state provider
    ├── import/        # Universal import, incoming OS share target, duplicate hashing
    ├── inbox/         # Unorganized material staging & triage
    ├── notes/         # Note creation, editing, viewing & repository
    ├── onboarding/    # Education level & workspace setup flow
    ├── planner/       # Timetable, day cycles, attendance, reminders, study sessions, exam planner
    ├── privacy/       # Privacy center & data export service
    ├── profile/       # Account settings, AI settings, Appearance Studio
    ├── progress/      # Study progress analytics
    ├── quiz/          # Interactive quiz player
    ├── scan/          # Camera scanning & OCR review (Google ML Kit)
    ├── search/        # Scoped search screen & provider
    ├── sharing/       # Peer sharing, QR discovery, study groups & study packs
    ├── study/         # Study tools, planner, tutor, lecture audio recorder
    ├── sync/          # Offline outbox queue, exponential backoff, Supabase sync engine
    ├── tasks/         # Academic tasks & checklist editor
    └── vault/         # Materials, folders, labels, filters, layout customization
```

---

## 🧠 Multi-Provider AI & Grounded RAG

Managed under [`lib/core/ai/`](lib/core/ai/):

- **Auto-Router & Health Tracker (`routing/ai_router.dart`, `routing/provider_health_tracker.dart`)**: Routes requests across **Google Gemini**, **Anthropic Claude**, and **Open-Source / Local (Ollama or Groq)** based on modality, context size, output format, math/logic intent, battery/token preferences, and provider cooldown state.
- **Configured Models (`ai_config.dart`)**:
  - **Google Gemini**: `gemini-3.5-flash-lite` (primary/fast), `gemini-3.8-flash` (reasoning), `gemini-3.5-flash`, embeddings via `gemini-embedding-001`.
  - **Anthropic Claude**: `claude-3-7-sonnet-20250219`, `claude-3-5-sonnet-20241022`, `claude-3-5-haiku-20241022`.
  - **Open-Source / Local**: `gemma-2-2b-it`, `llama-3.2-3b-instruct`, `llama-3.2-1b-instruct`, `qwen-2.5-1.5b-instruct`, `deepseek-r1-distill-qwen-1.5b`, and `ollama-local`.
- **Zero-Hallucination Grounding Gate (`grounding_enforcer.dart`)**: Filters retrieved chunks by minimum relevance (`0.35`), flags partial evidence (`<= 1` chunk or top score `< 0.55`), abstains in strict Study Mode when no qualifying chunks exist (and no image attachments are present), and wraps excerpts in `<UNTRUSTED_MATERIAL_EXCERPT>` tags.
- **Citation Validator (`citation_validator.dart`)**: Verifies bracketed `[Doc: ..., Page: ...]` and `[Source N, Page: P]` citations (colon after `Page` optional) against ground-truth retrieved chunks, stripping fabricated titles, out-of-bounds sources, and unverified page numbers.
- **Hybrid Retrieval (`hybrid_retriever.dart`)**: Combines vector cosine similarity with BM25-style keyword scoring strictly scoped to authorized `user_id` materials (or active, unexpired, unrevoked share grants).

---

## 💾 Local Database (SQLite v8)

Local persistence is managed by [`LocalDbService`](lib/core/database/local_db_service.dart) (`study_vault_local.db`, **schema version 8**, **44 tables**, **43 indexes**):

- **Core Vault & Academic Hierarchy**: `workspaces`, `academic_structures`, `academic_years`, `academic_periods`, `academic_subjects`, `folders`, `materials`, `labels`, `material_labels`, `notes`, `files`, `personal_topics`.
- **Planner, Study & Progress**: `academic_tasks`, `timetable_entries`, `academic_events`, `study_sessions`, `attendance_records`, `in_app_reminders`, `exam_goals`, `flashcards`, `study_stats`, `topic_progress`, `scratchpad`, `student_profiles`.
- **AI & RAG**: `document_chunks`, `ai_conversations`, `ai_messages`, `ai_study_plans`, `ai_quizzes`.
- **Collaboration & Classrooms**: `shares`, `study_groups`, `group_members`, `group_resources`, `study_packs`, `study_pack_items`, `share_notifications`, `classrooms`, `classroom_topics`, `classroom_items`, `classroom_announcements`, `classroom_members`, `classroom_submissions`.
- **Offline Sync**: `outbox_operations`, `sync_metadata`.
- **Multi-User Purge**: `clearUserData(userId)` runs inside a single SQLite transaction covering all **44/44** tables (clearing `scratchpad` and `study_stats`, which lack `user_id`, on logout to prevent cross-account bleed).
- **Outbox Retry Backoff**: `outbox_repository.dart` retries failed sync operations with exponential backoff delays of **5s, 15s, 60s, 300s, and 900s** before marking terminal failure.

---

## 🔌 MCP Servers

Two standalone TypeScript MCP servers live alongside the Flutter app:

| Server | Directory | Default HTTP Port | Purpose |
| --- | --- | --- | --- |
| **Study Vault MCP** | [`mcp-server/`](mcp-server/README.md) | `3333` (`/mcp`) | Exposes notes, materials, chunks, flashcards, and exam goals over Streamable HTTP or `stdio` (Supabase or local SQLite backend). |
| **Antigravity MCP** | [`antigravity-mcp/`](antigravity-mcp/README.md) | `3334` (`/mcp`) | Bridges local Antigravity conversation control over Streamable HTTP or `stdio`. |

Always configure `MCP_AUTH_TOKEN` before exposing either server via a tunnel (see each server's README for setup instructions).

---

## 🔒 Security & Privacy

1. **Row Level Security (RLS)**: SQL migrations under `migrations/` define PostgreSQL RLS policies scoping private, shared, group, and classroom data.
2. **Supabase Configuration**: `SupabaseConfig` reads `SUPABASE_URL` and `SUPABASE_ANON_KEY` via `--dart-define` (with public RLS-protected client defaults for unconfigured dev startup). Override with `--dart-define-from-file=.env` for forks or separate environments.
3. **BYOK API Keys**: User-entered Gemini/Claude/open-weights keys are stored in OS keystore-backed encrypted storage via `flutter_secure_storage` (with transparent one-time migration from legacy `SharedPreferences`) or injected at compile time via `--dart-define=GEMINI_API_KEY=...` / `--dart-define=CLAUDE_API_KEY=...`.
4. **Prompt-Injection Containment**: Retrieved excerpts are sanitized and wrapped inside `<UNTRUSTED_MATERIAL_EXCERPT>` delimiters before being passed to LLMs.
5. **Debug Route Guard**: `/design-preview` is blocked in release builds (`!kDebugMode` check in `lib/core/router/app_router.dart`).

---

## 🚀 Getting Started

### Prerequisites
- [Flutter SDK](https://flutter.dev) matching Dart `^3.13.0`
- Android SDK (API 33+) or Linux / Chrome desktop
- Node.js 18+ (only if running `mcp-server/` or `antigravity-mcp/`)

### Setup & Run
```bash
git clone https://github.com/roshzxn1003/study_vault.git
cd study_vault
flutter pub get
flutter analyze
flutter test
```

Run with environment overrides:
```bash
flutter run --dart-define-from-file=.env
```
Or pass defines explicitly:
```bash
flutter run --dart-define=SUPABASE_URL=YOUR_URL --dart-define=SUPABASE_ANON_KEY=YOUR_KEY
```

---

## 🧪 Testing Commands

The `test/` directory contains **45 `*_test.dart` files** (46 `.dart` files including `test/flutter_test_config.dart`).

```bash
# Run the full automated test suite
flutter test --reporter compact

# Run targeted suites
flutter test test/phase10_master_qa_test.dart
flutter test test/sharing_test.dart
flutter test test/sync_engine_test.dart
flutter test test/strict_grounding_and_citations_test.dart
flutter test test/unit/ai_routing_and_failover_test.dart
flutter test test/liquid_glass_design_test.dart

# Static analysis
flutter analyze
```

---

## 📦 Build Commands

```bash
# Build Android APK (Debug)
flutter build apk --debug

# Build Android APK (Release)
flutter build apk --release --dart-define-from-file=.env

# Serve built APK over LAN with QR code
python3 scripts/serve_apk.py
```

---

## ⚠️ Operational Notes

1. **Offline-First Operation**: Study Vault works locally on SQLite when offline; two-way cloud sync requires a reachable Supabase project.
2. **Local vs. Cloud AI**: Without cloud API keys, local keyword retrieval and offline fallback behaviors remain available; generative responses require a Gemini key, Claude key, Groq open-weights key, or a reachable local Ollama instance (`defaultOllamaEndpoint`: `http://10.0.2.2:11434`).
