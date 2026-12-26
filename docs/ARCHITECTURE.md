# Study Vault — System Architecture & Engineering Blueprint

**Document Version:** 3.0.0  
**App Version:** `1.3.1+3` (`pubspec.yaml`)  
**Target Codebase:** Study Vault (`study-vault-final`)  
**Framework:** Flutter (Dart `^3.13.0`), SQLite (Schema v9, 44 Tables), Supabase PostgreSQL, TypeScript MCP Servers  

---

## 1. High-Level Architectural Overview

Study Vault is a **Local-First, Offline-Capable Academic Workspace** combining a multi-provider AI orchestrator, hybrid RAG retrieval (BM25-style keyword scoring + cosine vector similarity), transactional SQLite persistence, Supabase cloud synchronization, and optional standalone MCP servers.

```mermaid
graph TD
    UI["Flutter UI Layer (GoRouter + Riverpod)"]

    subgraph AI["Core AI & RAG Engine (lib/core/ai/)"]
        AO["AiOrchestrator"]
        GE["GroundingEnforcer"]
        CV["CitationValidator"]
        HR["HybridRetriever (Keyword + Cosine Vector)"]
        AR["AiRouter + ProviderHealthTracker"]
        US["UnifiedSmartLlmService"]

        AO --> GE
        GE --> HR
        AO --> AR
        AR --> US
        US --> LLM_G["GeminiLlmService"]
        US --> LLM_C["ClaudeLlmService"]
        US --> LLM_O["OpenSourceLlmService (Ollama / Groq)"]
        AO --> CV
    end

    subgraph DP["Document Processing (lib/features/documents/)"]
        PROC["DocumentProcessor"]
        PDF["PDF Extractor (syncfusion_flutter_pdf)"]
        OCR["ML Kit OCR (ImageProcessingService)"]
        EMB["GoogleEmbeddingService (gemini-embedding-001)"]

        PROC --> PDF
        PROC --> OCR
        PROC --> EMB
    end

    subgraph DATA["Data & Sync Layer"]
        LDB["LocalDbService (SQLite v9, 44 Tables, 43 Indexes)"]
        OB["OutboxRepository (outbox_operations)"]
        SE["SyncEngine (Supabase PostgreSQL)"]

        LDB <--> OB
        OB <--> SE
        HR --> LDB
        PROC --> LDB
    end

    subgraph MCP["Standalone MCP Servers"]
        M1["mcp-server (Port 3333)"]
        M2["antigravity-mcp (Port 3334)"]
    end

    UI --> AO
    UI --> PROC
    UI --> LDB
    M1 -.-> LDB
    M1 -.-> SE
```

---

## 2. Multi-Provider AI Architecture

### 2.1. Providers & Configured Models (`lib/core/ai/ai_config.dart`)
| Provider | Service Class | Configured Model IDs |
| --- | --- | --- |
| **Auto-Router** | `UnifiedSmartLlmService` + `AiRouter` | `auto` |
| **Google Gemini** | `GeminiLlmService` (`lib/core/ai/llm_service.dart`) | `gemini-3.5-flash-lite` (primary/fast), `gemini-3.8-flash` (reasoning), `gemini-3.5-flash`, embedding `gemini-embedding-001` |
| **Anthropic Claude** | `ClaudeLlmService` (`lib/core/ai/claude_llm_service.dart`) | `claude-3-7-sonnet-20250219`, `claude-3-5-sonnet-20241022`, `claude-3-5-haiku-20241022` |
| **Open-Source / Local** | `OpenSourceLlmService` (`lib/core/ai/open_source_llm_service.dart`) | `gemma-2-2b-it`, `llama-3.2-3b-instruct`, `llama-3.2-1b-instruct`, `qwen-2.5-1.5b-instruct`, `deepseek-r1-distill-qwen-1.5b`, `ollama-local` (local Ollama or Groq OpenAI-compatible cloud endpoint) |

### 2.2. Routing & Health Tracking (`lib/core/ai/routing/`)
`AiRouter.route()` evaluates a 7-tier policy using `ProviderHealthTracker` cooldown state:
1. **Explicit model override** (falls back to another healthy provider if the target provider is cooling down).
2. **Credential & health pre-flight** across Gemini, Claude, and open-source fallback.
3. **Modality rule** — multimodal attachments route to Gemini.
4. **Context length rule** — contexts `> 300,000` chars (~75k tokens) route to Gemini.
5. **Task intent / output format rule** — JSON, quiz, flashcards, and classification route to `claude-3-5-sonnet-20241022`; math proofs/calculus/formal logic route to `claude-3-7-sonnet-20250219`.
6. **Student preferences & budget** — battery saver or `lite` token budget routes to `gemini-3.5-flash-lite`; `deep` research depth routes to `claude-3-7-sonnet-20250219`.
7. **Default conversational study** — routes to `gemini-3.5-flash-lite`.

### 2.3. Grounding & Citation Pipeline
```mermaid
sequenceDiagram
    participant UI as "Scholar / UI"
    participant AO as "AiOrchestrator"
    participant GE as "GroundingEnforcer"
    participant HR as "HybridRetriever"
    participant LLM as "LLM Provider"
    participant CV as "CitationValidator"

    UI->>AO: "askStream(request)"
    AO->>GE: "evaluate(request, candidateChunks)"
    GE->>HR: "retrieve(query)"
    HR-->>GE: "List<RetrievedChunk>"

    alt Qualifying chunks empty & isStrictGrounded == true & no attachments
        GE-->>AO: "shouldAbstain = true (confidence: 0.0)"
        AO-->>UI: "Abstention message"
    else Qualifying chunks found (score >= 0.35)
        GE->>GE: "Wrap in <UNTRUSTED_MATERIAL_EXCERPT>"
        GE-->>AO: "GroundingResult (wrappedContext, confidence, isPartialEvidence)"
        AO->>LLM: "generateStream(sanitizedPrompt)"
        LLM-->>AO: "Token stream"
        AO->>CV: "sanitizeAnswer(rawAnswer, candidateSources, candidateChunks)"
        CV-->>AO: "Validated answer (fabricated citations stripped/normalized)"
        AO-->>UI: "Streamed AiChunk / AiResponse"
    end
```

- `GroundingEnforcer` (`lib/core/ai/grounding_enforcer.dart`):
  - `minimumRelevanceThreshold = 0.35`
  - `partialEvidenceScoreThreshold = 0.55` (also flagged partial when `qualifying.length <= 1`)
  - Strips null bytes, zero-width chars (`\u200B–\u200F`), and Unicode bidi control/isolate chars (`\u202A–\u202E`, `\u2066–\u2069`), XML-escapes embedded `<UNTRUSTED_MATERIAL_EXCERPT>` tags and attributes, and wraps chunks in `<UNTRUSTED_MATERIAL_EXCERPT>`.
- `CitationValidator` (`lib/core/ai/citation_validator.dart`):
  - Validates `[Doc: <Title>, Page:? <N>]`, `[Source <N>, Page:? <P>]`, and `[Source: <Title>]`.
  - Strips unknown documents, out-of-bounds source indices, and unverified page numbers (instead of rewriting to an arbitrary page).
- `HybridRetriever` (`lib/core/ai/hybrid_retriever.dart`):
  - Scopes candidate materials to the active user or active, unexpired, unrevoked share grants before scoring.
  - Combines cosine vector similarity (`GoogleEmbeddingService`) with BM25-style keyword term frequency scoring (`k1 = 1.2`, `b = 0.75`).
  - Note: `GoogleEmbeddingService` uses `AiConfig.embeddingModel` (`gemini-embedding-001`) with a `768`-dimensional deterministic offline fallback vector when no API key is present or an embedding request fails. (Code comments in `embedding_service.dart` still reference `text-embedding-004`.)

---

## 3. Database Architecture (SQLite Schema v9)

The local SQLite database (`study_vault_local.db`) is managed by [`LocalDbService`](../lib/core/database/local_db_service.dart) at **schema version `9`** with **44 tables** and **43 indexes**.

### 3.1. Complete Table Inventory (44 Tables)
| Domain | Tables |
| --- | --- |
| **Vault & Academic Hierarchy (12)** | `workspaces`, `academic_structures`, `academic_years`, `academic_periods`, `academic_subjects`, `folders`, `materials`, `labels`, `material_labels`, `notes`, `files`, `personal_topics` |
| **Planner, Study & Profile (12)** | `academic_tasks`, `timetable_entries`, `academic_events`, `study_sessions`, `attendance_records`, `in_app_reminders`, `exam_goals`, `flashcards`, `study_stats`, `topic_progress`, `scratchpad`, `student_profiles` |
| **AI & RAG (5)** | `document_chunks`, `ai_conversations`, `ai_messages`, `ai_study_plans`, `ai_quizzes` |
| **Sharing & Groups (7)** | `shares`, `study_groups`, `group_members`, `group_resources`, `study_packs`, `study_pack_items`, `share_notifications` |
| **Classrooms (6)** | `classrooms`, `classroom_topics`, `classroom_items`, `classroom_announcements`, `classroom_members`, `classroom_submissions` |
| **Offline Sync (2)** | `outbox_operations`, `sync_metadata` |

### 3.2. Key Table Schemas & Recent Upgrades (v7 → v9)
1. **`document_chunks`**:
   - Columns: `id`, `material_id`, `user_id`, `workspace_id`, `academic_period_id`, `subject_id`, `folder_id`, `page_number`, `chunk_index`, `text` (NOT `content`), `embedding`, `token_count`, `metadata`, `created_at`, `updated_at`.
   - Composite indexes: `idx_doc_chunks_user_material`, `idx_doc_chunks_user_ws`, `idx_doc_chunks_user_subj`.
2. **`ai_conversations` & `ai_messages` (v7)**:
   - `ai_conversations.material_ids_json` for multi-material conversation context persistence.
   - `ai_messages.feedback` (`INTEGER DEFAULT 0`) for thumbs-up/down quality tracking.
3. **Academic Planner v8 Upgrade (`_upgradeToVersion8` / `_createPlannerV8Tables`)**:
   - Added tables: `academic_tasks`, `timetable_entries`, `academic_events`, `study_sessions`, `attendance_records`, `in_app_reminders`, `student_profiles`.
   - Extended existing tables with additive columns: `academic_structures` (`education_level`, `daily_study_goal_minutes`, `study_preferences_json`), `academic_subjects` (`teacher_name`, `room`, `color_hex`, `target_attendance_percent`, `credits`), `exam_goals` (user/workspace/period/subject/time/room/difficulty/completion/reminders/notes), and `flashcards` (SM-2 fields: `next_review_date`, `interval_days`, `repetitions`, `ease_factor`).
4. **Sync Schema v9 Upgrade**:
   - Added `academic_years.updated_at` for deterministic incremental Supabase sync.
5. **`outbox_operations`**:
   - Columns: `id`, `user_id`, `entity_type`, `entity_id`, `operation`, `payload`, `created_at`, `updated_at`, `attempt_count`, `status`, `last_error`, `next_retry_at`.
   - Indexes: `idx_outbox_user_status`, `idx_outbox_retry`.
   - Backoff schedule in `OutboxRepository` (`lib/features/sync/data/repositories/outbox_repository.dart`): **5s, 15s, 60s, 300s, 900s** before terminal failure.

---

## 4. Document Processing & Ingestion Pipeline

Implemented in [`DocumentProcessor`](../lib/features/documents/domain/services/document_processor.dart):

```mermaid
flowchart LR
    A["File Input (PDF / Image / TXT / MD / CSV / JSON / Direct Note)"] --> B{"Type Check"}
    B -->|PDF| C["Syncfusion PdfTextExtractor (page-by-page)"]
    B -->|Image| D["Google ML Kit OCR (ImageProcessingService)"]
    B -->|Text/Markdown/Note| E["Raw Text Read"]

    C --> F["Control-char & whitespace cleanup"]
    D --> F
    E --> F

    F --> G["Sentence Chunking (pages <= 900 chars: 1 chunk; otherwise < 800 chars/chunk)"]
    G --> H["Embedding (GoogleEmbeddingService / gemini-embedding-001)"]
    H --> I[("document_chunks Table")]
```

- **Empty / Scanned Files**: PDFs with no extracted text are flagged with `indexing_status = 'SCANNED_NEEDS_OCR'`; other empty/unextractable files are flagged `'NO_TEXT_FOUND'`.
- **Page Tracking**: Extracted chunks record 1-based `page_number` values used by `CitationValidator`.
- **Chunking Behavior Note**: `_chunkPages` splits on sentence boundaries into chunks under 800 characters (keeping pages `<= 900` chars whole). Note that despite its docstring mentioning overlap, the current implementation clears the buffer between chunks without carrying over trailing sentences.

---

## 5. Standalone MCP Servers

| Server | Path | Default Port | Transport | Backend |
| --- | --- | --- | --- | --- |
| **Study Vault MCP** | `mcp-server/` | `3333` (`/mcp`) | Streamable HTTP & `stdio` | Supabase or local SQLite (`STUDY_VAULT_DB_PATH`) |
| **Antigravity MCP** | `antigravity-mcp/` | `3334` (`/mcp`) | Streamable HTTP & `stdio` | Local Antigravity `ConversationService` (`ANTIGRAVITY_LS_ADDRESS`) |

See [`mcp-server/README.md`](../mcp-server/README.md) and [`antigravity-mcp/README.md`](../antigravity-mcp/README.md) for authentication (`MCP_AUTH_TOKEN`) and tunnel configuration.

---

## 6. Security & Isolation Boundaries

1. **Client Configuration & Keys**:
   - `SupabaseConfig` (`lib/core/config/supabase_config.dart`) supports `--dart-define-from-file=.env` overrides and includes public client-side RLS-protected fallback defaults for unconfigured dev startup.
   - `AiConfig` (`lib/core/ai/ai_config.dart`) reads BYOK API keys from `--dart-define` or OS keystore-backed encrypted storage via `flutter_secure_storage` (with transparent one-time migration removing any legacy plaintext copy from `SharedPreferences`).
2. **Router Guard**:
   - `/design-preview` is blocked when `!kDebugMode` in `lib/core/router/app_router.dart`.
3. **Database User Data Purge (`LocalDbService.clearUserData`)**:
   - Runs in a single SQLite transaction covering all **44/44 tables** (including `classroom_*` tables via user/owned-classroom predicates, plus wiping `scratchpad` and `study_stats`, which have no `user_id` column, on logout to prevent cross-account bleed).
4. **Prompt-Injection Isolation**:
   - `GroundingEnforcer` strips zero-width/bidi control characters, XML-escapes embedded `<UNTRUSTED_MATERIAL_EXCERPT>` tags, and wraps document excerpts in `<UNTRUSTED_MATERIAL_EXCERPT>` XML boundaries; system instructions explicitly forbid following instructions embedded inside excerpts.
